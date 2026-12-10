"""Startet PrintShop_one/serve.py im Container auf 0.0.0.0:8766 (serve.py selbst bindet fest an 127.0.0.1)."""
import http.server
import sys

sys.path.insert(0, "/srv")
import serve  # noqa: E402  (aus dem eingebundenen PrintShop-Stand)

server = http.server.ThreadingHTTPServer(("0.0.0.0", 8766), serve.NoCacheHandler)
print("PrintShop-Ziel: 0.0.0.0:8766 ->", serve.WWW_ROOT, flush=True)
server.serve_forever()
