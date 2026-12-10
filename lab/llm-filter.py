"""ArtexLab LLM-Filter: einziger Weg aus der VM zu LM Studio.

Lauscht auf 127.0.0.1:1236 (die Windows-Weiterleitung 10.66.0.1:1234 zeigt hierher) und reicht nur
GET /v1/models und POST /v1/chat/completions an LM Studio (127.0.0.1:1234) weiter, nur für erlaubte
Modelle. Alles andere (WebSocket-Kanäle /system, /repository, /plugins, native /api-Pfade) wird abgelehnt.
Der Anfrageinhalt wird geprüft und neu geschrieben (Feld-Freigabeliste), nie roh weitergereicht.
Nur Standardbibliothek. Start: python -I llm-filter.py [--log DATEI]
"""
import http.client
import http.server
import json
import os
import sys
import threading
import time
from datetime import datetime

def _arg(name: str, standard: str) -> str:
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv[:-1] else standard


LISTEN = ("127.0.0.1", int(_arg("--port", os.environ.get("ARTEXLAB_FILTER_PORT", "1236"))))
UPSTREAM = ("127.0.0.1", int(_arg("--lmstudio-port", os.environ.get("ARTEXLAB_LMSTUDIO_PORT", "1234"))))
MODELLE = {m.strip() for m in os.environ.get("ARTEXLAB_MODELLE", "qwen/qwen3.8-27b").split(",") if m.strip()}
MAX_BODY = 8 * 1024 * 1024
MAX_TOKENS = 32768
LESEFRIST_S = 60          # ganze Anfrage muss in dieser Zeit ankommen (nicht die Generierung)
SOCKET_TIMEOUT_S = 30     # je Lese-/Schreibvorgang zum Client
GLEICHZEITIG = 4
LOG_MAX = 10 * 1024 * 1024
DURCH = {("GET", "/v1/models"), ("POST", "/v1/chat/completions")}
FELDER = {
    "model", "messages", "stream", "stream_options", "temperature", "top_p", "top_k", "min_p", "max_tokens",
    "max_completion_tokens", "stop", "seed", "presence_penalty", "frequency_penalty", "repeat_penalty", "tools",
    "tool_choice", "parallel_tool_calls", "response_format", "reasoning_effort", "logprobs", "top_logprobs", "n", "user",
    "prompt_cache_key",   # ARTEX setzt ihn je nach LLM-Profil (agent/session_affinity.go)
}
KOPF_DURCH = {"accept"}   # Freigabeliste; Content-Type setzt der Filter selbst

LOGDATEI = _arg("--log", os.environ.get("ARTEXLAB_FILTER_LOG", "")) or None
_log_sperre = threading.Lock()
_plaetze = threading.BoundedSemaphore(GLEICHZEITIG)


class Abgelehnt(Exception):
    def __init__(self, code: int, grund: str) -> None:
        super().__init__(grund)
        self.code, self.grund = code, grund


def log(msg: str) -> None:
    zeile = f"{datetime.now().isoformat(timespec='seconds')} {msg}"
    try:
        if LOGDATEI:
            with _log_sperre:
                if os.path.exists(LOGDATEI) and os.path.getsize(LOGDATEI) > LOG_MAX:
                    os.replace(LOGDATEI, LOGDATEI + ".1")
                with open(LOGDATEI, "a", encoding="utf-8") as f:
                    f.write(zeile + "\n")
        elif sys.stdout:
            print(zeile, flush=True)
    except OSError:
        pass   # ein volles Protokoll darf keine Ablehnung verhindern


def _keine_doppelten(paare: list) -> dict:
    d = {}
    for k, v in paare:
        if k in d:
            raise Abgelehnt(400, f"doppelter Schlüssel {k!r}")
        d[k] = v
    return d


def _keine_konstante(name: str) -> None:
    raise Abgelehnt(400, f"unzulässige Zahl {name}")


def pruefe_chat(body: bytes) -> bytes:
    """Prüft eine Chat-Anfrage und gibt den neu geschriebenen Inhalt zurück (wirft Abgelehnt)."""
    if body.startswith(b"\xef\xbb\xbf"):
        raise Abgelehnt(400, "BOM nicht erlaubt")
    try:
        text = body.decode("utf-8", errors="strict")
        obj = json.loads(text, object_pairs_hook=_keine_doppelten, parse_constant=_keine_konstante)
    except (UnicodeDecodeError, ValueError, RecursionError):
        raise Abgelehnt(400, "kein gültiges UTF-8-JSON") from None
    if not isinstance(obj, dict):
        raise Abgelehnt(400, "kein JSON-Objekt")
    fremd = sorted(set(obj) - FELDER)
    if fremd:
        raise Abgelehnt(400, f"Feld nicht erlaubt: {fremd[:5]}")
    modell = obj.get("model")
    if type(modell) is not str or modell not in MODELLE:
        raise Abgelehnt(403, f"Modell nicht erlaubt: {str(modell)[:80]!r}")
    if not isinstance(obj.get("messages"), list):
        raise Abgelehnt(400, "messages fehlt")
    for msg in obj["messages"]:
        inhalt = msg.get("content") if isinstance(msg, dict) else None
        if isinstance(inhalt, list):
            for teil in inhalt:
                if isinstance(teil, dict) and teil.get("type") == "image_url":
                    url = (teil.get("image_url") or {}).get("url") if isinstance(teil.get("image_url"), dict) else None
                    if not (isinstance(url, str) and url.startswith("data:")):
                        raise Abgelehnt(400, "image_url nur als data:-URL")
    for feld in ("max_tokens", "max_completion_tokens"):
        if feld in obj:
            if type(obj[feld]) is not int or obj[feld] < 1:
                raise Abgelehnt(400, f"{feld} ungültig")
            obj[feld] = min(obj[feld], MAX_TOKENS)
    return json.dumps(obj, ensure_ascii=True).encode("ascii")


