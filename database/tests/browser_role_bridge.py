"""CI-only local bridge: synthetic identities, real disposable PostgreSQL RPCs.
Never imported by the application; no external database or production credentials.
"""
import base64
import json
import os
from http.server import BaseHTTPRequestHandler, HTTPServer
import psycopg
from psycopg.types.json import Jsonb
from psycopg import sql

if os.environ.get("CI") != "true":
    raise RuntimeError("CI fixture only")
port = int(os.environ["ATLAS_FIXTURE_PG_PORT"])
if not 1 <= port <= 65535:
    raise RuntimeError("Invalid fixture port")
users = ("fixture-admin", "fixture-admin-b", "fixture-member", "fixture-member-b")
def token(user):
    encoded = base64.urlsafe_b64encode(json.dumps({"sub": user}, separators=(",", ":")).encode()).decode().rstrip("=")
    return "e30." + encoded + ".Zml4dHVyZQ"
tokens = {token(user): user for user in users}
functions = {
    "current_member_role": {},
    "my_private_certificate_notes": {},
    "create_private_certificate_note": {"p_request_id":"uuid","p_type":"text","p_name":"text","p_issuer":"text","p_valid_until":"date"},
    "delete_private_certificate_note":{"p_id":"uuid","p_confirm":"boolean"},
    "admin_private_pilot":{"p_kind":"text","p_action":"text","p_id":"uuid","p_request_id":"uuid","p_revision":"integer","p_data":"jsonb"},
    "admin_private_opportunity":{"p_action":"text","p_id":"uuid","p_request_id":"uuid","p_revision":"integer","p_data":"jsonb"},
}
class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass
    def reply(self, status, value):
        raw = json.dumps(value, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type","application/json")
        self.send_header("Content-Length",str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)
    def do_GET(self):
        if self.path == "/health":
            self.reply(200, {"ok":True})
        else:
            self.reply(403,{"message":"Fixture endpoint disabled"})
    def do_POST(self):
        user = tokens.get(self.headers.get("Authorization","").removeprefix("Bearer "))
        name = self.path.removeprefix("/rpc/")
        if not user or self.path != "/rpc/" + name or name not in functions:
            self.reply(403,{"message":"Fixture access denied"})
            return
        try:
            length = int(self.headers.get("Content-Length","0"))
            if not 0 < length <= 100000:
                raise ValueError()
            data = json.loads(self.rfile.read(length))
            spec = functions[name]
            if not isinstance(data,dict) or not set(data) <= set(spec):
                raise ValueError()
            # Function and argument identifiers and casts come only from the fixed allowlist.
            args = [sql.SQL("{} => %s::{}").format(sql.Identifier(key),sql.SQL(spec[key])) for key in data]
            query = sql.SQL("SELECT atlas_app.{}({})").format(sql.Identifier(name),sql.SQL(", ").join(args))
            values = [Jsonb(value) if spec[key]=="jsonb" else value for key,value in data.items()]
            with psycopg.connect(host="127.0.0.1",port=port,user="postgres",password="fixture-only-admin",dbname="atlas_browser_fixture") as conn:
                with conn.cursor() as cur:
                    cur.execute("SET LOCAL ROLE authenticated")
                    cur.execute("SELECT set_config('atlas_test.user_id',%s,true)",(user,))
                    cur.execute(query,values)
                    result = cur.fetchone()[0]
            self.reply(200,result)
        except psycopg.Error as error:
            status = {"42501":403,"22023":400,"40001":409,"55000":409}.get(error.sqlstate,500)
            self.reply(status,{"message":"Fixture RPC rejected","code":error.sqlstate})
        except (ValueError,TypeError):
            self.reply(400,{"message":"Invalid fixture request"})
HTTPServer(("127.0.0.1",8769),Handler).serve_forever()
