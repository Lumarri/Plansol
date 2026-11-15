"""Plansol development API: transactional commands and authorization live here."""
import base64
import hashlib
import hmac
import ipaddress
import json
import re
import secrets
import sqlite3
import unicodedata
import uuid
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).parent
DISTRICTS = json.loads((ROOT / 'lima.json').read_text(encoding='utf-8'))
TYPES = {'internship', 'part_time', 'full_time', 'temporary', 'gig'}
MODES = {'onsite', 'hybrid', 'remote'}
LEVELS = {'none', 'junior', 'experienced'}
STAGES = {'submitted': {'in_review', 'interviewing', 'rejected'},
          'in_review': {'interviewing', 'offer', 'rejected'},
          'interviewing': {'offer', 'rejected'}, 'offer': {'hired', 'rejected'}}
ACTIVE = set(STAGES)

# Reject unsupported verbs before opening a transaction. GET cannot invoke a command.
ROUTES = (
    (r'(health|catalog|profiles|export|saved)', {'GET'}),
    (r'me', {'GET', 'PUT', 'DELETE'}),
    (r'auth/(login|register|verify|recover|reset|resend|logout)', {'POST'}),
    (r'jobs', {'GET', 'POST'}),
    (r'jobs/[^/]+', {'GET', 'PUT'}),
    (r'jobs/[^/]+/(state|duplicate|apply|external)', {'POST'}),
    (r'jobs/[^/]+/candidates', {'GET'}),
    (r'jobs/[^/]+/save', {'PUT', 'DELETE'}),
    (r'jobs/[^/]+/draft', {'GET', 'PUT', 'DELETE'}),
    (r'organizations', {'GET', 'POST'}),
    (r'organizations/[^/]+', {'GET', 'PUT'}),
    (r'organizations/[^/]+/follow', {'PUT', 'DELETE'}),
    (r'organizations/[^/]+/jobs', {'GET'}),
    (r'organizations/[^/]+/team', {'GET', 'PUT'}),
    (r'organizations/[^/]+/invite', {'POST'}),
    (r'invitations', {'POST'}),
    (r'applications(/[^/]+)?', {'GET'}),
    (r'applications/[^/]+/preference', {'PUT'}),
    (r'applications/[^/]+/(stage|contact|agreement)', {'POST'}),
    (r'applications/[^/]+/interviews(/[^/]+)?', {'POST'}),
    (r'resumes', {'GET', 'POST'}),
    (r'resumes/[^/]+', {'GET'}),
    (r'alerts', {'GET', 'POST'}),
    (r'alerts/run', {'POST'}),
    (r'alerts/[^/]+', {'PUT', 'DELETE'}),
    (r'messages', {'GET'}),
    (r'messages/[^/]+', {'GET', 'POST'}),
    (r'messages/[^/]+/mute', {'PUT'}),
    (r'reports', {'GET', 'POST'}),
    (r'reports/(verify|review-job)', {'POST'}),
    (r'reports/[^/]+', {'GET', 'POST'}),
    (r'notifications', {'GET', 'PUT'}),
)


def now():
    return datetime.now(timezone.utc).isoformat(timespec='microseconds')


def future(**delta):
    return (datetime.now(timezone.utc) + timedelta(**delta)).isoformat()


def uid():
    return uuid.uuid4().hex


def pack(value):
    return json.dumps(value, ensure_ascii=False, separators=(',', ':'), sort_keys=True)


def normalize(value):
    return ''.join(c for c in unicodedata.normalize('NFD', str(value).casefold())
                   if unicodedata.category(c) != 'Mn')


class Fault(Exception):
    def __init__(self, code, message, status=400, fields=None):
        super().__init__(message)
        self.code, self.message, self.status, self.fields = code, message, status, fields or {}


class Connection(sqlite3.Connection):
    def __exit__(self, *args):
        try:
            return super().__exit__(*args)
        finally:
            self.close()


def require(condition, message, code='validation', status=400):
    if not condition:
        raise Fault(code, message, status)


def text(data, key, minimum=0, maximum=3000):
    value = data.get(key, '')
    require(isinstance(value, str), f'Revisa {key}.')
    value = value.strip()
    if not minimum <= len(value) <= maximum:
        raise Fault('validation', 'Revisa los campos indicados.', fields={key: f'Escribe entre {minimum} y {maximum} caracteres.'})
    return value


def https(value):
    parts = urlsplit(value)
    require(parts.scheme == 'https' and parts.hostname and not parts.username and not parts.password
            and not parts.fragment and parts.port in (None, 443), 'Usa un enlace HTTPS público, sin credenciales ni redirección de Plansol.')
    host = parts.hostname
    require('.' in host and host != 'localhost' and not host.endswith(('.local', '.localhost')), 'El dominio debe ser público.')
    try:
        address = ipaddress.ip_address(host)
    except ValueError:
        address = None
    require(address is None or address.is_global, 'El destino debe ser público.')
    return value


def password_hash(password, salt=None):
    salt = salt or secrets.token_hex(16)
    digest = hashlib.pbkdf2_hmac('sha256', password.encode(), salt.encode(), 310000).hex()
    return salt + ':' + digest


def secret_hash(token):
    return hashlib.sha256(token.encode()).hexdigest()


class Platform:
    def __init__(self, path):
        self.path = str(path)
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        with self.connect() as db:
            db.execute('CREATE TABLE IF NOT EXISTS schema_versions (version INTEGER PRIMARY KEY)')
            versions = {r[0] for r in db.execute('SELECT version FROM schema_versions')}
            for migration in sorted((ROOT / 'migrations').glob('*.sql')):
                if int(migration.name.split('_')[0]) not in versions:
                    db.executescript(migration.read_text(encoding='utf-8'))

    def connect(self):
        db = sqlite3.connect(self.path, timeout=15, factory=Connection)
        db.row_factory = sqlite3.Row
        db.execute('PRAGMA foreign_keys=ON')
        db.execute('PRAGMA journal_mode=WAL')
        db.create_function('normalize', 1, normalize, deterministic=True)
        return db

    def call(self, method, path, data=None, token='', query=None, actor_ip='local'):
        path = path.strip('/')
        allowed = next((verbs for pattern, verbs in ROUTES if re.fullmatch(pattern, path)), None)
        require(allowed is not None, 'No encontramos esta operación.', 'not_found', 404)
        require(method in allowed, 'Método no permitido.', 'method', 405)
        if path.startswith('auth/') and not path.endswith('/logout'):
            # Failed credentials must count too: this transaction survives a rejected login.
            with self.connect() as limiter:
                bucket = now()[:13]
                limiter.execute('INSERT INTO rate_limits VALUES (?,?,?,1) ON CONFLICT(actor,action,bucket) DO UPDATE SET count=count+1', (actor_ip, 'auth_attempt', bucket))
                count = limiter.execute('SELECT count FROM rate_limits WHERE actor=? AND action=? AND bucket=?', (actor_ip, 'auth_attempt', bucket)).fetchone()[0]
            require(count <= 60, 'Demasiados intentos. Inténtalo más tarde.', 'rate_limit', 429)
        with self.connect() as db:
            db.execute('BEGIN IMMEDIATE' if method != 'GET' else 'BEGIN')
            service = Request(db, self, token, actor_ip)
            return service.route(method, path.strip('/').split('/'), data or {}, query or {})


