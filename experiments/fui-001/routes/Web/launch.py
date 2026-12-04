"""Serve the experiment, including shared assets, on a loopback-only ephemeral port."""
import functools
import http.server
import threading
import webbrowser
from pathlib import Path

root = Path(__file__).resolve().parents[2]
handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=root)
with http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
    url = f"http://127.0.0.1:{server.server_port}/routes/Web/"
    print(url, flush=True)
    threading.Timer(.2, webbrowser.open, args=(url,)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
