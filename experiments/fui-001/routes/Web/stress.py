"""Serve a disposable edit of the instrument at /routes/Web/. The originals stay reusable."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import sys
from time import perf_counter
source=Path(__file__).resolve().parent
changes = {
    "panel.css": [("--number-size:74px","--number-size:88px"),("--main-font:Condensed", "--main-font:Barlow")],
    "panel.js": [("detailX:752,alertStripe:false,extraMarker:false", "detailX:761,alertStripe:true,extraMarker:true")],
}
class Stress(SimpleHTTPRequestHandler):
    def do_GET(self):
        key=self.path.rsplit("/",1)[-1]
        if key not in changes or not self.path.startswith("/routes/Web/"):
            return super().do_GET()
        text=(source/key).read_text(encoding="utf-8-sig")
        for old,new in changes[key]:
            if old not in text:
                return self.send_error(500,"Edit anchor missing")
            text=text.replace(old,new,1)
        result=text.encode()
        self.send_response(200);self.send_header("Content-Type","text/css" if key.endswith("css") else "text/javascript");self.send_header("Content-Length",str(len(result)));self.end_headers();self.wfile.write(result)
if __name__=="__main__":
    server=ThreadingHTTPServer(("127.0.0.1",int(sys.argv[1]) if len(sys.argv)>1 else 0),partial(Stress,directory=source.parents[1]))
    print(server.server_port,flush=True);server.serve_forever()