class Request:
    def __init__(self, db, platform, token, actor_ip):
        self.db, self.platform, self.token, self.actor_ip = db, platform, token, actor_ip
        self.user = self.one('SELECT u.* FROM sessions s JOIN users u ON u.id=s.user_id WHERE s.token=? AND s.expires>? AND u.active=1', (secret_hash(token), now())) if token else None

    def one(self, sql, args=()):
        row = self.db.execute(sql, args).fetchone()
        return dict(row) if row else None

    def rows(self, sql, args=()):
        return [dict(r) for r in self.db.execute(sql, args)]

    def insert(self, table, **data):
        self.db.execute(f'INSERT INTO {table} ({",".join(data)}) VALUES ({",".join("?" for _ in data)})', tuple(data.values()))

    def auth(self):
        require(self.user, 'Inicia sesión para continuar.', 'unauthorized', 401)
        require(self.user['verified'], 'Verifica tu correo para continuar.', 'unverified', 403)
        return self.user['id']

    def rate(self, action, limit=30):
        actor = self.user['id'] if self.user else self.actor_ip
        bucket = now()[:13]
        self.db.execute('INSERT INTO rate_limits VALUES (?,?,?,1) ON CONFLICT(actor,action,bucket) DO UPDATE SET count=count+1', (actor, action, bucket))
        count = self.one('SELECT count FROM rate_limits WHERE actor=? AND action=? AND bucket=?', (actor, action, bucket))['count']
        require(count <= limit, 'Has realizado varias acciones. Inténtalo más tarde.', 'rate_limit', 429)

    def member(self, org_id, admin=False):
        user_id = self.auth()
        member = self.one('SELECT m.* FROM memberships m JOIN organizations o ON o.id=m.org_id WHERE m.org_id=? AND m.user_id=? AND m.active=1 AND o.verification != ?', (org_id, user_id, 'suspended'))
        require(member and (not admin or member['role'] in {'owner', 'admin'}), 'No tienes acceso a este espacio.', 'forbidden', 403)
        return member

    def job(self, job_id, manage=False, public=False):
        job = self.one('SELECT j.*,o.name AS company,o.verification FROM jobs j JOIN organizations o ON o.id=j.org_id WHERE j.id=?', (job_id,))
        require(job, 'Este empleo no está disponible.', 'not_found', 404)
        if manage:
            member = self.member(job['org_id'])
            require(member['role'] != 'recruiter' or self.one('SELECT 1 FROM assignments WHERE job_id=? AND user_id=?', (job_id, self.user['id'])), 'Esta vacante no está asignada a tu cuenta.', 'forbidden', 403)
        if public:
            require(job['state'] not in {'draft', 'in_review', 'removed'} and job['verification'] != 'suspended', 'Este anuncio ya no está disponible.', 'unavailable', 404)
        return job

    def job_view(self, job, personal=False):
        data = json.loads(job['data'])
        result = {**data, **{k: job[k] for k in ('id', 'org_id', 'state', 'revision', 'created', 'updated')}, 'company': job.get('company', ''), 'verified': job.get('verification') == 'approved'}
        result['accepting'] = job['state'] == 'published' and (not data.get('deadline') or data['deadline'] > now())
        if personal and self.user:
            user_id = self.user['id']
            result['saved'] = bool(self.one('SELECT 1 FROM saved_jobs WHERE user_id=? AND job_id=?', (user_id, job['id'])))
            result['application'] = self.one('SELECT id,state FROM applications WHERE user_id=? AND job_id=?', (user_id, job['id']))
            result['draft'] = bool(self.one('SELECT 1 FROM drafts WHERE user_id=? AND job_id=?', (user_id, job['id'])))
            result['external'] = self.one('SELECT state FROM external_tracking WHERE user_id=? AND job_id=?', (user_id, job['id']))
        return result

    def application(self, app_id):
        user_id = self.auth()
        app = self.one('SELECT * FROM applications WHERE id=?', (app_id,))
        require(app, 'No encontramos esta postulación.', 'not_found', 404)
        own = app['user_id'] == user_id
        job = self.job(app['job_id'], manage=not own)
        return app, job, own

    def notify(self, user_id, key, title, resource):
        self.db.execute('INSERT OR IGNORE INTO notifications VALUES (?,?,?,?,?,0,?)', (uid(), user_id, key, title, resource, now()))

    def team_notify(self, job, key, title, resource):
        for row in self.rows("SELECT m.user_id FROM memberships m JOIN users u ON u.id=m.user_id WHERE m.org_id=? AND m.active=1 AND u.active=1 AND (m.role IN ('owner','admin') OR m.user_id IN (SELECT user_id FROM assignments WHERE job_id=?))", (job['org_id'], job['id'])):
            self.notify(row['user_id'], key, title, resource)

    def event(self, app_id, kind, detail):
        event_id = uid()
        self.insert('events', id=event_id, app_id=app_id, actor=self.auth(), kind=kind, detail=detail, created=now())
        return event_id

    def audit(self, action, resource, reason):
        self.insert('audit_events', id=uid(), actor=self.auth(), action=action, resource=resource, reason=reason, created=now())

    def profile_view(self):
        return {**json.loads(self.user['profile']), 'name': self.user['name'], 'account_email': self.user['email'], 'id': self.user['id'], 'role': self.user['role']}

    def session_view(self):
        return {'user': self.profile_view(), 'memberships': self.rows('SELECT m.*,o.name,o.verification FROM memberships m JOIN organizations o ON o.id=m.org_id WHERE m.user_id=? AND m.active=1 AND o.verification != ?', (self.auth(), 'suspended'))}

    def route(self, method, parts, data, query):
        if parts == ['health']:
            return {'ok': True, 'market': 'Lima', 'timezone': 'America/Lima', 'currency': 'PEN', 'development': True}
        if parts[0] == 'auth':
            return self.authentication(method, parts[1], data)
        if parts == ['catalog']:
            return {'districts': DISTRICTS, 'types': sorted(TYPES), 'modes': sorted(MODES), 'levels': sorted(LEVELS)}
        if parts == ['profiles'] and method == 'GET':
            self.member(query.get('org_id', ''))
            profiles = []
            for row in self.rows("SELECT name,profile FROM users WHERE active=1 AND verified=1 AND json_extract(profile,'$.discoverable')=1"):
                profile = json.loads(row['profile'])
                profiles.append({'name': row['name'], **{key: profile.get(key, '') for key in ('headline', 'about', 'skills', 'district', 'availability')}})
            return {'items': profiles}
        if parts == ['me']:
            self.auth()
            if method == 'GET':
                return self.session_view()
            if method == 'PUT':
                profile = {key: text(data, key, maximum=3000) for key in ('headline', 'about', 'experience', 'education', 'skills', 'languages', 'certifications', 'portfolio', 'availability', 'phone', 'email')}
                require(data.get('district') in DISTRICTS, 'Elige un distrito de Lima.')
                profile.update(district=data['district'], discoverable=bool(data.get('discoverable')), preferred_type=data.get('preferred_type', ''), preferred_mode=data.get('preferred_mode', ''))
                require(profile['preferred_type'] in TYPES | {''} and profile['preferred_mode'] in MODES | {''}, 'Revisa las preferencias de empleo.')
                if profile['phone']:
                    self.contact(profile)
                if profile['portfolio']:
                    https(profile['portfolio'])
                name = text(data, 'name', 2, 100)
                self.db.execute('UPDATE users SET name=?,profile=? WHERE id=?', (name, pack(profile), self.user['id']))
                self.user.update(name=name, profile=pack(profile))
                return self.session_view()
            if method == 'DELETE':
                require(data.get('confirm') == 'ELIMINAR', 'Confirma la eliminación.')
                owned = self.rows("SELECT org_id FROM memberships WHERE user_id=? AND active=1 AND role='owner'", (self.user['id'],))
                for membership in owned:
                    require(self.one("SELECT 1 FROM memberships m JOIN users u ON u.id=m.user_id WHERE m.org_id=? AND m.user_id!=? AND m.role='owner' AND m.active=1 AND u.active=1", (membership['org_id'], self.user['id'])), 'Transfiere primero la propiedad de tu empresa.')
                self.audit('account_deleted', self.user['id'], 'Solicitud de la persona titular; expedientes enviados conservados para historial compartido.')
                self.db.execute("UPDATE users SET active=0,profile='{}',name='Cuenta eliminada',email=?,password='' WHERE id=?", ('deleted-'+uid()+'@invalid.local', self.user['id']))
                self.db.execute('DELETE FROM deliveries WHERE alert_id IN (SELECT id FROM alerts WHERE user_id=?)', (self.user['id'],))
                self.db.execute('DELETE FROM codes WHERE user_id=?', (self.user['id'],))
                self.db.execute('DELETE FROM conversation_preferences WHERE user_id=?', (self.user['id'],))
                self.db.execute('DELETE FROM application_preferences WHERE user_id=?', (self.user['id'],))
                self.db.execute('DELETE FROM notifications WHERE user_id=?', (self.user['id'],))
                for table in ('sessions', 'drafts', 'saved_jobs', 'alerts', 'follows', 'external_tracking'):
                    self.db.execute(f'DELETE FROM {table} WHERE user_id=?', (self.user['id'],))
                self.db.execute('UPDATE memberships SET active=0 WHERE user_id=?', (self.user['id'],))
                self.db.execute('DELETE FROM resumes WHERE user_id=? AND id NOT IN (SELECT resume_id FROM applications WHERE resume_id IS NOT NULL)', (self.user['id'],))
                return {'deleted': True}
        if parts == ['export']:
            self.auth()
            user_id = self.user['id']
            return {'exported_at': now(), 'profile': self.profile_view(),
                    'applications': [self.application_view(a['id']) for a in self.rows('SELECT id FROM applications WHERE user_id=?', (user_id,))],
                    'resumes': self.rows('SELECT id,name,created FROM resumes WHERE user_id=?', (user_id,)),
                    'saved_jobs': self.rows('SELECT job_id FROM saved_jobs WHERE user_id=?', (user_id,)),
                    'alerts': self.rows('SELECT name,criteria,frequency,paused FROM alerts WHERE user_id=?', (user_id,)),
                    'drafts': self.rows('SELECT job_id,data,updated FROM drafts WHERE user_id=?', (user_id,)),
                    'external_tracking': self.rows('SELECT job_id,state,archived,history FROM external_tracking WHERE user_id=?', (user_id,)),
                    'messages_sent': self.rows('SELECT conversation_id,body,created FROM messages WHERE sender=?', (user_id,)),
                    'following': self.rows('SELECT org_id FROM follows WHERE user_id=?', (user_id,))}
        if parts[0] == 'jobs':
            return self.jobs(method, parts[1:], data, query)
        if parts[0] == 'organizations':
            return self.organizations(method, parts[1:], data)
        if parts[0] == 'invitations':
            self.auth()
            invitation = self.one('SELECT * FROM invitations WHERE token=? AND email=? AND expires>? AND consumed=0', (secret_hash(text(data, 'code', 10, 200)), self.user['email'], now()))
            require(invitation, 'La invitación venció, ya se usó o corresponde a otro correo.')
            self.db.execute('INSERT INTO memberships VALUES (?,?,?,1) ON CONFLICT(org_id,user_id) DO UPDATE SET role=excluded.role,active=1', (invitation['org_id'], self.user['id'], invitation['role']))
            self.db.execute('UPDATE invitations SET consumed=1 WHERE token=?', (invitation['token'],))
            return self.session_view()
        if parts[0] == 'applications':
            return self.applications(method, parts[1:], data, query)
        if parts[0] == 'resumes':
            return self.resumes(method, parts[1:], data, query)
        if parts[0] == 'alerts':
            return self.alerts(method, parts[1:], data)
        if parts[0] == 'messages':
            return self.messages(method, parts[1:], data)
        if parts[0] == 'reports':
            return self.reports(method, parts[1:], data, query)
        if parts[0] == 'notifications':
            self.auth()
            if method == 'GET':
                return {'items': self.rows('SELECT * FROM notifications WHERE user_id=? ORDER BY created DESC LIMIT 100', (self.user['id'],))}
            self.db.execute('UPDATE notifications SET seen=1 WHERE user_id=?', (self.user['id'],))
            return {'ok': True}
        if parts == ['saved']:
            self.auth()
            jobs = self.rows("SELECT j.*,o.name AS company,o.verification FROM saved_jobs s JOIN jobs j ON j.id=s.job_id JOIN organizations o ON o.id=j.org_id WHERE s.user_id=? AND j.state NOT IN ('removed','draft','in_review') AND o.verification!='suspended' ORDER BY j.created DESC", (self.user['id'],))
            return {'items': [self.job_view(j, True) for j in jobs]}
        raise Fault('not_found', 'No encontramos esta operación.', 404)

    def authentication(self, method, action, data):
        require(method == 'POST', 'Método no permitido.', 'method', 405)
        if action == 'logout':
            self.db.execute('DELETE FROM sessions WHERE token=?', (secret_hash(self.token),))
            return {'ok': True}
        email = text(data, 'email', 5, 254).lower()
        require(re.fullmatch(r'[^\s@]+@[^\s@]+\.[^\s@]+', email), 'Escribe un correo válido.')
        user = self.one('SELECT * FROM users WHERE email=? AND active=1', (email,))
        if action == 'register':
            require(not user, 'Este correo ya tiene una cuenta.', 'conflict', 409)
            password = text(data, 'password', 10, 128)
            name = text(data, 'name', 2, 100)
            user_id = uid()
            self.insert('users', id=user_id, email=email, password=password_hash(password), name=name, created=now())
            return self.issue_code(user_id, 'verify')
        if action in {'recover', 'resend'}:
            if user:
                return self.issue_code(user['id'], 'reset' if action == 'recover' else 'verify')
            return {'message': 'Si existe una cuenta, se generó una instrucción de acceso.'}
        if action in {'verify', 'reset'}:
            require(user, 'El código no es válido o venció.')
            code = self.one('SELECT * FROM codes WHERE token=? AND user_id=? AND purpose=? AND expires>?', (secret_hash(text(data, 'code', 10, 200)), user['id'], 'verify' if action == 'verify' else 'reset', now()))
            require(code, 'El código no es válido o venció.')
            if action == 'reset':
                self.db.execute('UPDATE users SET password=? WHERE id=?', (password_hash(text(data, 'password', 10, 128)), user['id']))
                self.db.execute('DELETE FROM sessions WHERE user_id=?', (user['id'],))
            self.db.execute('UPDATE users SET verified=1 WHERE id=?', (user['id'],))
            self.db.execute('DELETE FROM codes WHERE token=?', (code['token'],))
            return {'message': 'Listo. Ya puedes iniciar sesión.'}
        require(action == 'login', 'Operación no disponible.')
        password = text(data, 'password', 1, 128)
        require(user and hmac.compare_digest(password_hash(password, user['password'].split(':')[0]), user['password']), 'Correo o contraseña incorrectos.', 'credentials', 401)
        require(user['verified'], 'Verifica tu correo antes de entrar.', 'unverified', 403)
        token = secrets.token_urlsafe(40)
        self.insert('sessions', token=secret_hash(token), user_id=user['id'], expires=future(days=7))
        self.user = user
        return {**self.session_view(), 'token': token}

    def issue_code(self, user_id, purpose):
        token = secrets.token_urlsafe(24)
        self.db.execute('DELETE FROM codes WHERE user_id=? AND purpose=?', (user_id, purpose))
        self.insert('codes', token=secret_hash(token), user_id=user_id, purpose=purpose, expires=future(minutes=20))
        # Local development delivery only; never logs contact or passwords.
        directory = Path(self.platform.path).parent / 'mailbox'
        directory.mkdir(exist_ok=True)
        (directory / f'{user_id}-{purpose}.json').write_text(pack({'code': token, 'purpose': purpose}), encoding='utf-8')
        return {'message': 'Código generado en el buzón local de desarrollo. Vence en 20 minutos.', 'delivery': 'local_mailbox'}

    def contact(self, data):
        phone = re.sub(r'[\s()+-]', '', str(data.get('phone', '')))
        if phone.startswith('51'):
            phone = phone[2:]
        if not re.fullmatch(r'9\d{8}', phone):
            raise Fault('validation', 'Revisa tu celular.', fields={'phone': 'Ingresa un celular peruano de 9 dígitos.'})
        email = str(data.get('email', '')).strip()
        require(not email or re.fullmatch(r'[^\s@]+@[^\s@]+\.[^\s@]+', email), 'Revisa el correo opcional.')
        return phone, email

    def criteria(self, data):
        result = {k: str(data.get(k, '')).strip() for k in ('q', 'district', 'zone', 'mode', 'type', 'level', 'period', 'min_salary', 'days', 'sort')}
        result['q'] = normalize(result['q'])[:150]
        require(not result['district'] or result['district'] in DISTRICTS, 'Solo admitimos distritos de Lima.')
        require(not result['zone'] or result['zone'] in set(DISTRICTS.values()), 'Elige una zona de Lima.')
        for key, options in [('mode', MODES), ('type', TYPES), ('level', LEVELS), ('period', {'month', 'day', 'job', 'hour'}), ('sort', {'recent', 'relevance'})]:
            require(not result[key] or result[key] in options, 'Revisa los filtros.')
        require(not result['days'] or result['days'] in {'1', '7', '30'}, 'Revisa el filtro de fecha.')
        if result['min_salary']:
            require(result['min_salary'].isdigit() and int(result['min_salary']) <= 100000, 'Revisa el salario mínimo.')
            require(result['period'], 'Elige el periodo del salario para compararlo.')
        return {k: v for k, v in result.items() if v}

    def search(self, query):
        criteria = self.criteria(query)
        args = []
        where = ["j.state='published'", "o.verification!='suspended'", "(json_extract(j.data,'$.deadline')='' OR json_extract(j.data,'$.deadline')>?)"]
        args.append(now())
        for key in ('district', 'mode', 'type', 'level'):
            if key in criteria:
                where.append(f"json_extract(j.data,'$.{key}')=?")
                args.append(criteria[key])
        if 'zone' in criteria:
            districts = [d for d, z in DISTRICTS.items() if z == criteria['zone']]
            where.append("json_extract(j.data,'$.district') IN (" + ','.join('?' for _ in districts) + ')')
            args.extend(districts)
        if 'days' in criteria:
            where.append('j.created>=?')
            args.append(future(days=-int(criteria['days'])))
        if 'min_salary' in criteria:
            where.extend(["json_extract(j.data,'$.salary_min')>=?", "json_extract(j.data,'$.period')=?", "json_extract(j.data,'$.currency')='PEN'"])
            args.extend([int(criteria['min_salary']), criteria['period']])
        terms = criteria.get('q', '').split()
        for term in terms:
            where.append("instr(j.search || ' ' || normalize(o.name),?)>0")
            args.append(term)
        # The title match is explicit and stable; no invented fit percentages.
        rank = ' + '.join("CASE WHEN instr(normalize(json_extract(j.data,'$.title')),?)>0 THEN 2 ELSE 1 END" for _ in terms) if terms and criteria.get('sort') == 'relevance' else '0'
        rank_args = terms if rank != '0' else []
        signature = secret_hash(pack(criteria))
        cursor = None
        if query.get('cursor'):
            try:
                cursor = json.loads(base64.urlsafe_b64decode(query['cursor']))
                require(cursor['signature'] == signature, 'Actualiza la búsqueda.', 'conflict', 409)
            except (ValueError, KeyError):
                raise Fault('validation', 'El cursor de búsqueda no es válido.')
        anchor = cursor['anchor'] if cursor else now()
        where.append('j.created<=?')
        args.append(anchor)
        sql = f"SELECT j.*,o.name AS company,o.verification,({rank}) AS rank FROM jobs j JOIN organizations o ON o.id=j.org_id WHERE {' AND '.join(where)}"
        if cursor:
            sql = 'SELECT * FROM (' + sql + ') WHERE (rank,created,id)<(?,?,?)'
            args.extend([cursor['rank'], cursor['created'], cursor['id']])
        rows = self.rows(sql + ' ORDER BY rank DESC,created DESC,id DESC LIMIT 21', rank_args + args)
        more = len(rows) > 20
        rows = rows[:20]
        next_cursor = ''
        if more:
            last = rows[-1]
            next_cursor = base64.urlsafe_b64encode(pack({'signature': signature, 'anchor': anchor, **{k: last[k] for k in ('rank', 'created', 'id')}}).encode()).decode()
        available = self.one("SELECT 1 FROM jobs j JOIN organizations o ON o.id=j.org_id WHERE j.state='published' AND o.verification!='suspended' AND (json_extract(j.data,'$.deadline')='' OR json_extract(j.data,'$.deadline')>?) LIMIT 1", (now(),))
        return {'items': [self.job_view(j, True) for j in rows], 'cursor': next_cursor, 'criteria': criteria, 'catalog_empty': not bool(available)}

    def validate_job(self, data, partial=False):
        result = {key: text(data, key, 0 if partial else minimum, maximum) for key, minimum, maximum in [('title', 5, 120), ('description', 30, 6000), ('requirements', 0, 3000), ('desirable', 0, 3000), ('benefits', 0, 3000), ('skills', 0, 600), ('schedule', 0, 300), ('address', 0, 300), ('category', 0, 100)]}
        for key, options, default in [('type', TYPES, 'part_time'), ('mode', MODES, 'onsite'), ('level', LEVELS, 'none'), ('period', {'month', 'day', 'job', 'hour'}, 'month'), ('method', {'internal', 'external'}, 'internal')]:
            result[key] = data.get(key, default)
            require(result[key] in options, f'Revisa {key}.')
        result['district'] = data.get('district', '')
        require(result['district'] in DISTRICTS or partial and not result['district'], 'Elige uno de los 43 distritos de Lima.')
        require(partial or result['mode'] == 'remote' or result['address'], 'Escribe la dirección del trabajo.')
        result.update(currency='PEN', geographic_scope='Lima', requires_cv=bool(data.get('requires_cv')))
        for key in ('salary_min', 'salary_max'):
            value = data.get(key)
            require(value in ('', None) or isinstance(value, int) and not isinstance(value, bool) and 0 <= value <= 100000, 'Revisa el salario.')
            result[key] = None if value in ('', None) else value
        require((result['salary_min'] is None) == (result['salary_max'] is None), 'Completa ambos extremos del salario o deja ambos vacíos.')
        require(result['salary_min'] is None or result['salary_max'] >= result['salary_min'], 'El máximo debe ser mayor o igual al mínimo.')
        result['deadline'] = text(data, 'deadline', maximum=50)
        if result['deadline']:
            try:
                deadline = datetime.fromisoformat(result['deadline'])
                require(deadline.tzinfo is not None, 'Indica la zona horaria del plazo.')
                result['deadline'] = deadline.astimezone(timezone.utc).isoformat()
            except ValueError:
                raise Fault('validation', 'Revisa la fecha límite.')
            require(partial or result['deadline'] > now(), 'La fecha límite ya pasó.')
        result['external_url'] = text(data, 'external_url', maximum=1000)
        if result['method'] == 'external' and not partial:
            https(result['external_url'])
        questions = data.get('questions', [])
        require(isinstance(questions, list) and len(questions) <= 8, 'Admite hasta 8 preguntas laborales.')
        result['questions'] = []
        for question in questions:
            require(isinstance(question, dict), 'Revisa las preguntas.')
            kind = question.get('type', 'short')
            require(kind in {'yes_no', 'single', 'number', 'short'}, 'Revisa el tipo de pregunta.')
            label = text(question, 'label', 5, 200)
            question_id = text(question, 'id', 1, 80)
            require(question_id not in {q['id'] for q in result['questions']}, 'Las preguntas deben tener identificadores únicos.')
            options = question.get('options', [])
            require(isinstance(options, list) and all(isinstance(o, str) and 0 < len(o) <= 100 for o in options), 'Revisa las opciones.')
            require(kind != 'single' or 2 <= len(set(options)) <= 8, 'Incluye entre 2 y 8 opciones distintas.')
            result['questions'].append({'id': question_id, 'label': label, 'type': kind, 'required': bool(question.get('required')), 'options': options})
        return result

    def jobs(self, method, parts, data, query):
        if not parts:
            if method == 'GET':
                return self.search(query)
            self.auth()
            org_id = text(data, 'org_id', 1, 80)
            self.member(org_id)
            request_key = text(data, 'request_key', 8, 120)
            previous = self.one('SELECT id FROM jobs WHERE author=? AND request_key=?', (self.user['id'], request_key))
            if previous:
                return self.job_view(self.job(previous['id'], manage=True))
            self.rate('create_job')
            job_data = self.validate_job(data, partial=True)
            job_id = uid()
            stamp = now()
            self.insert('jobs', id=job_id, org_id=org_id, author=self.user['id'], request_key=request_key, state='draft', data=pack(job_data), search=normalize(' '.join(str(v) for v in job_data.values())), created=stamp, updated=stamp)
            self.insert('assignments', job_id=job_id, user_id=self.user['id'])
            self.insert('revisions', job_id=job_id, revision=1, data=pack(job_data), created=stamp)
            return self.job_view(self.job(job_id, manage=True))
        job_id = parts[0]
        if len(parts) == 1:
            if method == 'GET':
                return self.job_view(self.job(job_id, manage=query.get('manage') == '1', public=query.get('manage') != '1'), True)
            job = self.job(job_id, manage=True)
            require(job['state'] not in {'closed', 'removed'}, 'Duplica esta vacante para crear una nueva.', 'conflict', 409)
            require(data.get('revision') == job['revision'], 'La vacante cambió. Recarga antes de editar.', 'conflict', 409)
            job_data = self.validate_job(data, partial=job['state'] == 'draft')
            revision = job['revision'] + 1
            self.db.execute('UPDATE jobs SET data=?,search=?,revision=?,updated=? WHERE id=?', (pack(job_data), normalize(' '.join(str(v) for v in job_data.values())), revision, now(), job_id))
            self.insert('revisions', job_id=job_id, revision=revision, data=pack(job_data), created=now())
            return self.job_view(self.job(job_id, manage=True))
        action = parts[1]
        if action == 'state':
            job = self.job(job_id, manage=True)
            require(data.get('revision') == job['revision'], 'La vacante cambió. Actualiza la pantalla.', 'conflict', 409)
            target = data.get('state')
            allowed = {'draft': {'in_review'}, 'in_review': {'draft'}, 'published': {'paused', 'closed'}, 'paused': {'published', 'closed'}}
            if job['verification'] == 'approved':
                allowed['draft'].add('published')
            require(target in allowed.get(job['state'], set()), 'Ese cambio de estado no está disponible.', 'conflict', 409)
            if target in {'published', 'in_review'}:
                self.validate_job(json.loads(job['data']))
            self.db.execute('UPDATE jobs SET state=?,revision=revision+1,updated=? WHERE id=?', (target, now(), job_id))
            self.insert('revisions', job_id=job_id, revision=job['revision']+1, data=job['data'], created=now())
            self.audit('job_'+target, job_id, 'Cambio solicitado por el empleador')
            if target == 'published':
                self.publication_notifications(job_id)
            return self.job_view(self.job(job_id, manage=True))
        if action == 'duplicate':
            job = self.job(job_id, manage=True)
            duplicate = json.loads(job['data'])
            duplicate.update(org_id=job['org_id'], deadline='', request_key=uid())
            return self.jobs('POST', [], duplicate, {})
        if action == 'candidates':
            self.job(job_id, manage=True)
            items = [self.application_view(a['id']) for a in self.rows('SELECT id FROM applications WHERE job_id=? ORDER BY created DESC', (job_id,))]
            if query.get('state'):
                items = [a for a in items if a['state'] == query['state']]
            if query.get('q'):
                items = [a for a in items if normalize(query['q']) in normalize(a['data']['profile'].get('name', ''))]
            return {'items': items}
        self.auth()
        if action == 'save':
            if method == 'DELETE':
                self.db.execute('DELETE FROM saved_jobs WHERE user_id=? AND job_id=?', (self.user['id'], job_id))
            else:
                self.job(job_id, public=True)
                self.db.execute('INSERT OR IGNORE INTO saved_jobs VALUES (?,?)', (self.user['id'], job_id))
            return {'saved': method != 'DELETE'}
        if action == 'draft':
            if method == 'GET':
                draft = self.one('SELECT data FROM drafts WHERE user_id=? AND job_id=?', (self.user['id'], job_id))
                return json.loads(draft['data']) if draft else {}
            if method == 'DELETE':
                self.db.execute('DELETE FROM drafts WHERE user_id=? AND job_id=?', (self.user['id'], job_id))
            else:
                self.job(job_id, public=True)
                require(len(pack(data)) < 30000, 'El borrador es demasiado largo.')
                self.db.execute('INSERT INTO drafts VALUES (?,?,?,?) ON CONFLICT(user_id,job_id) DO UPDATE SET data=excluded.data,updated=excluded.updated', (self.user['id'], job_id, pack(data), now()))
            return {'ok': True}
        if action == 'apply':
            return self.submit(job_id, data)
        if action == 'external':
            job = self.job(job_id, public=True)
            job_data = json.loads(job['data'])
            require(job_data['method'] == 'external', 'Esta oferta acepta postulaciones en Plansol.')
            state = data.get('state', 'opened')
            require(state in {'opened', 'self_reported_applied', 'self_reported_interview', 'archived', 'unarchive'}, 'Revisa el seguimiento.')
            previous = self.one('SELECT * FROM external_tracking WHERE user_id=? AND job_id=?', (self.user['id'], job_id))
            if state == 'opened':
                require(self.job_view(job)['accepting'], 'Esta vacante cerró.', 'closed', 409)
                https(job_data['external_url'])
            else:
                require(previous, 'Abre primero el sitio externo.')
            history = json.loads(previous['history']) if previous else []
            if not history or history[-1]['state'] != state:
                history.append({'state': state, 'at': now(), 'source': 'technical' if state == 'opened' else 'candidate'})
            next_state = previous['state'] if previous and state in {'opened', 'archived', 'unarchive'} else state
            archived = int(state == 'archived') if state in {'archived', 'unarchive'} else previous['archived'] if previous else 0
            self.db.execute('INSERT INTO external_tracking VALUES (?,?,?,?,?) ON CONFLICT(user_id,job_id) DO UPDATE SET state=excluded.state,archived=excluded.archived,history=excluded.history', (self.user['id'], job_id, next_state, archived, pack(history)))
            return {'url': job_data['external_url'], 'state': next_state}
        raise Fault('not_found', 'Operación no disponible.', 404)

    def submit(self, job_id, data):
        user_id = self.auth()
        previous = self.one('SELECT id FROM applications WHERE user_id=? AND job_id=?', (user_id, job_id))
        if previous:
            return self.application_view(previous['id'])
        job = self.job(job_id, public=True)
        require(self.job_view(job)['accepting'], 'Esta vacante ya no acepta postulaciones. Tu borrador se conserva.', 'closed', 409)
        require(not self.one('SELECT 1 FROM memberships WHERE org_id=? AND user_id=? AND active=1', (job['org_id'], user_id)), 'Usa una cuenta candidata distinta para postular a tu empresa.')
        job_data = json.loads(job['data'])
        require(job_data['method'] == 'internal', 'Postula desde el sitio externo indicado.')
        require(data.get('revision') == job['revision'], 'La oferta cambió. Revisa las condiciones y preguntas antes de enviar.', 'revision_changed', 409)
        phone, email = self.contact(data)
        message = text(data, 'message', 15, 3000)
        answers = data.get('answers', {})
        require(isinstance(answers, dict), 'Revisa las respuestas.')
        valid_answers = {}
        for question in job_data['questions']:
            value = answers.get(question['id'])
            require(not question['required'] or value not in ('', None), f'Responde: {question["label"]}')
            if value not in ('', None):
                kind = question['type']
                require((kind == 'yes_no' and isinstance(value, bool)) or (kind == 'single' and value in question['options']) or (kind == 'number' and isinstance(value, (int, float)) and not isinstance(value, bool) and abs(value) < 1e9) or (kind == 'short' and isinstance(value, str) and len(value) <= 1000), f'Revisa: {question["label"]}')
            valid_answers[question['id']] = value
        resume_id = data.get('resume_id') or None
        require(not job_data['requires_cv'] or resume_id, 'Esta vacante requiere un CV.')
        if resume_id:
            require(self.one('SELECT id FROM resumes WHERE id=? AND user_id=?', (resume_id, user_id)), 'El CV no pertenece a tu biblioteca.', 'forbidden', 403)
        request_key = text(data, 'request_key', 8, 120)
        require(not self.one('SELECT 1 FROM applications WHERE user_id=? AND request_key=?', (user_id, request_key)), 'Esta clave corresponde a otra postulación.', 'conflict', 409)
        self.rate('apply', 60)
        snapshot = {k: v for k, v in self.profile_view().items() if k not in {'account_email', 'role', 'discoverable'}}
        snapshot['phone'], snapshot['email'] = phone, email
        payload = {'profile': snapshot, 'phone': phone, 'email': email, 'message': message, 'answers': valid_answers, 'job': job_data, 'company': job['company']}
        app_id = uid()
        self.insert('applications', id=app_id, user_id=user_id, job_id=job_id, revision=job['revision'], resume_id=resume_id, request_key=request_key, data=pack(payload), created=now())
        self.event(app_id, 'submitted', 'Postulación enviada')
        self.db.execute('DELETE FROM drafts WHERE user_id=? AND job_id=?', (user_id, job_id))
        self.team_notify(job, 'application:'+app_id, 'Recibiste una postulación', 'application/'+app_id)
        return self.application_view(app_id)

    def application_view(self, app_id):
        app, job, own = self.application(app_id)
        result = {k: v for k, v in app.items() if k != 'request_key'}
        result['data'] = json.loads(app['data'])
        hidden = job['state'] == 'removed' or job['verification'] == 'suspended'
        if hidden:
            result['data']['job'] = {'title': 'Anuncio retirado', 'type': 'unknown'}
        result['job_state'] = 'removed' if hidden else job['state']
        result['own'] = own
        result['events'] = self.rows('SELECT kind,detail,created FROM events WHERE app_id=? ORDER BY created,id', (app_id,))
        result['preference'] = self.one('SELECT archived,shortlisted,note FROM application_preferences WHERE app_id=? AND user_id=?', (app_id, self.user['id'])) or {'archived': 0, 'shortlisted': 0, 'note': ''}
        result['resume'] = self.one('SELECT id,name,created FROM resumes WHERE id=?', (app['resume_id'],))
        result['interviews'] = [{**r, 'data': json.loads(r['data']), 'history': json.loads(r['history'])} for r in self.rows('SELECT * FROM interviews WHERE app_id=? ORDER BY created DESC', (app_id,))]
        result['conversation'] = self.one('SELECT id,blocked FROM conversations WHERE app_id=?', (app_id,))
        agreement = self.one('SELECT * FROM agreements WHERE app_id=?', (app_id,))
        result['agreement'] = {**agreement, 'data': json.loads(agreement['data'])} if agreement else None
        return result

    def applications(self, method, parts, data, query):
        self.auth()
        if not parts:
            items = [self.application_view(a['id']) for a in self.rows('SELECT id FROM applications WHERE user_id=? ORDER BY created DESC', (self.user['id'],))]
            external = []
            for row in self.rows('SELECT * FROM external_tracking WHERE user_id=?', (self.user['id'],)):
                job = self.job(row['job_id'])
                hidden = job['state'] == 'removed' or job['verification'] == 'suspended'
                external.append({**row, 'history': json.loads(row['history']), 'job': {'id': job['id'], 'title': 'Anuncio retirado', 'company': ''} if hidden else self.job_view(job)})
            return {'items': items, 'external': external}
        app_id = parts[0]
        if len(parts) == 1:
            return self.application_view(app_id)
        app, job, own = self.application(app_id)
        action = parts[1]
        if action == 'preference':
            preference = self.one('SELECT * FROM application_preferences WHERE app_id=? AND user_id=?', (app_id, self.user['id'])) or {'archived': 0, 'shortlisted': 0, 'note': ''}
            preference.update({k: data[k] for k in ('archived', 'shortlisted', 'note') if k in data})
            require(isinstance(preference['note'], str) and len(preference['note']) <= 3000, 'La nota admite hasta 3000 caracteres.')
            self.db.execute('INSERT INTO application_preferences VALUES (?,?,?,?,?) ON CONFLICT(app_id,user_id) DO UPDATE SET archived=excluded.archived,shortlisted=excluded.shortlisted,note=excluded.note', (app_id, self.user['id'], bool(preference['archived']), bool(preference['shortlisted']), preference['note']))
        elif action == 'stage':
            require(data.get('version') == app['version'], 'Otra persona actualizó esta postulación. Recarga para continuar.', 'conflict', 409)
            target = data.get('state')
            allowed = ({'withdrawn'} if app['state'] in ACTIVE else set()) if own else STAGES.get(app['state'], set())
            if own and app['state'] == 'offer':
                allowed.add('offer_declined')
            require(target in allowed, 'Este cambio no está permitido.', 'forbidden', 403)
            self.db.execute('UPDATE applications SET state=?,version=version+1 WHERE id=?', (target, app_id))
            event_id = self.event(app_id, target, text(data, 'detail', maximum=500) or target)
            if target in {'withdrawn', 'rejected', 'hired', 'offer_declined'}:
                for interview in self.rows("SELECT * FROM interviews WHERE app_id=? AND state IN ('proposed','confirmed','rescheduled','change_requested')", (app_id,)):
                    history = json.loads(interview['history']) + [{'at': now(), 'actor': self.user['id'], 'state': 'cancelled', 'reason': target, 'data': json.loads(interview['data'])}]
                    self.db.execute("UPDATE interviews SET state='cancelled',version=version+1,history=? WHERE id=?", (pack(history), interview['id']))
            if own:
                self.team_notify(job, event_id, 'Una candidatura cambió de estado', 'application/'+app_id)
            else:
                self.notify(app['user_id'], event_id, 'Tu postulación tiene una actualización', 'application/'+app_id)
        elif action == 'contact':
            require(not own, 'El empleador inicia la conversación.', 'forbidden', 403)
            require(app['state'] in ACTIVE, 'La candidatura ya finalizó.', 'closed', 409)
            self.db.execute('INSERT OR IGNORE INTO conversations VALUES (?,?,0)', (uid(), app_id))
        elif action == 'interviews':
            return self.interview(app, job, own, parts[2:] if len(parts)>2 else [], data)
        elif action == 'agreement':
            return self.agreement(app, job, own, data)
        else:
            raise Fault('not_found', 'Operación no disponible.', 404)
        return self.application_view(app_id)

    def resumes(self, method, parts, data, query):
        user_id = self.auth()
        if parts:
            resume = self.one('SELECT * FROM resumes WHERE id=?', (parts[0],))
            require(resume, 'CV no disponible.', 'not_found', 404)
            if resume['user_id'] != user_id:
                app, _, own = self.application(query.get('application', ''))
                require(not own and app['resume_id'] == resume['id'], 'No tienes acceso a este CV.', 'forbidden', 403)
            return {'name': resume['name'], 'content': base64.b64encode(resume['content']).decode()}
        if method == 'GET':
            return {'items': self.rows('SELECT id,name,created FROM resumes WHERE user_id=? ORDER BY created DESC', (user_id,))}
        self.rate('resume', 20)
        try:
            content = base64.b64decode(data.get('content', ''), validate=True)
        except ValueError:
            raise Fault('validation', 'No pudimos leer el PDF.')
        require(50 <= len(content) <= 3 * 1024 * 1024 and content.startswith(b'%PDF-') and b'%%EOF' in content[-2048:], 'Elige un PDF válido de hasta 3 MB.')
        require(not any(marker in content for marker in (b'/JavaScript', b'/JS', b'/Launch', b'/EmbeddedFile')), 'Usa un PDF sin scripts ni archivos incrustados.')
        name = text(data, 'name', 1, 150)
        require(name.lower().endswith('.pdf') and '/' not in name and '\\' not in name, 'El CV debe tener nombre .pdf.')
        resume_id = uid()
        self.insert('resumes', id=resume_id, user_id=user_id, name=name, digest=hashlib.sha256(content).hexdigest(), content=content, created=now())
        return {'id': resume_id, 'name': name}

    def organizations(self, method, parts, data):
        if not parts:
            self.auth()
            if method == 'GET':
                return {'items': self.session_view()['memberships']}
            self.rate('organization', 10)
            key = text(data, 'request_key', 8, 120)
            previous = self.one('SELECT id FROM organizations WHERE creator=? AND request_key=?', (self.user['id'], key))
            if previous:
                return self.organizations('GET', [previous['id']], {})
            name = text(data, 'name', 3, 100)
            require(data.get('district') in DISTRICTS, 'Elige un distrito de Lima.')
            org_id = uid()
            payload = {k: text(data, k, maximum=3000) for k in ('description', 'industry', 'website', 'logo_url')}
            if payload['website']:
                https(payload['website'])
            if payload['logo_url']:
                https(payload['logo_url'])
            self.insert('organizations', id=org_id, creator=self.user['id'], request_key=key, name=name, district=data['district'], data=pack(payload))
            self.insert('memberships', org_id=org_id, user_id=self.user['id'], role='owner')
            self.audit('organization_created', org_id, 'Pendiente de revisión; puede crear borradores y solicitar publicación.')
            return self.organizations('GET', [org_id], {})
        org_id = parts[0]
        org = self.one('SELECT * FROM organizations WHERE id=?', (org_id,))
        require(org and org['verification'] != 'suspended', 'Este empleador no está disponible.', 'unavailable', 404)
        if len(parts) == 1:
            if method == 'PUT':
                self.member(org_id, admin=True)
                require(data.get('version') == org['version'], 'El perfil cambió. Actualiza la página.', 'conflict', 409)
                name = text(data, 'name', 3, 100)
                require(data.get('district') in DISTRICTS, 'Elige un distrito de Lima.')
                payload = {k: text(data, k, maximum=3000) for k in ('description', 'industry', 'website', 'logo_url')}
                if payload['website']:
                    https(payload['website'])
                if payload['logo_url']:
                    https(payload['logo_url'])
                self.db.execute("UPDATE organizations SET name=?,district=?,data=?,version=version+1,verification='pending' WHERE id=?", (name, data['district'], pack(payload), org_id))
                return self.organizations('GET', [org_id], {})
            jobs = self.rows("SELECT j.*,o.name AS company,o.verification FROM jobs j JOIN organizations o ON o.id=j.org_id WHERE j.org_id=? AND j.state='published'", (org_id,))
            return {**json.loads(org['data']), **{k: org[k] for k in ('id', 'name', 'district', 'verification', 'version')}, 'jobs': [self.job_view(j, True) for j in jobs if self.job_view(j)['accepting']], 'following': bool(self.user and self.one('SELECT 1 FROM follows WHERE user_id=? AND org_id=?', (self.user['id'], org_id)))}
        action = parts[1]
        if action == 'follow':
            self.auth()
            if method == 'DELETE':
                self.db.execute('DELETE FROM follows WHERE user_id=? AND org_id=?', (self.user['id'], org_id))
            else:
                self.db.execute('INSERT OR IGNORE INTO follows VALUES (?,?)', (self.user['id'], org_id))
            return {'following': method != 'DELETE'}
        member = self.member(org_id)
        if action == 'jobs':
            jobs = self.rows('SELECT j.*,o.name AS company,o.verification FROM jobs j JOIN organizations o ON o.id=j.org_id WHERE j.org_id=? ORDER BY j.created DESC', (org_id,))
            if member['role'] == 'recruiter':
                assigned = {r['job_id'] for r in self.rows('SELECT job_id FROM assignments WHERE user_id=?', (self.user['id'],))}
                jobs = [j for j in jobs if j['id'] in assigned]
            items = []
            for job in jobs:
                count = self.one('SELECT count(*) AS total FROM applications WHERE job_id=?', (job['id'],))['total']
                external = self.one('SELECT count(*) AS total FROM external_tracking WHERE job_id=?', (job['id'],))['total']
                items.append({**self.job_view(job), 'applications_count': count, 'external_visitors': external})
            return {'items': items}
        self.member(org_id, admin=True)
        if action == 'team':
            if method == 'GET':
                return {'items': self.rows('SELECT m.*,u.name,u.email FROM memberships m JOIN users u ON u.id=m.user_id WHERE m.org_id=?', (org_id,))}
            target = text(data, 'user_id', 1, 80)
            current = self.one('SELECT m.* FROM memberships m JOIN users u ON u.id=m.user_id WHERE m.org_id=? AND m.user_id=? AND u.active=1', (org_id, target))
            require(current, 'El miembro no está disponible.')
            role = data.get('role', current['role'])
            active = bool(data.get('active', True))
            require(role in {'owner', 'admin', 'recruiter'}, 'Revisa el permiso.')
            require(member['role'] == 'owner' or current['role'] == 'recruiter' and role == 'recruiter', 'Solo un propietario gestiona administradores y propietarios.', 'forbidden', 403)
            if role == 'owner':
                require(current['active'], 'Activa al miembro antes de transferir la propiedad.')
            if current['role'] == 'owner' and (role != 'owner' or not active):
                require(self.one("SELECT 1 FROM memberships m JOIN users u ON u.id=m.user_id WHERE m.org_id=? AND m.user_id!=? AND m.role='owner' AND m.active=1 AND u.active=1", (org_id, target)), 'Debe quedar al menos un propietario activo.')
            self.db.execute('UPDATE memberships SET role=?,active=? WHERE org_id=? AND user_id=?', (role, active, org_id, target))
            if 'job_ids' in data:
                require(isinstance(data['job_ids'], list), 'Revisa las vacantes asignadas.')
                self.db.execute('DELETE FROM assignments WHERE user_id=? AND job_id IN (SELECT id FROM jobs WHERE org_id=?)', (target, org_id))
                for job_id in set(data['job_ids']):
                    require(self.job(job_id)['org_id'] == org_id, 'La vacante pertenece a otra empresa.', 'forbidden', 403)
                    self.insert('assignments', job_id=job_id, user_id=target)
            self.audit('membership_updated', org_id+':'+target, f'role={role}; active={active}')
            return {'ok': True}
        if action == 'invite':
            self.rate('invite', 20)
            email = text(data, 'email', 5, 254).lower()
            require(re.fullmatch(r'[^\s@]+@[^\s@]+\.[^\s@]+', email), 'Revisa el correo.')
            role = data.get('role', 'recruiter')
            require(role in {'admin', 'recruiter'} and (role != 'admin' or member['role'] == 'owner'), 'No puedes asignar ese permiso.', 'forbidden', 403)
            token = secrets.token_urlsafe(24)
            self.insert('invitations', token=secret_hash(token), org_id=org_id, email=email, role=role, expires=future(days=3))
            self.audit('invitation_created', org_id, 'Invitación vinculada a un destinatario; vence en 3 días.')
            return {'code': token, 'expires_in': '3 días'}
        raise Fault('not_found', 'Operación no disponible.', 404)

    def alerts(self, method, parts, data):
        self.auth()
        if parts == ['run']:
            return {'generated': self.run_alerts(self.user['id'])}
        if not parts:
            if method == 'GET':
                return {'items': [{**r, 'criteria': json.loads(r['criteria'])} for r in self.rows('SELECT * FROM alerts WHERE user_id=? ORDER BY name', (self.user['id'],))]}
            criteria = self.criteria(data.get('criteria', {}))
            signature = secret_hash(pack(criteria))
            previous = self.one('SELECT id FROM alerts WHERE user_id=? AND signature=?', (self.user['id'], signature))
            if previous:
                return previous
            alert_id = uid()
            frequency = data.get('frequency', 'daily')
            require(frequency in {'daily', 'weekly'}, 'Elige la frecuencia.')
            self.insert('alerts', id=alert_id, user_id=self.user['id'], signature=signature, name=text(data, 'name', 3, 100), criteria=pack(criteria), frequency=frequency)
            return {'id': alert_id}
        alert = self.one('SELECT * FROM alerts WHERE id=? AND user_id=?', (parts[0], self.user['id']))
        require(alert, 'Alerta no disponible.', 'not_found', 404)
        if method == 'DELETE':
            self.db.execute('DELETE FROM deliveries WHERE alert_id=?', (alert['id'],))
            self.db.execute('DELETE FROM alerts WHERE id=?', (alert['id'],))
        else:
            criteria = self.criteria(data.get('criteria', json.loads(alert['criteria'])))
            signature = secret_hash(pack(criteria))
            require(not self.one('SELECT 1 FROM alerts WHERE user_id=? AND signature=? AND id!=?', (self.user['id'], signature, alert['id'])), 'Ya tienes una alerta con esos filtros.', 'conflict', 409)
            name = text(data, 'name', 3, 100) if 'name' in data else alert['name']
            frequency = data.get('frequency', alert['frequency'])
            require(frequency in {'daily', 'weekly'}, 'Elige la frecuencia.')
            self.db.execute('UPDATE alerts SET name=?,criteria=?,signature=?,frequency=?,paused=? WHERE id=?', (name, pack(criteria), signature, frequency, bool(data.get('paused', alert['paused'])), alert['id']))
        return {'ok': True}

    def run_alerts(self, user_id=None):
        count = 0
        sql = 'SELECT * FROM alerts WHERE paused=0' + (' AND user_id=?' if user_id else '')
        for alert in self.rows(sql, (user_id,) if user_id else ()):
            delay = timedelta(days=7 if alert['frequency'] == 'weekly' else 1)
            if alert['last_run'] and datetime.fromisoformat(alert['last_run']) + delay > datetime.now(timezone.utc):
                continue
            criteria = json.loads(alert['criteria'])
            cursor = ''
            while True:
                result = self.search({**criteria, 'cursor': cursor})
                for job in result['items']:
                    inserted = self.db.execute('INSERT OR IGNORE INTO deliveries VALUES (?,?)', (alert['id'], job['id'])).rowcount
                    if inserted:
                        # Same job across equivalent or overlapping alerts notifies the user once.
                        self.notify(alert['user_id'], 'alert-job:'+job['id'], f'{alert["name"]}: {job["title"]}', 'job/'+job['id'])
                        count += 1
                cursor = result['cursor']
                if not cursor:
                    break
            self.db.execute('UPDATE alerts SET last_run=? WHERE id=?', (now(), alert['id']))
        return count

    def publication_notifications(self, job_id):
        job = self.job(job_id)
        for follower in self.rows('SELECT user_id FROM follows WHERE org_id=?', (job['org_id'],)):
            self.notify(follower['user_id'], 'follow-job:'+job_id, 'Un empleador que sigues publicó un trabajo', 'job/'+job_id)

    def interview(self, app, job, own, parts, data):
        require(app['state'] in ACTIVE, 'La candidatura ya finalizó.', 'closed', 409)
        existing = self.one('SELECT * FROM interviews WHERE id=? AND app_id=?', (parts[0], app['id'])) if parts else None
        require(not parts or existing, 'Entrevista no disponible.', 'not_found', 404)
        if existing:
            require(data.get('version') == existing['version'], 'La entrevista cambió. Recarga antes de continuar.', 'conflict', 409)
        state = data.get('state', 'proposed')
        allowed = {'confirmed', 'declined', 'change_requested'} if own else {'proposed', 'rescheduled', 'cancelled', 'completed'}
        require(state in allowed and (existing or not own and state == 'proposed'), 'Esta acción corresponde a la otra persona.', 'forbidden', 403)
        if existing:
            require(existing['state'] not in {'cancelled', 'completed', 'declined'}, 'Esta entrevista ya finalizó.', 'conflict', 409)
            if state in {'confirmed', 'declined', 'change_requested'}:
                require(existing['state'] in {'proposed', 'rescheduled', 'change_requested', 'confirmed'}, 'No puedes responder a esta entrevista.')
        payload = json.loads(existing['data']) if existing else {}
        if state in {'proposed', 'rescheduled'}:
            try:
                start = datetime.fromisoformat(str(data.get('start', '')))
                require(start.tzinfo and start > datetime.now(timezone.utc), 'Elige una fecha futura con zona horaria.')
            except ValueError:
                raise Fault('validation', 'Revisa la fecha y hora.')
            duration = data.get('duration', 30)
            require(isinstance(duration, int) and 10 <= duration <= 240, 'La duración debe estar entre 10 y 240 minutos.')
            mode = data.get('mode', 'onsite')
            require(mode in {'onsite', 'remote'}, 'Elige presencial o videollamada.')
            place = text(data, 'place', 5, 500)
            if mode == 'remote':
                https(place)
            payload = {'start': start.astimezone(timezone.utc).isoformat(), 'timezone': 'America/Lima', 'duration': duration, 'mode': mode, 'place': place}
        if state == 'completed':
            require(payload['start'] <= now() and existing['state'] == 'confirmed', 'Solo se puede completar una entrevista confirmada que ya empezó.')
        history = json.loads(existing['history']) if existing else []
        history.append({'at': now(), 'actor': self.user['id'], 'state': state, 'data': payload, 'note': text(data, 'note', maximum=500)})
        if existing:
            self.db.execute('UPDATE interviews SET state=?,data=?,history=?,version=version+1 WHERE id=?', (state, pack(payload), pack(history), existing['id']))
        else:
            self.insert('interviews', id=uid(), app_id=app['id'], state=state, data=pack(payload), history=pack(history), created=now())
        if state in {'proposed', 'rescheduled', 'confirmed'} and app['state'] in {'submitted', 'in_review'}:
            self.db.execute("UPDATE applications SET state='interviewing',version=version+1 WHERE id=?", (app['id'],))
            self.event(app['id'], 'interviewing', 'Entrevista propuesta por el empleador')
        event_id = self.event(app['id'], 'interview_'+state, 'Entrevista: '+state)
        if own:
            self.team_notify(job, event_id, 'Tienes una respuesta a la entrevista', 'application/'+app['id'])
        else:
            self.notify(app['user_id'], event_id, 'Tienes una actualización de entrevista', 'application/'+app['id'])
        return self.application_view(app['id'])

    def agreement(self, app, job, own, data):
        require(json.loads(app['data'])['job']['type'] == 'gig', 'Los acuerdos corresponden a trabajos puntuales.')
        previous = self.one('SELECT * FROM agreements WHERE app_id=?', (app['id'],))
        state = data.get('state', 'proposed')
        if not previous:
            require(state == 'proposed' and app['state'] in ACTIVE, 'No se puede proponer este acuerdo.')
            amount = data.get('amount')
            require(isinstance(amount, int) and 0 < amount <= 100000, 'Revisa el monto.')
            payload = {'amount': amount, 'scope': text(data, 'scope', 15, 1500), 'when': text(data, 'when', 3, 200)}
            self.insert('agreements', id=uid(), app_id=app['id'], author=self.user['id'], state=state, data=pack(payload))
        else:
            require(data.get('version') == previous['version'], 'El acuerdo cambió. Actualiza la pantalla.', 'conflict', 409)
            require((previous['state'] == 'proposed' and state == 'accepted' and previous['author'] != self.user['id']) or (previous['state'] == 'accepted' and state == 'completed'), 'El acuerdo necesita la aceptación de la otra persona.', 'forbidden', 403)
            self.db.execute('UPDATE agreements SET state=?,version=version+1 WHERE id=?', (state, previous['id']))
        event_id = self.event(app['id'], 'agreement_'+state, 'Acuerdo: '+state)
        self.notify(app['user_id'], event_id, 'Tu acuerdo tiene una actualización', 'application/'+app['id'])
        self.team_notify(job, event_id, 'Un acuerdo tiene una actualización', 'application/'+app['id'])
        return self.application_view(app['id'])

    def messages(self, method, parts, data):
        self.auth()
        if not parts:
            items = []
            for conversation in self.rows('SELECT * FROM conversations'):
                try:
                    app, job, own = self.application(conversation['app_id'])
                except Fault:
                    continue
                hidden = job['state'] == 'removed' or job['verification'] == 'suspended'
                items.append({**conversation, 'title': 'Anuncio retirado' if hidden else json.loads(app['data'])['job']['title'], 'company': job['company'], 'candidate': json.loads(app['data'])['profile']['name'], 'own': own})
            return {'items': items}
        conversation = self.one('SELECT * FROM conversations WHERE id=?', (parts[0],))
        require(conversation, 'Conversación no disponible.', 'not_found', 404)
        app, job, own = self.application(conversation['app_id'])
        if len(parts) > 1 and parts[1] == 'mute':
            self.db.execute('INSERT INTO conversation_preferences VALUES (?,?,?) ON CONFLICT(conversation_id,user_id) DO UPDATE SET muted=excluded.muted', (conversation['id'], self.user['id'], bool(data.get('muted'))))
            return {'ok': True}
        if method == 'POST':
            require(not conversation['blocked'] and job['verification'] != 'suspended' and job['state'] != 'removed' and app['state'] in ACTIVE, 'Esta conversación no admite nuevos mensajes.', 'forbidden', 403)
            self.rate('message', 120)
            key = text(data, 'request_key', 8, 120)
            body = text(data, 'body', 1, 3000)
            previous = self.one('SELECT * FROM messages WHERE sender=? AND request_key=?', (self.user['id'], key))
            if previous:
                require(previous['conversation_id'] == conversation['id'] and previous['body'] == body, 'La clave pertenece a otro mensaje.', 'conflict', 409)
            else:
                message_id = uid()
                self.insert('messages', id=message_id, conversation_id=conversation['id'], sender=self.user['id'], request_key=key, body=body, created=now())
                if own:
                    recipients = self.rows("SELECT m.user_id FROM memberships m WHERE m.org_id=? AND m.active=1 AND (m.role IN ('owner','admin') OR m.user_id IN (SELECT user_id FROM assignments WHERE job_id=?))", (job['org_id'], job['id']))
                else:
                    recipients = [{'user_id': app['user_id']}]
                for recipient in recipients:
                    muted = self.one('SELECT muted FROM conversation_preferences WHERE conversation_id=? AND user_id=?', (conversation['id'], recipient['user_id']))
                    if not muted or not muted['muted']:
                        self.notify(recipient['user_id'], 'message:'+message_id, 'Tienes un mensaje nuevo en Plansol', 'conversation/'+conversation['id'])
        preference = self.one('SELECT muted FROM conversation_preferences WHERE conversation_id=? AND user_id=?', (conversation['id'], self.user['id'])) or {'muted': 0}
        return {**conversation, **preference, 'items': self.rows('SELECT m.id,m.body,m.created,m.sender,u.name FROM messages m JOIN users u ON u.id=m.sender WHERE conversation_id=? ORDER BY m.created,m.id', (conversation['id'],))}

    def reports(self, method, parts, data, query):
        self.auth()
        moderator = self.user['role'] == 'moderator'
        if not parts and method == 'POST':
            self.rate('report', 10)
            kind = data.get('target_kind')
            target = text(data, 'target_id', 1, 80)
            require(kind in {'job', 'organization', 'message'}, 'Selecciona un recurso válido.')
            if kind == 'job':
                self.job(target, public=True)
            elif kind == 'organization':
                require(self.one('SELECT 1 FROM organizations WHERE id=?', (target,)), 'Empleador no disponible.')
            else:
                message = self.one('SELECT conversation_id FROM messages WHERE id=?', (target,))
                require(message, 'Mensaje no disponible.')
                self.messages('GET', [message['conversation_id']], {})
            reason = data.get('reason')
            require(reason in {'fee', 'impersonation', 'offensive', 'misleading', 'other'}, 'Elige un motivo.')
            report_id = uid()
            self.insert('reports', id=report_id, reporter=self.user['id'], target_kind=kind, target_id=target, reason=reason, evidence=text(data, 'evidence', maximum=2000), priority='high' if reason in {'fee', 'impersonation'} else 'normal', created=now())
            return {'id': report_id}
        require(moderator, 'Este espacio requiere permiso de moderación.', 'forbidden', 403)
        if not parts:
            items = self.rows('SELECT id,target_kind,target_id,reason,evidence,priority,state,assigned,decision,created FROM reports ORDER BY created DESC')
            if query.get('state'):
                items = [r for r in items if r['state'] == query['state']]
            return {'items': items, 'organizations': self.rows("SELECT id,name,district,verification,version FROM organizations WHERE verification IN ('pending','corrections')"), 'jobs': [self.job_view(self.job(j['id'])) for j in self.rows("SELECT id FROM jobs WHERE state='in_review'")]}
        if parts[0] == 'verify':
            org_id = text(data, 'org_id', 1, 80)
            state = data.get('state')
            require(state in {'approved', 'corrections'}, 'Elige una decisión.')
            org = self.one('SELECT * FROM organizations WHERE id=?', (org_id,))
            require(org and org['version'] == data.get('version'), 'El empleador cambió. Actualiza la cola.', 'conflict', 409)
            reason = text(data, 'reason', 10, 1000)
            self.db.execute('UPDATE organizations SET verification=?,version=version+1 WHERE id=?', (state, org_id))
            self.audit('verification_'+state, org_id, reason)
            self.notify(org['creator'], 'verification:'+uid(), 'La revisión de tu espacio tiene una respuesta', 'organization/'+org_id)
            return {'ok': True}
        if parts[0] == 'review-job':
            job = self.job(text(data, 'job_id', 1, 80))
            require(job['state'] == 'in_review' and data.get('revision') == job['revision'], 'El anuncio cambió. Actualiza la cola.', 'conflict', 409)
            state = data.get('state')
            require(state in {'draft', 'published'}, 'Elige aprobar o solicitar correcciones.')
            reason = text(data, 'reason', 10, 1000)
            if state == 'published':
                require(job['verification'] != 'suspended', 'El empleador está suspendido.')
                self.validate_job(json.loads(job['data']))
            self.db.execute('UPDATE jobs SET state=?,revision=revision+1,updated=? WHERE id=?', (state, now(), job['id']))
            self.insert('revisions', job_id=job['id'], revision=job['revision']+1, data=job['data'], created=now())
            self.audit('review_job_'+state, job['id'], reason)
            self.team_notify(job, 'review:'+uid(), 'La revisión de tu vacante tiene una respuesta', 'job/'+job['id'])
            if state == 'published':
                self.publication_notifications(job['id'])
            return {'ok': True}
        report = self.one('SELECT * FROM reports WHERE id=?', (parts[0],))
        require(report, 'Reporte no disponible.', 'not_found', 404)
        if method == 'GET':
            result = {k: v for k, v in report.items() if k != 'reporter'}
            if report['target_kind'] == 'job':
                result['resource'] = self.job_view(self.job(report['target_id']))
            elif report['target_kind'] == 'organization':
                org = self.one('SELECT name,district,data FROM organizations WHERE id=?', (report['target_id'],))
                result['resource'] = {**org, 'data': json.loads(org['data'])}
            else:
                result['resource'] = self.one('SELECT body,created FROM messages WHERE id=?', (report['target_id'],))
            return result
        require(report['state'] in {'open', 'assigned'}, 'Este reporte ya se resolvió.', 'conflict', 409)
        decision = data.get('decision')
        reason = text(data, 'reason', 10, 1000)
        require(decision in {'dismiss', 'correction', 'hide', 'suspend', 'assign'}, 'Elige una decisión.')
        kind, target = report['target_kind'], report['target_id']
        if decision == 'assign':
            self.db.execute("UPDATE reports SET assigned=?,state='assigned' WHERE id=?", (self.user['id'], report['id']))
        else:
            if decision in {'hide', 'suspend', 'correction'}:
                if kind == 'job':
                    job = self.job(target)
                    state = 'draft' if decision == 'correction' else 'removed'
                    self.db.execute('UPDATE jobs SET state=?,revision=revision+1,updated=? WHERE id=?', (state, now(), target))
                    self.insert('revisions', job_id=target, revision=job['revision']+1, data=job['data'], created=now())
                    self.team_notify(job, 'moderation:'+report['id'], 'Tu anuncio requiere atención: '+reason, 'job/'+target)
                elif kind == 'organization':
                    self.db.execute('UPDATE organizations SET verification=?,version=version+1 WHERE id=?', ('corrections' if decision == 'correction' else 'suspended', target))
                else:
                    self.db.execute('UPDATE conversations SET blocked=1 WHERE id=(SELECT conversation_id FROM messages WHERE id=?)', (target,))
            self.db.execute("UPDATE reports SET state='resolved',assigned=?,decision=? WHERE id=?", (self.user['id'], pack({'action': decision, 'reason': reason}), report['id']))
            self.notify(report['reporter'], 'report:'+report['id'], 'Tu reporte fue revisado', 'notifications')
        self.audit('report_'+decision, kind+':'+target, reason)
        return {'ok': True}
