"""Run: python server/app.py --seed. Development server bound to loopback only."""
import argparse
import json
import sqlite3
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit
from domain import Platform, Fault


def make_server(platform, port=8765):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass  # No contact, CV, credentials, request bodies or tokens in access logs.

        def do_GET(self):
            self.handle_api()

        def do_POST(self):
            self.handle_api()

        def do_PUT(self):
            self.handle_api()

        def do_DELETE(self):
            self.handle_api()

        def do_OPTIONS(self):
            self.respond(204, {})

        def respond(self, status, data):
            body = json.dumps(data, ensure_ascii=False, allow_nan=False).encode('utf-8')
            self.send_response(status)
            self.send_header('Content-Type', 'application/json; charset=utf-8')
            self.send_header('Content-Length', str(len(body)))
            self.send_header('Cache-Control', 'no-store')
            self.send_header('X-Content-Type-Options', 'nosniff')
            origin = self.headers.get('Origin', '')
            if urlsplit(origin).hostname in {'localhost', '127.0.0.1'}:
                self.send_header('Access-Control-Allow-Origin', origin)
                self.send_header('Vary', 'Origin')
                self.send_header('Access-Control-Allow-Headers', 'Content-Type,Authorization')
                self.send_header('Access-Control-Allow-Methods', 'GET,POST,PUT,DELETE,OPTIONS')
            self.end_headers()
            self.wfile.write(body)

        def handle_api(self):
            status = 200
            try:
                route = urlsplit(self.path)
                if not route.path.startswith('/api/'):
                    raise Fault('not_found', 'Recurso no disponible.', 404)
                length = int(self.headers.get('Content-Length', '0'))
                if length < 0 or length > 4_300_000:
                    raise Fault('too_large', 'El archivo es demasiado grande.', 413)
                data = json.loads(self.rfile.read(length), parse_constant=lambda _: (_ for _ in ()).throw(ValueError())) if length else {}
                if not isinstance(data, dict):
                    raise Fault('validation', 'El cuerpo debe ser un objeto JSON.')
                auth = self.headers.get('Authorization', '')
                token = auth.removeprefix('Bearer ') if auth.startswith('Bearer ') else ''
                query = {k: v[-1] for k, v in parse_qs(route.query).items()}
                result = platform.call(self.command, route.path.removeprefix('/api/'), data, token, query, self.client_address[0])
            except Fault as error:
                status, result = error.status, {'error': error.code, 'message': error.message, 'fields': error.fields}
            except (ValueError, TypeError, KeyError, OverflowError):
                status, result = 400, {'error': 'validation', 'message': 'No pudimos interpretar los datos. Revisa el formulario.'}
            except sqlite3.IntegrityError:
                status, result = 409, {'error': 'conflict', 'message': 'El registro cambió o ya existe. Actualiza para continuar.'}
            except sqlite3.OperationalError:
                status, result = 503, {'error': 'temporary', 'message': 'No pudimos guardar ahora. Conserva lo escrito y vuelve a intentar.'}
            except Exception:
                status, result = 500, {'error': 'temporary', 'message': 'No pudimos completar la acción. Inténtalo de nuevo.'}
            self.respond(status, result)

    return ThreadingHTTPServer(('127.0.0.1', port), Handler)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--db', default=str(Path(__file__).parent / 'data' / 'plansol.sqlite3'))
    parser.add_argument('--port', type=int, default=8765)
    parser.add_argument('--seed', action='store_true')
    parser.add_argument('--run-alerts', action='store_true')
    args = parser.parse_args()
    platform = Platform(args.db)
    if args.seed:
        from seed import seed
        seed(platform)
    if args.run_alerts:
        from domain import Request
        with platform.connect() as db:
            db.execute('BEGIN IMMEDIATE')
            print('Entregas nuevas:', Request(db, platform, '', 'worker').run_alerts())
    else:
        server = make_server(platform, args.port)
        stopping = threading.Event()
        def deliver_alerts():
            from domain import Request
            while not stopping.wait(60):
                try:
                    with platform.connect() as db:
                        db.execute('BEGIN IMMEDIATE')
                        Request(db, platform, '', 'worker').run_alerts()
                except sqlite3.Error:
                    # Deliveries and notifications are transactional and retried next minute.
                    continue
        worker = threading.Thread(target=deliver_alerts, daemon=True)
        worker.start()
        print(f'Plansol desarrollo: http://127.0.0.1:{args.port}/api/health', flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            stopping.set()
            server.shutdown()
