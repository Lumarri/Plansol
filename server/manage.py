"""Read a development mailbox code locally; no email service is configured."""
import argparse
import json
from pathlib import Path
from domain import Platform

parser = argparse.ArgumentParser()
parser.add_argument('command', choices=['code'])
parser.add_argument('--email', required=True)
parser.add_argument('--purpose', choices=['verify', 'reset'], default='verify')
parser.add_argument('--db', default=str(Path(__file__).parent / 'data' / 'plansol.sqlite3'))
args = parser.parse_args()
platform = Platform(args.db)
with platform.connect() as db:
    user = db.execute('SELECT id FROM users WHERE email=? AND active=1', (args.email.strip().lower(),)).fetchone()
if not user:
    raise SystemExit('No se encontró esa cuenta de desarrollo.')
mail = Path(args.db).parent / 'mailbox' / f'{user[0]}-{args.purpose}.json'
if not mail.exists():
    raise SystemExit('Solicita primero un código desde la app.')
print(json.loads(mail.read_text(encoding='utf-8'))['code'])
