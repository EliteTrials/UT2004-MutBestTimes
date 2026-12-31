"""Exercise the bridge client against a temporary local HTTPS server.

Usage: python tests/local_tls_test.py path/to/https_client_tests
Requires openssl on PATH.
"""
import base64
import hashlib
import json
import struct
import http.server
import os
from pathlib import Path
import ssl
import subprocess
import sys
import tempfile
import threading


def fixture():
    # Minimal UT2004 name/import/export tables and one solid-red DXT1 mip.
    def index(n):
        return bytes([n]) if n < 64 else bytes([64 | (n & 63), n >> 6])

    def text(s):
        return index(len(s)+1) + s + b'\0'

    names = [b'None', b'LevelSummary', b'Author', b'Description', b'Texture', b'MapShot01', b'Format']
    table = b''.join(text(s) + bytes(4) for s in names)
    imports = bytes(6) + b'\1' + bytes(6) + b'\4'
    summary = b'\2\x5d\5' + text(b'Ada') + b'\3\x5d\6' + text(b'Test') + b'\0'
    texture = b'\6\1\3\0\1' + bytes(4) + b'\x08' + struct.pack('<HHIII', 0xf800, 0, 0, 4, 4) + b'\2\2'
    start = 64 + len(table) + len(imports)
    exports = b'\x81' + bytes(5) + b'\1' + bytes(4) + index(len(summary)) + index(start)
    exports += b'\x82' + bytes(5) + b'\5' + bytes(4) + index(len(texture)) + index(start+len(summary))
    header = struct.pack('<IHH7I', 0x9e2a83c1, 128, 29, 1, len(names), 64, 2,
                         start + len(summary) + len(texture), 2, 64+len(table))
    return header.ljust(64, b'\0') + table + imports + summary + texture + exports


def main():
    executable = str(Path(sys.argv[1]).resolve())
    with tempfile.TemporaryDirectory() as directory:
        cert = Path(directory) / "cert.pem"
        key = Path(directory) / "key.pem"
        subprocess.run([
            "openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
            "-keyout", str(key), "-out", str(cert), "-days", "1",
            "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost",
        ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        requests = []
        system = Path(directory) / 'System'
        system.mkdir()
        wrong = Path(directory) / 'Wrong'
        wrong.mkdir()
        (wrong / 'STR-Fixture.ut2').write_bytes(fixture() + b'wrong version')
        maps = Path(directory) / 'Custom Maps'
        maps.mkdir()
        (maps / 'STR-Fixture.UT2').write_bytes(fixture())

        class Handler(http.server.BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass

            def do_POST(self):
                body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
                requests.append(self.path)
                if self.headers.get("Authorization") != "Bearer " + "a" * 64:
                    self.send_error(403)
                    return
                operation = self.path.rsplit("/", 1)[-1]
                status, response = {
                    "challenge": (200, b"created|test"),
                    "status": (401, b"error|Unauthorized."),
                    "cancel": (302, b"redirect"),
                    "confirm": (200, b"confirmed"),
                }.get(operation, (404, b"missing"))
                if operation == "challenge" and body != b"guid=abc":
                    status = 400
                if operation == "record" and body.endswith(b"&media=1"):
                    assert b"Custom" not in body and b"Wrong" not in body
                    status, response = 200, b"stored|123"
                if operation == "map-media":
                    data = json.loads(body)
                    assert data["author"] == "Ada" and data["description"] == "Test"
                    assert data["version"] == 123 and data["md5"] == hashlib.md5(fixture()).hexdigest()
                    assert base64.b64decode(data["rgb"]) == b"\xff\0\0" * 16
                    status, response = 200, b'{"stored":123}'
                self.send_response(status)
                if status == 302:
                    self.send_header("Location", "/besttimes/discord/game/status")
                self.send_header("Content-Length", str(len(response) + 2))
                self.end_headers()
                self.wfile.write(response + b"\r\n")

                if operation == "map-media":
                    (system / "received").touch()

        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(cert, key)
        server.socket = context.wrap_socket(server.socket, server_side=True)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            base = f"https://localhost:{server.server_port}/besttimes/discord/game"
            env = os.environ.copy()
            env["BT_HTTPS_CA_BUNDLE"] = str(cert)
            subprocess.run([executable, base, "trusted"], env=env, check=True)
            if len(requests) != 4 or sum(p.endswith("/status") for p in requests) != 1:
                raise RuntimeError("Unexpected requests or followed redirect")
            env["BT_FIXTURE_MD5"] = hashlib.md5(fixture()).hexdigest()
            subprocess.run([executable, base, "media"], env=env, cwd=system, check=True)
            # The certificate has no IP SAN, so hostname verification must fail.
            wrong_host = base.replace("localhost", "127.0.0.1")
            subprocess.run([executable, wrong_host, "untrusted"], env=env, check=True)
            env.pop("BT_HTTPS_CA_BUNDLE", None)
            subprocess.run([executable, base, "untrusted"], env=env, check=True)
            if len(requests) != 6:
                raise RuntimeError("An unverified TLS request reached the server")
        finally:
            server.shutdown()
            server.server_close()
            thread.join()
    print("Local TLS, hostname verification, authentication and redirect checks passed")


if __name__ == "__main__":
    main()
