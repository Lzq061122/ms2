"""Make a portable local HTML copy from the exact running sources."""
import argparse
import base64
import json
from pathlib import Path

source = Path(__file__).resolve().parent
shared = source.parents[1] / "shared"
def data_uri(path, mime):
    data=path.read_text(encoding="utf-8-sig").encode("utf8") if mime=="application/json" else path.read_bytes()
    return f"data:{mime};base64," + base64.b64encode(data).decode("ascii")

def package(destination):
    html = (source/"index.html").read_text("utf-8")
    css = (source/"panel.css").read_text("utf-8-sig")
    for font in (shared/"fonts").glob("*.ttf"):
        css=css.replace("../../shared/fonts/"+font.name,data_uri(font,"font/ttf"))
    paths={f"../../shared/art/{p.name}":data_uri(p,"image/png") for p in (shared/"art").glob("*.png")}
    for rel in ("fixture.json","art/regions.json"):
        paths["../../shared/"+rel]=data_uri(shared/rel,"application/json")
    optics=(source/"optics.js").read_text("utf-8").replace("export function","function",1)
    js=(source/"panel.js").read_text("utf-8").replace('import {projectScreen} from "./optics.js";',optics,1)
    license_text=(shared/"fonts"/"OFL.txt").read_text("utf8")
    html=html.replace('<link rel="stylesheet" href="panel.css">',"<style>"+css+"</style>\n<script type=\"text/plain\" id=\"font-license\">"+license_text+"</script>")
    html=html.replace('<script type="module" src="panel.js"></script>',"<script>window.fuiBundle="+json.dumps(paths,separators=(",",":"))+"</script>\n<script type=\"module\">"+js+"</script>")
    destination.parent.mkdir(parents=True,exist_ok=True)
    destination.write_text(html,encoding="utf8",newline="\n")
    print(destination)
if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("destination",type=Path,nargs="?",default=source/".local"/"FT-01.html")
    package(parser.parse_args().destination)
