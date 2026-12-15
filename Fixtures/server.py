#!/usr/bin/env python3
"""Serve the Workflow Browser fixtures on loopback using only the Python standard library."""

import argparse
import functools
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit


FIXTURE_DIRECTORY = Path(__file__).resolve().parent
PUBLIC_PATHS = frozenset(
    {
        "/",
        "/index.html",
        "/fixture.css",
        "/fixture.js",
        "/popup.html",
        "/popup.js",
        "/upload-example.txt",
    }
)
CONTENT_SECURITY_POLICY = (
    "default-src 'self'; script-src 'self'; style-src 'self'; "
    "connect-src 'none'; object-src 'none'; base-uri 'none'; "
    "form-action 'none'; frame-ancestors 'none'"
)


class FixtureHandler(SimpleHTTPRequestHandler):
    """Expose only the named static fixtures; never accept an upload or form body."""

    server_version = "WorkflowsFixture/1.0"
    sys_version = ""

    def _is_public_path(self):
        try:
            return urlsplit(self.path).path in PUBLIC_PATHS
        except ValueError:
            return False

    def do_GET(self):
        if not self._is_public_path():
            self.send_error(404, "Fixture not found")
            return
        super().do_GET()

    def do_HEAD(self):
        if not self._is_public_path():
            self.send_error(404, "Fixture not found")
            return
        super().do_HEAD()

    def do_POST(self):
        self.send_error(405, "This fixture does not accept form submissions or uploads")

    def do_PUT(self):
        self.send_error(405, "Read-only fixture")

    def do_DELETE(self):
        self.send_error(405, "Read-only fixture")

    def list_directory(self, path):
        self.send_error(404, "Directory listings are disabled")
        return None

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Content-Security-Policy", CONTENT_SECURITY_POLICY)
        self.send_header("Permissions-Policy", "camera=(), microphone=(), geolocation=()")
        super().end_headers()

    def log_message(self, format, *args):
        # Do not log request URLs, queries, form values or local file names.
        pass


def parse_port(value):
    try:
        port = int(value)
    except ValueError as error:
        raise argparse.ArgumentTypeError("El puerto debe ser un número entero.") from error
    if not 1 <= port <= 65535:
        raise argparse.ArgumentTypeError("El puerto debe estar entre 1 y 65535.")
    return port


def main():
    parser = argparse.ArgumentParser(description="Fixture local de Workflow Browser; no acepta formularios ni archivos.")
    parser.add_argument("--port", type=parse_port, default=8765, help="puerto local (predeterminado: 8765)")
    args = parser.parse_args()
    handler = functools.partial(FixtureHandler, directory=str(FIXTURE_DIRECTORY))
    try:
        server = ThreadingHTTPServer(("127.0.0.1", args.port), handler)
    except OSError as error:
        parser.exit(1, "No se pudo abrir el servidor local: " + str(error) + "\n")

    print("Fixture disponible en http://127.0.0.1:" + str(args.port) + "/", flush=True)
    print("Usá exactamente este origen en todos los perfiles. Ctrl+C para detener.", flush=True)
    try:
        server.serve_forever(poll_interval=0.5)
    except KeyboardInterrupt:
        print("\nServidor detenido.", flush=True)
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
