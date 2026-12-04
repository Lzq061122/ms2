"""Rive console dimensions and input stations in the 1280 × 1024 artboard."""
from pathlib import Path
import os

HERE=Path(__file__).resolve().parent
SHARED=HERE.parents[2]/"shared"
EVIDENCE=HERE.parents[2]/"evidence"/"A"/"console"
OUT=Path(os.environ.get("FUI_RIVE_PREVIEW",str(HERE.parent/".console-preview"))).resolve()
BODY_NAMES=["head","torso","pelvis","r_arm","l_arm","r_leg","l_leg","pack"]
STORES=["rifle","launcher","shield"]
FINS=[f"fin{i}" for i in range(1,7)]
PARTS=BODY_NAMES+STORES+FINS
NAMES=["Head array","Torso","Hip section","Right arm","Left arm","Right leg","Left leg","Backpack","Rifle","Launcher","Shield"]+[f"Fin {i:02}" for i in range(1,7)]
BOX=(212,160,556,554)
# The camera plates share a registered orthographic window.
PLATE=(241,171,456,532)
FRAMES=["front","frame"]
INK="101B20"
PANEL="16262C"
RIB="273A3E"
DIM="A8B8AD"
PALE="E0E9DE"
LIGHT="AFBCAB"
DARK="1C3636"
TEAL="9AE9BF"
FAULT="FF827A"
LIMIT="FFBD6A"
