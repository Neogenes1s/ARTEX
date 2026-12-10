"""Probe für lab/llm-filter.py gegen ein Schein-LM-Studio (nur Standardbibliothek).

Aufruf: python -I lab/proben/test_llm_filter.py
Mit ARTEXLAB_FILTER_ZIEL=host:port laufen die Sperr-Prüfungen gegen einen laufenden Endpunkt (z. B. 10.66.0.1:1234).
"""
import base64
import http.client
import http.server
import importlib.util
import json
import os
import socket
import threading
import time
import unittest
from pathlib import Path

LAB = Path(__file__).resolve().parent.parent
EXTERN = os.environ.get("ARTEXLAB_FILTER_ZIEL")
ERLAUBT = "qwen/qwen3.8-27b"


def freier_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class ScheinLmStudio(http.server.BaseHTTPRequestHandler):
    """Antwortet auf alles mit 200 und merkt sich jede Anfrage: jede Ablehnung muss vom Filter stammen."""
    protocol_version = "HTTP/1.1"
    eingang: list = []

    def _ok(self) -> None:
        n = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(n) if n else b""
        type(self).eingang.append((self.command, self.path, dict(self.headers), body))
        if self.path == "/v1/chat/completions":
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("Connection", "close")
            self.end_headers()
            for i in range(3):
                self.wfile.write(f"data: {{\"teil\": {i}}}\n\n".encode())
                self.wfile.flush()
                time.sleep(0.3)
            self.wfile.write(b"data: [DONE]\n\n")
            self.close_connection = True
            return
        antwort = b'{"data": [{"id": "qwen/qwen3.8-27b"}]}'
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(antwort)))
        self.end_headers()
        self.wfile.write(antwort)

    do_GET = do_POST = do_PUT = do_DELETE = _ok

    def log_message(self, *a: object) -> None:
        pass


def chat(**extra: object) -> dict:
    return {"model": ERLAUBT, "messages": [{"role": "user", "content": "hallo"}], **extra}


class Basis(unittest.TestCase):
    ziel: tuple[str, int]
    extern = False

    @classmethod
    def setUpClass(cls) -> None:
        if EXTERN:
            host, port = EXTERN.rsplit(":", 1)
            cls.ziel, cls.extern = (host, int(port)), True
            return
        cls.up_port, f_port = freier_port(), freier_port()
        cls.up = http.server.ThreadingHTTPServer(("127.0.0.1", cls.up_port), ScheinLmStudio)
        threading.Thread(target=cls.up.serve_forever, daemon=True).start()
        alt = {k: os.environ.get(k) for k in ("ARTEXLAB_FILTER_PORT", "ARTEXLAB_LMSTUDIO_PORT", "ARTEXLAB_MODELLE")}
        os.environ.update(ARTEXLAB_FILTER_PORT=str(f_port), ARTEXLAB_LMSTUDIO_PORT=str(cls.up_port), ARTEXLAB_MODELLE=ERLAUBT)
        spec = importlib.util.spec_from_file_location("llm_filter", LAB / "llm-filter.py")
        cls.mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.mod)
        for k, v in alt.items():
            os.environ.pop(k) if v is None else os.environ.__setitem__(k, v)
        cls.mod.log = lambda m: None
        cls.mod.LESEFRIST_S = 2
        cls.mod.Filter.timeout = 2
        cls.f = cls.mod.Server(cls.mod.LISTEN, cls.mod.Filter)
        threading.Thread(target=cls.f.serve_forever, daemon=True).start()
        cls.ziel = ("127.0.0.1", f_port)

    @classmethod
    def tearDownClass(cls) -> None:
        if not cls.extern:
            for s in (cls.f, cls.up):
                s.shutdown()
                s.server_close()

    def setUp(self) -> None:
        ScheinLmStudio.eingang.clear()

    def anfrage(self, methode: str, pfad: str, body: object = None, kopf: dict | None = None) -> tuple[int, bytes]:
        c = http.client.HTTPConnection(*self.ziel, timeout=10)
        daten = body if isinstance(body, bytes) else (json.dumps(body).encode() if body is not None else None)
        c.request(methode, pfad, body=daten, headers={"Content-Type": "application/json", **(kopf or {})})
        r = c.getresponse()
        inhalt = r.read()
        c.close()
        return r.status, inhalt

    def roh(self, daten: bytes) -> bytes:
        with socket.create_connection(self.ziel, timeout=10) as s:
            s.sendall(daten)
            teile = []
            while chunk := s.recv(65536):
                teile.append(chunk)
        return b"".join(teile)

    def gesperrt(self, code: int, *args: object, **kw: object) -> None:
        self.assertEqual(self.anfrage(*args, **kw)[0], code)
        if not self.extern:
            self.assertEqual(ScheinLmStudio.eingang, [], "Abgelehnte Anfrage hat LM Studio erreicht")


