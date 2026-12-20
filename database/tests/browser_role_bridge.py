"""CI-only local bridge: synthetic identities, real disposable PostgreSQL RPCs.
Never imported by the application; no external database or production credentials.
"""
import base64
import json
import os
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import urlsplit, parse_qs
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
    "return_incomplete_verification":{"p_id":"uuid","p_company_id":"uuid","p_confirm":"boolean"},
    "my_company_verification_status":{"p_company_id":"uuid"},
    "admin_company_verification_queue":{"p_limit":"integer"},
    "admin_company_document_quarantine":{"p_limit":"integer"},
    "my_company_document_quarantine":{"p_company_id":"uuid"},
    "quarantine_company_document":{"p_company_id":"uuid","p_document_type":"text","p_content_base64":"text"},
    "withdraw_company_document_quarantine":{"p_company_id":"uuid","p_upload_id":"uuid"},
    "admin_tender_publication_list": {},
    "admin_set_tender_publication": {
        "p_id":"uuid","p_expected_updated_at":"timestamptz","p_action":"text",
        "p_patch":"jsonb","p_confirm":"boolean",
    },
    "admin_set_legal_review_stage":{"p_id":"uuid","p_expected_updated_at":"timestamptz","p_stage":"text","p_confirm":"boolean"},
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
            return
        user = tokens.get(self.headers.get("Authorization","").removeprefix("Bearer "))
        parsed = urlsplit(self.path)
        if not user or parsed.path != "/entity_records":
            self.reply(403,{"message":"Fixture endpoint disabled"})
            return
        try:
            q = parse_qs(parsed.query,strict_parsing=True)
            fixed = {"select":["id,payload,updated_at,owner_auth_user_id,is_demo,legacy_source_id"],
                     "entity_type":["eq.LaunchComplianceTask"],"owner_auth_user_id":["eq."+user],
                     "is_demo":["eq.false"],"legacy_source_id":["is.null"],"order":["id.asc"],"limit":["100"]}
            company = q.get("entity_type")==["eq.Company"]
            if company:
                fixed = {"select":["id,payload,created_at,updated_at,owner_auth_user_id"],
                         "entity_type":["eq.Company"],"order":["created_at.desc"],"limit":["100"]}
            if set(q) != set(fixed)|{"offset"} or any(q[k]!=v for k,v in fixed.items()) or len(q["offset"])!=1:
                self.reply(403,{"message":"Fixture read outside allowed scope"})
                return
            offset = int(q["offset"][0])
            if offset<0 or offset>=2000 or offset%100:
                raise ValueError()
            with psycopg.connect(host="127.0.0.1",port=port,user="postgres",password="fixture-only-admin",dbname="atlas_browser_fixture") as conn:
                with conn.cursor() as cur:
                    cur.execute("SET LOCAL ROLE authenticated")
                    cur.execute("SELECT set_config('atlas_test.user_id',%s,true)",(user,))
                    # Use actual PostgreSQL RLS and the same JSON timestamp serialization as the RPC.
                    if company:
                        cur.execute("""SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC),'[]'::jsonb)
                            FROM (SELECT id,payload,created_at,updated_at,owner_auth_user_id
                            FROM atlas_app.entity_records WHERE entity_type='Company'
                            ORDER BY created_at DESC LIMIT 100 OFFSET %s) q""",(offset,))
                    else:
                        cur.execute("""SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb)
                        FROM (SELECT id,payload,updated_at,owner_auth_user_id,is_demo,legacy_source_id
                        FROM atlas_app.entity_records WHERE entity_type='LaunchComplianceTask'
                        AND owner_auth_user_id=%s AND is_demo IS FALSE AND legacy_source_id IS NULL
                        ORDER BY id LIMIT 100 OFFSET %s) q""",(user,offset))
                    result=cur.fetchone()[0]
            self.reply(200,result)
        except (ValueError,TypeError):
            self.reply(400,{"message":"Invalid fixture read"})
        except psycopg.Error as error:
            self.reply(500,{"message":"Fixture read failed","code":error.sqlstate})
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
