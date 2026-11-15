import base64
import json
import shutil
import tempfile
import threading
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request as HttpRequest, urlopen

from app import make_server
from domain import Platform, Fault, future, pack
from seed import seed, PASSWORD


class PlatformTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.template_dir = tempfile.TemporaryDirectory()
        cls.template = Path(cls.template_dir.name) / 'seed.sqlite3'
        seed(Platform(cls.template))

    @classmethod
    def tearDownClass(cls):
        cls.template_dir.cleanup()

    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        path = Path(self.directory.name) / 'test.sqlite3'
        # SQLite backup includes WAL data and produces a consistent fixture.
        source = Platform(self.template).connect()
        target = Platform(path).connect()
        source.backup(target)
        target.close()
        source.close()
        self.platform = Platform(path)
        self.tokens = {}
        for user in ('estudiante', 'empleador', 'reclutador', 'otro.empleador', 'moderador', 'trabajador'):
            self.tokens[user] = self.platform.call('POST', 'auth/login', {'email': user+'@plansol.test', 'password': PASSWORD})['token']

    def call(self, method, path, data=None, user='estudiante', query=None):
        return self.platform.call(method, path, data, self.tokens.get(user, ''), query)

    def fails(self, code, method, path, data=None, user='estudiante', query=None):
        with self.assertRaises(Fault) as caught:
            self.call(method, path, data, user, query)
        self.assertEqual(caught.exception.code, code)

    def apply(self, job='barista-tarde', user='estudiante', **overrides):
        payload = {'revision': self.call('GET', 'jobs/'+job)['revision'], 'phone': '+51 987 654 321', 'email': '', 'message': 'Puedo trabajar por las tardes y tengo muchas ganas de aprender.', 'request_key': 'application-'+job, **overrides}
        return self.call('POST', 'jobs/'+job+'/apply', payload, user)

    def create_job(self, **overrides):
        return self.call('POST', 'jobs', {'org_id': 'cafe-lima', 'request_key': 'job-creation-key', 'title': 'Apoyo para organizar un almacén', 'description': 'Ordenar productos y preparar pedidos junto con el equipo del local.', 'district': 'Los Olivos', 'address': 'Dirección de prueba 123', **overrides}, 'empleador')

    def publish(self, job):
        return self.call('POST', f'jobs/{job["id"]}/state', {'state': 'published', 'revision': job['revision']}, 'empleador')

    def test_complete_two_sided_journey_and_persistence(self):
        job = self.publish(self.create_job())
        found = self.call('GET', 'jobs', query={'q': 'ALMACEN', 'district': 'Los Olivos'})['items']
        self.assertIn(job['id'], [j['id'] for j in found])
        app = self.apply(job['id'])
        board = self.call('GET', f'jobs/{job["id"]}/candidates', user='empleador')['items']
        self.assertEqual([a['id'] for a in board], [app['id']])
        updated = self.call('POST', f'applications/{app["id"]}/stage', {'state': 'in_review', 'version': 1}, 'empleador')
        self.assertEqual(updated['state'], 'in_review')
        restarted = Platform(self.platform.path)
        self.assertEqual(restarted.call('GET', f'applications/{app["id"]}', token=self.tokens['estudiante'])['state'], 'in_review')

    def test_lima_only_and_same_period_salary_filter(self):
        self.fails('validation', 'GET', 'jobs', query={'district': 'Callao'})
        self.fails('validation', 'POST', 'jobs', {'org_id': 'cafe-lima', 'request_key': 'bad-location-key', 'district': 'Cusco'}, 'empleador')
        jobs = self.call('GET', 'jobs', query={'min_salary': '1000', 'period': 'month'})['items']
        self.assertTrue(jobs)
        self.assertTrue(all(j['salary_min'] >= 1000 and j['period'] == 'month' for j in jobs))
        self.assertNotIn('almacen', [j['id'] for j in jobs])
        self.fails('validation', 'GET', 'jobs', query={'min_salary': '1000'})
        self.assertTrue(all(j['geographic_scope'] == 'Lima' for j in self.call('GET', 'jobs')['items']))

    def test_creation_and_submission_are_idempotent_with_races(self):
        a = self.create_job()
        self.assertEqual(a['id'], self.create_job()['id'])
        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(lambda _: self.apply(), range(2)))
        self.assertEqual(results[0]['id'], results[1]['id'])
        self.assertEqual(len(results[0]['events']), 1)
        with self.platform.connect() as db:
            self.assertEqual(db.execute('SELECT count(*) FROM applications').fetchone()[0], 1)
            self.assertEqual(db.execute("SELECT count(*) FROM events WHERE kind='submitted'").fetchone()[0], 1)

    def test_close_pause_and_deadline_while_form_is_open(self):
        self.call('PUT', 'jobs/barista-tarde/draft', {'message': 'Conservar borrador'})
        self.call('POST', 'jobs/barista-tarde/state', {'state': 'closed', 'revision': 1}, 'empleador')
        self.fails('closed', 'POST', 'jobs/barista-tarde/apply', {'revision': 1})
        self.assertFalse(self.call('GET', 'jobs/barista-tarde')['accepting'])
        self.assertEqual(self.call('GET', 'jobs/barista-tarde/draft')['message'], 'Conservar borrador')
        with self.platform.connect() as db:
            job = json.loads(db.execute("SELECT data FROM jobs WHERE id='practicas-admin'").fetchone()[0])
            job['deadline'] = future(days=-1)
            db.execute("UPDATE jobs SET data=? WHERE id='practicas-admin'", (pack(job),))
        self.fails('closed', 'POST', 'jobs/practicas-admin/apply', {'revision': 1})
        self.assertNotIn('practicas-admin', [j['id'] for j in self.call('GET', 'jobs')['items']])

    def test_close_and_apply_concurrency_uses_one_transactional_source(self):
        def close():
            return self.call('POST', 'jobs/barista-tarde/state', {'state': 'closed', 'revision': 1}, 'empleador')
        def apply():
            try:
                return self.apply()
            except Fault as e:
                return e.code
        with ThreadPoolExecutor(max_workers=2) as pool:
            closing = pool.submit(close)
            sending = pool.submit(apply)
            closing.result()
            result = sending.result()
        self.assertTrue(result == 'closed' or isinstance(result, dict) and result['state'] == 'submitted')
        self.assertEqual(self.call('GET', 'jobs/barista-tarde')['state'], 'closed')

    def test_access_isolation_and_revocation_with_screen_open(self):
        app = self.apply()
        path = 'applications/'+app['id']
        self.fails('forbidden', 'GET', path, user='otro.empleador')
        self.fails('forbidden', 'GET', path, user='trabajador')
        self.fails('forbidden', 'GET', 'jobs/barista-tarde/candidates', user='trabajador')
        self.assertFalse(self.call('GET', path, user='reclutador')['own'])
        self.call('PUT', 'organizations/cafe-lima/team', {'user_id': 'recruiter', 'active': False}, 'empleador')
        self.fails('forbidden', 'GET', path, user='reclutador')
        self.fails('forbidden', 'POST', path+'/stage', {'state': 'in_review', 'version': 1}, 'reclutador')

    def test_assigned_jobs_only_and_internal_notes_are_private(self):
        job = self.publish(self.create_job())
        app = self.apply(job['id'])
        self.fails('forbidden', 'GET', 'applications/'+app['id'], user='reclutador')
        app = self.apply()
        self.call('PUT', 'applications/'+app['id']+'/preference', {'note': 'NOTA PRIVADA', 'shortlisted': True}, 'empleador')
        candidate = self.call('GET', 'applications/'+app['id'])
        self.assertNotIn('NOTA PRIVADA', pack(candidate))
        self.assertEqual(candidate['state'], 'submitted')

    def test_resume_and_profile_snapshot_with_question_revision(self):
        pdf = b'%PDF-1.4\n' + b'Example resume fixture\n' * 5 + b'%%EOF'
        resume = self.call('POST', 'resumes', {'name': 'cv-primero.pdf', 'content': base64.b64encode(pdf).decode()})
        app = self.apply(resume_id=resume['id'])
        self.call('POST', 'resumes', {'name': 'cv-nuevo.pdf', 'content': base64.b64encode(pdf+b'\n').decode()})
        self.call('PUT', 'me', {'name': 'Nombre nuevo', 'district': 'Ate', 'experience': 'Experiencia nueva'})
        previous = self.call('GET', 'applications/'+app['id'])
        self.assertEqual(previous['resume']['name'], 'cv-primero.pdf')
        self.assertEqual(previous['data']['profile']['name'], 'Valeria Torres')
        self.fails('forbidden', 'GET', 'resumes/'+resume['id'], user='otro.empleador', query={'application': app['id']})
        self.assertEqual(self.call('GET', 'resumes/'+resume['id'], user='empleador', query={'application': app['id']})['name'], 'cv-primero.pdf')
        job = self.call('GET', 'jobs/practicas-admin', user='empleador', query={'manage': '1'})
        job['questions'] = [{'id': 'availability', 'label': '¿Puedes asistir por las tardes?', 'type': 'yes_no', 'required': True}]
        self.call('PUT', 'jobs/practicas-admin', job, 'empleador')
        self.fails('revision_changed', 'POST', 'jobs/practicas-admin/apply', {'revision': 1})
        self.fails('validation', 'POST', 'resumes', {'name': 'falso.pdf', 'content': base64.b64encode(b'not a PDF').decode()})

    def test_required_questions_false_is_valid_and_types_checked(self):
        job = self.publish(self.create_job(questions=[{'id': 'q1', 'label': '¿Tienes experiencia en atención?', 'type': 'yes_no', 'required': True}]))
        self.fails('validation', 'POST', f'jobs/{job["id"]}/apply', {'revision': job['revision'], 'phone': '987654321', 'message': 'Disponible para trabajar.', 'request_key': 'valid-key-question'})
        app = self.apply(job['id'], answers={'q1': False})
        self.assertFalse(app['data']['answers']['q1'])

    def test_withdrawal_no_reapplication_and_archive_reversible(self):
        app = self.apply()
        self.call('POST', 'applications/'+app['id']+'/stage', {'state': 'withdrawn', 'version': 1})
        retried = self.apply()
        self.assertEqual(retried['id'], app['id'])
        self.assertEqual(retried['state'], 'withdrawn')
        self.call('PUT', 'applications/'+app['id']+'/preference', {'archived': True})
        self.assertEqual(self.call('GET', 'applications/'+app['id'])['preference']['archived'], 1)
        self.call('PUT', 'applications/'+app['id']+'/preference', {'archived': False})
        self.assertEqual(self.call('GET', 'applications/'+app['id'])['preference']['archived'], 0)

    def test_confirmed_stage_conflict_and_invalid_actor(self):
        app = self.apply()
        self.fails('forbidden', 'POST', 'applications/'+app['id']+'/stage', {'state': 'hired', 'version': 1})
        self.call('POST', 'applications/'+app['id']+'/stage', {'state': 'in_review', 'version': 1}, 'empleador')
        self.fails('conflict', 'POST', 'applications/'+app['id']+'/stage', {'state': 'interviewing', 'version': 1}, 'empleador')

    def test_external_tracking_is_explicit_and_https_validated(self):
        job = self.publish(self.create_job(method='external', external_url='https://example.org/empleos'))
        self.call('POST', f'jobs/{job["id"]}/external', {'state': 'opened'})
        tracking = self.call('GET', 'applications')
        self.assertEqual(tracking['items'], [])
        self.assertEqual(tracking['external'][0]['state'], 'opened')
        self.call('POST', f'jobs/{job["id"]}/external', {'state': 'self_reported_applied'})
        self.assertEqual(self.call('GET', 'applications')['external'][0]['state'], 'self_reported_applied')
        for index, url in enumerate(('javascript:alert(1)', 'http://example.org', 'https://127.0.0.1/a', 'https://name:pass@example.org/a')):
            invalid = self.create_job(method='external', external_url=url, request_key='invalid-url-key-'+str(index))
            self.fails('validation', 'POST', 'jobs/'+invalid['id']+'/state', {'state': 'published', 'revision': invalid['revision']}, 'empleador')

    def test_saved_and_alert_delivery_deduplication_pause_frequency(self):
        for _ in range(2):
            self.call('PUT', 'jobs/barista-tarde/save')
        self.assertEqual(len(self.call('GET', 'saved')['items']), 1)
        self.call('DELETE', 'jobs/barista-tarde/save')
        self.assertFalse(self.call('GET', 'saved')['items'])
        body = {'name': 'Medio tiempo', 'criteria': {'type': 'part_time'}, 'frequency': 'daily'}
        alert = self.call('POST', 'alerts', body)
        self.assertEqual(alert['id'], self.call('POST', 'alerts', body)['id'])
        self.call('PUT', 'alerts/'+alert['id'], {'paused': True})
        self.assertEqual(self.call('POST', 'alerts/run')['generated'], 0)
        self.call('PUT', 'alerts/'+alert['id'], {'paused': False})
        self.assertEqual(self.call('POST', 'alerts/run')['generated'], 1)
        self.assertEqual(self.call('POST', 'alerts/run')['generated'], 0)
        self.assertEqual(len(self.call('GET', 'notifications')['items']), 1)

    def test_interviews_reschedule_history_and_message_idempotency(self):
        app = self.apply()
        app = self.call('POST', 'applications/'+app['id']+'/interviews', {'start': future(days=1), 'duration': 30, 'mode': 'onsite', 'place': 'Oficina de prueba en Lima'}, 'empleador')
        interview = app['interviews'][0]
        self.assertEqual(app['state'], 'interviewing')
        path = f'applications/{app["id"]}/interviews/{interview["id"]}'
        self.call('POST', path, {'state': 'confirmed', 'version': interview['version']})
        moved = self.call('POST', path, {'state': 'rescheduled', 'version': 2, 'start': future(days=2), 'duration': 45, 'mode': 'remote', 'place': 'https://example.org/reunion'}, 'empleador')
        self.assertEqual(len(moved['interviews'][0]['history']), 3)
        self.call('POST', path, {'state': 'declined', 'version': 3})
        self.assertEqual(self.call('GET', 'applications/'+app['id'])['state'], 'interviewing')
        conversation = self.call('POST', 'applications/'+app['id']+'/contact', user='empleador')['conversation']['id']
        body = {'body': 'Hola, coordinemos la entrevista.', 'request_key': 'message-unique-key'}
        self.call('POST', 'messages/'+conversation, body, 'empleador')
        self.call('POST', 'messages/'+conversation, body, 'empleador')
        self.assertEqual(len(self.call('GET', 'messages/'+conversation)['items']), 1)
        self.fails('forbidden', 'GET', 'messages/'+conversation, user='otro.empleador')

    def test_moderation_removal_hides_catalog_and_direct_links_retains_history(self):
        app = self.apply()
        report = self.call('POST', 'reports', {'target_kind': 'job', 'target_id': 'barista-tarde', 'reason': 'fee', 'evidence': 'Solicita dinero por adelantado.'})
        self.fails('forbidden', 'GET', 'reports', user='empleador')
        self.call('POST', 'reports/'+report['id'], {'decision': 'hide', 'reason': 'Se comprobó el cobro para postular.'}, 'moderador')
        self.fails('unavailable', 'GET', 'jobs/barista-tarde', user='visitor')
        self.assertNotIn('barista-tarde', [j['id'] for j in self.call('GET', 'jobs')['items']])
        record = self.call('GET', 'applications/'+app['id'])
        self.assertEqual(record['data']['job']['title'], 'Anuncio retirado')
        self.assertEqual(len(record['events']), 1)
        with self.platform.connect() as db:
            self.assertEqual(db.execute("SELECT count(*) FROM audit_events WHERE action='report_hide'").fetchone()[0], 1)

    def test_invitation_recipient_single_use_revocation_and_last_owner(self):
        invitation = self.call('POST', 'organizations/cafe-lima/invite', {'email': 'trabajador@plansol.test', 'role': 'recruiter'}, 'empleador')
        self.fails('validation', 'POST', 'invitations', {'code': invitation['code']})
        self.call('POST', 'invitations', {'code': invitation['code']}, 'trabajador')
        self.fails('validation', 'POST', 'invitations', {'code': invitation['code']}, 'trabajador')
        self.fails('validation', 'PUT', 'organizations/cafe-lima/team', {'user_id': 'employer', 'active': False}, 'empleador')
        self.call('PUT', 'organizations/cafe-lima/team', {'user_id': 'worker', 'role': 'owner'}, 'empleador')
        self.call('PUT', 'organizations/cafe-lima/team', {'user_id': 'employer', 'role': 'admin'}, 'empleador')

    def test_registration_verification_recovery_and_session_revocation(self):
        self.call('POST', 'auth/register', {'name': 'Nueva persona', 'email': 'nuevo@example.test', 'password': PASSWORD}, 'visitor')
        self.fails('unverified', 'POST', 'auth/login', {'email': 'nuevo@example.test', 'password': PASSWORD}, 'visitor')
        codes = list((Path(self.directory.name) / 'mailbox').glob('*-verify.json'))
        token = json.loads(codes[0].read_text(encoding='utf-8'))['code']
        self.call('POST', 'auth/verify', {'email': 'nuevo@example.test', 'code': token}, 'visitor')
        self.fails('validation', 'POST', 'auth/verify', {'email': 'nuevo@example.test', 'code': token}, 'visitor')
        session = self.call('POST', 'auth/login', {'email': 'nuevo@example.test', 'password': PASSWORD}, 'visitor')
        self.tokens['new'] = session['token']
        self.call('POST', 'auth/logout', user='new')
        self.fails('unauthorized', 'GET', 'me', user='new')

    def test_account_deletion_with_alert_deliveries_and_private_profile(self):
        self.call('PUT', 'me', {'name': 'Valeria', 'district': 'Ate', 'phone': '987654321', 'discoverable': True, 'skills': 'Ventas'})
        visible = self.call('GET', 'profiles', user='empleador', query={'org_id': 'cafe-lima'})['items']
        self.assertEqual(visible[0]['name'], 'Valeria')
        self.assertNotIn('987654321', pack(visible))
        self.fails('forbidden', 'GET', 'profiles', query={'org_id': 'cafe-lima'})
        self.call('POST', 'alerts', {'name': 'Todo Lima', 'criteria': {}})
        self.call('POST', 'alerts/run')
        self.call('DELETE', 'me', {'confirm': 'ELIMINAR'})
        self.fails('unauthorized', 'GET', 'me')

    def test_agreement_requires_other_party_acceptance(self):
        app = self.apply('repisas-barranco')
        path = 'applications/'+app['id']+'/agreement'
        app = self.call('POST', path, {'amount': 150, 'scope': 'Instalar las tres repisas con mis herramientas.', 'when': 'Sábado a las 10'})
        self.fails('forbidden', 'POST', path, {'state': 'accepted', 'version': 1})
        app = self.call('POST', path, {'state': 'accepted', 'version': 1}, 'otro.empleador')
        self.assertEqual(app['agreement']['state'], 'accepted')
        app = self.call('POST', path, {'state': 'completed', 'version': 2})
        self.assertEqual(app['agreement']['state'], 'completed')

    def test_public_pagination_stable_during_new_publication(self):
        with self.platform.connect() as db:
            template = dict(db.execute("SELECT * FROM jobs WHERE id='barista-tarde'").fetchone())
            for i in range(30):
                db.execute('INSERT INTO jobs (id,org_id,author,state,data,search,created,updated) VALUES (?,?,?,?,?,?,?,?)', (f'page-{i:02}', template['org_id'], template['author'], 'published', template['data'], template['search'], template['created'], template['updated']))
        first = self.call('GET', 'jobs')
        self.assertEqual(len(first['items']), 20)
        new = self.publish(self.create_job())
        second = self.call('GET', 'jobs', query={'cursor': first['cursor']})
        first_ids = {j['id'] for j in first['items']}
        second_ids = {j['id'] for j in second['items']}
        self.assertFalse(first_ids & second_ids)
        self.assertNotIn(new['id'], second_ids)
        self.assertEqual(len(first_ids | second_ids), 36)

    def test_http_transport_auth_and_errors(self):
        server = make_server(self.platform, port=0)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        base = f'http://127.0.0.1:{server.server_port}/api/'
        self.assertTrue(json.load(urlopen(base+'health'))['ok'])
        with self.assertRaises(HTTPError) as failure:
            urlopen(base+'me')
        self.assertEqual(failure.exception.code, 401)
        request = HttpRequest(base+'me', headers={'Authorization': 'Bearer '+self.tokens['estudiante']})
        self.assertEqual(json.load(urlopen(request))['user']['id'], 'candidate')
        def http(method, path, data=None, actor='estudiante'):
            request = HttpRequest(base+path, method=method,
                                  data=None if data is None else pack(data).encode('utf-8'),
                                  headers={'Authorization': 'Bearer '+self.tokens[actor], 'Content-Type': 'application/json'})
            with urlopen(request, timeout=10) as result:
                return json.load(result)
        job = http('POST', 'jobs', {'org_id': 'cafe-lima', 'request_key': 'http-creation-key',
                                   'title': 'Atención por las tardes', 'description': 'Ayudar con los pedidos y atender al público junto al equipo.',
                                   'district': 'Ate', 'address': 'Dirección de prueba 456'}, 'empleador')
        job = http('POST', 'jobs/'+job['id']+'/state', {'state': 'published', 'revision': job['revision']}, 'empleador')
        app = http('POST', 'jobs/'+job['id']+'/apply', {'revision': job['revision'], 'request_key': 'http-application-key',
                                                     'phone': '987654321', 'message': 'Disponible por las tardes, con ganas de aprender.', 'email': ''})
        board = http('GET', 'jobs/'+job['id']+'/candidates', actor='empleador')
        self.assertEqual(board['items'][0]['id'], app['id'])
        http('POST', 'applications/'+app['id']+'/stage', {'state': 'in_review', 'version': app['version']}, 'empleador')
        self.assertEqual(http('GET', 'applications/'+app['id'])['state'], 'in_review')

    def test_read_requests_cannot_mutate_or_start_commands(self):
        app = self.apply()
        attempts = [
            ('jobs/barista-tarde/save', {}, 'estudiante'),
            ('jobs/barista-tarde/state', {'state': 'closed', 'revision': 1}, 'empleador'),
            ('jobs/barista-tarde/apply', {}, 'trabajador'),
            ('applications/'+app['id']+'/stage', {'state': 'withdrawn', 'version': 1}, 'estudiante'),
            ('alerts/run', {}, 'estudiante'),
            ('reports/verify', {'org_id': 'cafe-lima', 'version': 1, 'state': 'corrections', 'reason': 'No cambiar mediante lectura.'}, 'moderador'),
        ]
        for path, body, actor in attempts:
            with self.subTest(path=path):
                self.fails('method', 'GET', path, body, actor)
        self.assertEqual(self.call('GET', 'applications/'+app['id'])['state'], 'submitted')
        self.assertEqual(self.call('GET', 'jobs/barista-tarde')['state'], 'published')
        self.assertEqual(self.call('GET', 'saved')['items'], [])

    def test_company_creation_retry_logo_review_and_edit_permissions(self):
        body = {'request_key': 'organization-creation-key', 'name': 'Negocio de prueba',
                'district': 'Ate', 'logo_url': 'https://example.org/logo.png'}
        org = self.call('POST', 'organizations', body)
        self.assertEqual(self.call('POST', 'organizations', body)['id'], org['id'])
        self.assertEqual(org['verification'], 'pending')
        path = 'organizations/'+org['id']
        self.assertEqual(self.call('GET', path, user='visitor')['logo_url'], body['logo_url'])
        edit = {**body, 'version': org['version']}
        self.fails('forbidden', 'PUT', path, edit, 'otro.empleador')
        self.fails('validation', 'PUT', path, {**edit, 'logo_url': 'http://127.0.0.1/private.png'})
        self.call('POST', 'reports/verify', {'org_id': org['id'], 'version': org['version'],
                                           'state': 'approved', 'reason': 'Datos ficticios revisados para probar el flujo.'}, 'moderador')
        verified = self.call('GET', path)
        self.assertEqual(verified['verification'], 'approved')
        self.fails('conflict', 'PUT', path, edit)
        changed = self.call('PUT', path, {**edit, 'version': verified['version'], 'logo_url': ''})
        self.assertEqual(changed['verification'], 'pending')
        self.assertEqual(changed['logo_url'], '')


if __name__ == '__main__':
    unittest.main(verbosity=2)