class Sperren(Basis):
    """Läuft auch gegen den echten Endpunkt (ARTEXLAB_FILTER_ZIEL)."""

    def test_modelle_lesen_erlaubt(self) -> None:
        self.assertEqual(self.anfrage("GET", "/v1/models")[0], 200)

    def test_native_api_gesperrt(self) -> None:
        for pfad in ("/api/v1/models", "/api/v0/models", "/lmstudio-greeting", "/", "/v1/embeddings",
                     "/v1/models/", "//v1/models/../../api/v1/models", "/v1/%6dodels", "/v1/models#x",
                     "http://127.0.0.1:1234/v1/models"):
            with self.subTest(pfad=pfad):
                self.gesperrt(403, "GET", pfad)

    def test_websocket_kanaele_gesperrt(self) -> None:
        ws = {"Connection": "Upgrade", "Upgrade": "websocket", "Sec-WebSocket-Version": "13",
              "Sec-WebSocket-Key": base64.b64encode(b"the sample nonce").decode()}   # Beispielwert aus RFC 6455
        for pfad in ("/system", "/repository", "/plugins", "/files", "/runtime", "/llm", "/v1/models"):
            with self.subTest(pfad=pfad):
                self.gesperrt(403, "GET", pfad, kopf=ws)
                self.gesperrt(403, "GET", pfad) if pfad != "/v1/models" else None

    def test_abfrageparameter_und_andere_methoden_gesperrt(self) -> None:
        self.gesperrt(403, "GET", "/v1/models?x=1")
        self.gesperrt(405, "PUT", "/v1/models")
        self.gesperrt(405, "DELETE", "/v1/models")

    def test_falsches_modell_gesperrt(self) -> None:
        self.gesperrt(403, "POST", "/v1/chat/completions", {**chat(), "model": "qwen3.5-9b"})


