"""Check fallback discovery and network diagnostics without a physical light."""

from contextlib import redirect_stdout
import http.client
from http.server import BaseHTTPRequestHandler, HTTPServer
import io
import json
from pathlib import Path
import socket
import sys
from tempfile import TemporaryDirectory
from threading import Thread
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts" / "unix"))
import network


class Dashboard(BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(self.server.status)
        self.end_headers()

    def log_message(self, *args):
        pass


class NetworkDiscoveryTest(unittest.TestCase):
    def setUp(self):
        directory = TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.config = Path(directory.name) / "light.config.json"
        self.config.write_text(json.dumps({
            "hostname": "light.local",
            "fallback_ip": "127.0.0.2",
            "dashboard_name": "État",
        }), encoding="utf-8")
        server = HTTPServer(("127.0.0.1", 0), Dashboard)
        server.status = 200
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()

        def stop_server():
            server.shutdown()
            server.server_close()

        self.addCleanup(stop_server)
        create_connection = socket.create_connection
        http_connection = http.client.HTTPConnection
        port = server.server_port

        def connect(address, *args, **kwargs):
            return create_connection((address[0], port), *args, **kwargs)

        def connect_http(host, **kwargs):
            return http_connection(host, port, **kwargs)

        # Both probes hit the local fixture on an unprivileged port.
        for mock in (
            patch.object(network.socket, "create_connection", side_effect=connect),
            patch.object(network.http.client, "HTTPConnection", side_effect=connect_http),
            patch.object(network, "resolve_ipv4", return_value="127.0.0.1"),
        ):
            mock.start()
            self.addCleanup(mock.stop)
        self.server = server

    def run_command(self, operation):
        output = io.StringIO()
        with redirect_stdout(output):
            result = network.main(operation, self.config, "ai-status-light-work")
        return result, output.getvalue()

    def test_stale_fallback_is_reported_then_replaced(self):
        original = self.config.read_bytes()
        result, output = self.run_command("doctor")
        self.assertEqual(result, 0)
        self.assertIn("light.local -> 127.0.0.1", output)
        self.assertIn("TCP port 80 is reachable at 127.0.0.1", output)
        self.assertIn("dashboard responded with HTTP 200", output)
        self.assertIn("TCP port 80 is unreachable at 127.0.0.2", output)
        self.assertIn("ai-status-light-work refresh-ip", output)
        self.assertEqual(self.config.read_bytes(), original)

        result, output = self.run_command("refresh-ip")
        self.assertEqual(result, 0)
        self.assertIn("Saved fallback IP 127.0.0.1", output)
        self.assertEqual(json.loads(self.config.read_text(encoding="utf-8")), {
            "hostname": "light.local",
            "fallback_ip": "127.0.0.1",
            "dashboard_name": "État",
        })

    def test_http_failure_preserves_existing_fallback(self):
        self.server.status = 503
        original = self.config.read_bytes()
        result, output = self.run_command("refresh-ip")
        self.assertEqual(result, 1)
        self.assertIn("TCP port 80 is reachable", output)
        self.assertIn("dashboard returned HTTP 503", output)
        self.assertEqual(self.config.read_bytes(), original)

    def test_doctor_accepts_fallback_when_hostname_cannot_resolve(self):
        network.resolve_ipv4.return_value = None
        self.config.write_text('{"hostname":"light.local","fallback_ip":"127.0.0.1"}')
        result, output = self.run_command("doctor")
        self.assertEqual(result, 0)
        self.assertIn("does not resolve to an IPv4 address", output)
        self.assertIn("Fallback IP dashboard responded with HTTP 200", output)


if __name__ == "__main__":
    unittest.main()
