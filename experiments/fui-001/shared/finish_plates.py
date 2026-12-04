"""Trim isolated transparent equipment renders, keep body and pick passes registered."""
from pathlib import Path
from PIL import Image

folder = Path(__file__).resolve().parent / "art"
for key in ("arm","rifle","shield","launcher","fin"):
    file=folder / f"{key}.png"
    with Image.open(file) as im:
        bounds=im.getchannel("A").getbbox()
        if not bounds: raise ValueError(key)
        cropped=im.crop(bounds)
    cropped.save(file,optimize=True)