@unittest.skipIf(EXTERN, "nur gegen Schein-LM-Studio")
class Inhalt(Basis):
    def test_chat_streamt_ohne_puffer(self) -> None:
        c = http.client.HTTPConnection(*self.ziel, timeout=10)
        start = time.monotonic()
        c.request("POST", "/v1/chat/completions", body=json.dumps(chat(stream=True)), headers={"Content-Type": "application/json"})
        r = c.getresponse()
        self.assertEqual(r.status, 200)
        erstes = r.read1(100)
        self.assertIn(b"data:", erstes)
        self.assertLess(time.monotonic() - start, 0.25, "erstes Stück wurde gepuffert")
        rest = r.read()
        c.close()
        self.assertEqual((erstes + rest).count(b"data:"), 4)

    def test_inhalt_wird_neu_geschrieben_und_kopf_gefiltert(self) -> None:
        roh = b'{"model": "qwen/qwen3.8-27b",   "messages": [], "max_tokens": 999999}'
        self.anfrage("POST", "/v1/chat/completions", roh, kopf={"X-Forwarded-For": "1.2.3.4", "Authorization": "Bearer x",
                                                               "Accept": "text/event-stream"})
        (_, _, kopf, body), = ScheinLmStudio.eingang
        self.assertEqual(json.loads(body)["max_tokens"], 32768)
        self.assertNotEqual(body, roh)
        namen = {k.lower() for k in kopf}
        self.assertNotIn("x-forwarded-for", namen)
        self.assertNotIn("authorization", namen)
        self.assertEqual(kopf.get("Accept"), "text/event-stream")

    def test_json_tricks_gesperrt(self) -> None:
        faelle = {
            "doppeltes model": b'{"model": "qwen3.5-9b", "model": "qwen/qwen3.8-27b", "messages": []}',
            "model als Liste": json.dumps({"model": [ERLAUBT], "messages": []}).encode(),
            "model fehlt": b'{"messages": []}',
            "fremdes Feld": json.dumps({**chat(), "draft_model": "qwen3.5-9b"}).encode(),
            "ttl": json.dumps({**chat(), "ttl": 1}).encode(),
            "BOM": b"\xef\xbb\xbf" + json.dumps(chat()).encode(),
            "UTF-16": json.dumps(chat()).encode("utf-16"),
            "NaN": b'{"model": "qwen/qwen3.8-27b", "messages": [], "temperature": NaN}',
            "Array": b"[]",
            "kein JSON": b"hallo",
            "tief verschachtelt": b'{"model": "qwen/qwen3.8-27b", "messages": ' + b"[" * 100000 + b"]" * 100000 + b"}",
            "Bild-URL": json.dumps(chat(messages=[{"role": "user", "content": [
                {"type": "image_url", "image_url": {"url": "http://10.0.0.1/x.png"}}]}])).encode(),
        }
        for name, body in faelle.items():
            with self.subTest(fall=name):
                code = self.anfrage("POST", "/v1/chat/completions", body)[0]
                self.assertIn(code, (400, 403))
                self.assertEqual(ScheinLmStudio.eingang, [])

    def test_smuggling_und_pipelining(self) -> None:
        b = json.dumps(chat()).encode()
        zweite = b"GET /api/v1/models HTTP/1.1\r\nHost: x\r\n\r\n"
        faelle = {
            "CL+TE": b"POST /v1/chat/completions HTTP/1.1\r\nHost: x\r\nContent-Length: %d\r\nTransfer-Encoding: chunked\r\n\r\n" % len(b) + b,
            "doppelte CL": b"POST /v1/chat/completions HTTP/1.1\r\nHost: x\r\nContent-Length: %d\r\nContent-Length: 5\r\n\r\n" % len(b) + b,
            "CL ungültig": b"POST /v1/chat/completions HTTP/1.1\r\nHost: x\r\nContent-Length: 1_0\r\n\r\n" + b,
            "zu gross": b"POST /v1/chat/completions HTTP/1.1\r\nHost: x\r\nContent-Length: 99999999\r\n\r\n",
            "GET mit Inhalt": b"GET /v1/models HTTP/1.1\r\nHost: x\r\nContent-Length: 2\r\n\r\n{}",
        }
        for name, daten in faelle.items():
            with self.subTest(fall=name):
                antwort = self.roh(daten)
                self.assertRegex(antwort[:12], rb"HTTP/1\.[01] 4\d\d")
                self.assertEqual(ScheinLmStudio.eingang, [])
        # Pipelining: erlaubte Anfrage, dahinter eine verbotene im selben Paket -> nur die erste kommt an
        self.roh(b"GET /v1/models HTTP/1.1\r\nHost: x\r\n\r\n" + zweite)
        self.assertEqual([(m, p) for m, p, _, _ in ScheinLmStudio.eingang], [("GET", "/v1/models")])

    def test_langsamer_client_wird_getrennt(self) -> None:
        with socket.create_connection(self.ziel, timeout=10) as s:
            s.sendall(b"POST /v1/chat/completions HTTP/1.1\r\nHost: x\r\nContent-Length: 1000\r\n\r\n{")
            start = time.monotonic()
            antwort = s.recv(4096)
            self.assertLess(time.monotonic() - start, 5)
        self.assertTrue(antwort == b"" or antwort.startswith(b"HTTP/1.1 4"))
        self.assertEqual(ScheinLmStudio.eingang, [])

    def test_zu_viele_verbindungen_ergeben_503(self) -> None:
        offen = [socket.create_connection(self.ziel, timeout=10) for _ in range(4)]
        try:
            time.sleep(0.2)
            with socket.create_connection(self.ziel, timeout=10) as s:   # Filter antwortet sofort beim Annehmen
                self.assertTrue(s.recv(100).startswith(b"HTTP/1.1 503"))
        finally:
            for s in offen:
                s.close()

    def test_lm_studio_aus_ergibt_502(self) -> None:
        alt = self.mod.UPSTREAM
        self.mod.UPSTREAM = ("127.0.0.1", freier_port())
        try:
            self.assertEqual(self.anfrage("GET", "/v1/models")[0], 502)
        finally:
            self.mod.UPSTREAM = alt


if __name__ == "__main__":
    unittest.main(verbosity=2)
