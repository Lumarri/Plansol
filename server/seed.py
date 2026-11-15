"""Idempotent fictitious development accounts. Never points to production."""
from domain import Request, now, pack, password_hash, future

PASSWORD = 'LimaDemo2026!'


def seed(platform):
    with platform.connect() as db:
        db.execute('BEGIN IMMEDIATE')
        request = Request(db, platform, '', 'seed')
        accounts = [('candidate', 'estudiante@plansol.test', 'Valeria Torres', 'candidate'),
                    ('worker', 'trabajador@plansol.test', 'Diego Flores', 'candidate'),
                    ('employer', 'empleador@plansol.test', 'Camila Rojas', 'candidate'),
                    ('recruiter', 'reclutador@plansol.test', 'Luis Ramos', 'candidate'),
                    ('other', 'otro.empleador@plansol.test', 'Marina Díaz', 'candidate'),
                    ('moderator', 'moderador@plansol.test', 'Moderación de desarrollo', 'moderator')]
        for user_id, email, name, role in accounts:
            if not request.one('SELECT 1 FROM users WHERE id=?', (user_id,)):
                profile = {'headline': 'Estudiante con disponibilidad por las tardes' if user_id == 'candidate' else '', 'district': 'Los Olivos', 'skills': 'Atención al cliente, organización', 'phone': '', 'email': '', 'education': 'Estudios en curso' if user_id == 'candidate' else '', 'discoverable': False}
                request.insert('users', id=user_id, email=email, password=password_hash(PASSWORD), name=name, verified=1, role=role, profile=pack(profile), created=now())
        for org_id, creator, name, district in [('cafe-lima', 'employer', 'Café de Barrio · ejemplo', 'Miraflores'), ('taller-lima', 'other', 'Taller Vecinal · ejemplo', 'Los Olivos')]:
            if not request.one('SELECT 1 FROM organizations WHERE id=?', (org_id,)):
                request.insert('organizations', id=org_id, creator=creator, request_key='seed:'+org_id, name=name, district=district, verification='approved', data=pack({'industry': 'Servicios', 'description': 'Empleador ficticio para probar Plansol en Lima.', 'website': ''}))
                request.insert('memberships', org_id=org_id, user_id=creator, role='owner')
                request.user = request.one("SELECT * FROM users WHERE id='moderator'")
                request.audit('verification_approved', org_id, 'Datos ficticios de desarrollo: perfil de ejemplo habilitado para probar la publicación directa.')
        db.execute("INSERT OR IGNORE INTO memberships VALUES ('cafe-lima','recruiter','recruiter',1)")
        jobs = [('barista-tarde', 'Atención en cafetería · turno tarde', 'part_time', 'none', 'Miraflores', 'onsite', 700, 900, 'month', 'cafe-lima'),
                ('practicas-admin', 'Prácticas de administración', 'internship', 'none', 'San Isidro', 'hybrid', 1100, 1300, 'month', 'cafe-lima'),
                ('soporte-remoto', 'Soporte por chat desde Lima', 'full_time', 'junior', 'Los Olivos', 'remote', 1500, 1800, 'month', 'taller-lima'),
                ('evento-fin', 'Apoyo en evento este fin de semana', 'temporary', 'none', 'Cercado de Lima', 'onsite', 100, 140, 'day', 'cafe-lima'),
                ('repisas-barranco', 'Instalar tres repisas en una sala', 'gig', 'experienced', 'Barranco', 'onsite', 120, 180, 'job', 'taller-lima'),
                ('almacen', 'Auxiliar de almacén sin experiencia', 'full_time', 'none', 'Ate', 'onsite', None, None, 'month', 'taller-lima')]
        for job_id, title, kind, level, district, mode, minimum, maximum, period, org_id in jobs:
            if request.one('SELECT 1 FROM jobs WHERE id=?', (job_id,)):
                continue
            creator = 'employer' if org_id == 'cafe-lima' else 'other'
            request.user = request.one('SELECT * FROM users WHERE id=?', (creator,))
            payload = request.validate_job({'title': title, 'type': kind, 'level': level, 'district': district, 'mode': mode, 'salary_min': minimum, 'salary_max': maximum, 'period': period, 'description': 'Buscamos una persona responsable para apoyar al equipo. Coordinaremos las tareas y el horario antes de empezar.', 'requirements': 'Puntualidad, buena comunicación y disponibilidad en el horario publicado.', 'desirable': 'Se valoran las ganas de aprender.', 'benefits': 'Inducción y coordinación directa con el equipo.', 'skills': 'Atención al cliente, organización', 'schedule': 'Lunes a viernes, 4 p. m. a 8 p. m.' if kind == 'part_time' else 'Horario a coordinar', 'address': 'Dirección de demostración 123' if mode != 'remote' else '', 'deadline': future(days=45), 'requires_cv': False})
            from domain import normalize
            stamp = now()
            request.insert('jobs', id=job_id, org_id=org_id, author=creator, state='published', data=pack(payload), search=normalize(' '.join(str(v) for v in payload.values())), created=stamp, updated=stamp)
            request.insert('revisions', job_id=job_id, revision=1, data=pack(payload), created=stamp)
            request.insert('assignments', job_id=job_id, user_id=creator)
            if org_id == 'cafe-lima':
                request.insert('assignments', job_id=job_id, user_id='recruiter')
