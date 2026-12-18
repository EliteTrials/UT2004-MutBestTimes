"""Exercise the bridge client against a temporary local HTTPS server.

Usage: python tests/local_tls_test.py path/to/https_client_tests
Requires openssl on PATH.
"""
import http.server
import os
from pathlib import Path
import ssl
import subprocess
import sys
import tempfile
import threading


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
                self.send_response(status)
                if status == 302:
                    self.send_header("Location", "/trials/discord/game/status")
                self.send_header("Content-Length", str(len(response) + 2))
                self.end_headers()
                self.wfile.write(response + b"\r\n")

        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(cert, key)
        server.socket = context.wrap_socket(server.socket, server_side=True)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            base = f"https://localhost:{server.server_port}/trials/discord/game"
            env = os.environ.copy()
            env["BT_HTTPS_CA_BUNDLE"] = str(cert)
            subprocess.run([executable, base, "trusted"], env=env, check=True)
            if len(requests) != 4 or sum(p.endswith("/status") for p in requests) != 1:
                raise RuntimeError("Unexpected requests or followed redirect")
            # The certificate has no IP SAN, so hostname verification must fail.
            wrong_host = base.replace("localhost", "127.0.0.1")
            subprocess.run([executable, wrong_host, "untrusted"], env=env, check=True)
            env.pop("BT_HTTPS_CA_BUNDLE", None)
            subprocess.run([executable, base, "untrusted"], env=env, check=True)
            if len(requests) != 4:
                raise RuntimeError("An unverified TLS request reached the server")
        finally:
            server.shutdown()
            server.server_close()
            thread.join()
    print("Local TLS, hostname verification, authentication and redirect checks passed")


if __name__ == "__main__":
    main()