class Filter(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "artexlab-llm-filter"
    sys_version = ""
    timeout = SOCKET_TIMEOUT_S
    disable_nagle_algorithm = True

    def handle(self) -> None:
        if not _plaetze.acquire(blocking=False):
            try:
                self.connection.sendall(b"HTTP/1.1 503 Service Unavailable\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
            except OSError:
                pass
            return
        try:
            super().handle()
        finally:
            _plaetze.release()

    def _antworten(self, code: int, grund: str) -> None:
        log(f"ABGELEHNT {self.command} {self.path[:200]!r} -> {code} ({grund})")
        body = json.dumps({"error": grund}).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(body)
        self.close_connection = True

    def _lesen(self) -> bytes:
        roh = self.headers.get_all("Content-Length") or []
        if len(roh) > 1:
            raise Abgelehnt(400, "mehrfache Content-Length")
        try:
            laenge = int(roh[0]) if roh else 0
        except ValueError:
            raise Abgelehnt(400, "Content-Length ungültig") from None
        if laenge < 0 or laenge > MAX_BODY:
            raise Abgelehnt(413, "Anfrage zu gross")
        frist = time.monotonic() + LESEFRIST_S
        teile, rest = [], laenge
        while rest:
            if time.monotonic() > frist:
                raise Abgelehnt(408, "Anfrage kam zu langsam")
            stueck = self.rfile.read1(min(rest, 65536))
            if not stueck:
                raise Abgelehnt(400, "Anfrage unvollständig")
            teile.append(stueck)
            rest -= len(stueck)
        return b"".join(teile)

    def _bearbeiten(self) -> None:
        try:
            if (self.command, self.path) not in DURCH:
                raise Abgelehnt(403, "Pfad nicht erlaubt")
            if self.headers.get("Upgrade") or "upgrade" in self.headers.get("Connection", "").lower():
                raise Abgelehnt(403, "Upgrade nicht erlaubt")
            if self.headers.get("Transfer-Encoding"):
                raise Abgelehnt(411, "nur Content-Length")
            body = self._lesen()
            if self.command == "POST":
                body = pruefe_chat(body)
            elif body:
                raise Abgelehnt(400, "GET ohne Inhalt")
        except Abgelehnt as a:
            return self._antworten(a.code, a.grund)

        kopf = {k: v for k, v in self.headers.items() if k.lower() in KOPF_DURCH and v.isprintable()}
        if body:
            kopf["Content-Type"] = "application/json"
        up = http.client.HTTPConnection(*UPSTREAM, timeout=900)
        try:
            try:
                up.request(self.command, self.path, body=body or None, headers=kopf)
                antw = up.getresponse()
            except OSError as e:
                return self._antworten(502, f"LM Studio nicht erreichbar: {e.__class__.__name__}")
            log(f"{self.command} {self.path} -> {antw.status}")
            self.send_response_only(antw.status)
            for k, v in antw.getheaders():
                if k.lower() in {"content-type", "cache-control"}:
                    self.send_header(k, v)
            self.send_header("Connection", "close")   # Inhalt endet mit dem Verbindungsende (auch für Streaming)
            self.end_headers()
            self.close_connection = True
            while True:
                stueck = antw.read1(65536)
                if not stueck:
                    break
                self.wfile.write(stueck)
                self.wfile.flush()
        except (OSError, http.client.HTTPException):
            self.close_connection = True   # Client weg oder Upstream abgebrochen: Generierung beenden
        finally:
            up.close()

    def do_GET(self) -> None:
        self._bearbeiten()

    def do_POST(self) -> None:
        self._bearbeiten()

    def _sonst(self) -> None:
        self._antworten(405, "Methode nicht erlaubt")

    do_PUT = do_DELETE = do_PATCH = do_HEAD = do_OPTIONS = do_CONNECT = do_TRACE = _sonst

    def log_message(self, format: str, *args: object) -> None:  # Standardprotokoll aus, eigenes oben
        pass


class Server(http.server.ThreadingHTTPServer):
    request_queue_size = 16   # muss vor dem Binden feststehen


def main() -> int:
    srv = Server(LISTEN, Filter)
    log(f"Filter auf {LISTEN[0]}:{LISTEN[1]} -> {UPSTREAM[0]}:{UPSTREAM[1]}, Modelle: {sorted(MODELLE)}")
    srv.serve_forever()
    return 0


if __name__ == "__main__":
    sys.exit(main())
