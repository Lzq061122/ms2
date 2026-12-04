"""Build size/contrast inspection plates from frames of the real instrument window."""
from pathlib import Path
import argparse
from PIL import Image
from statistics import median

def luminance(rgb):
    channels=[v/255 for v in rgb]
    channels=[v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in channels]
    return sum(k*v for k,v in zip((.2126,.7152,.0722),channels))

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("directory",type=Path)
    args=parser.parse_args()
    folder=args.directory
    state=Image.open(folder/"arm.png").convert("RGB")
    if state.size!=(1280,1024): raise ValueError(state.size)
    for width in [480,720]:
        panel=state.resize((width,round(width*state.height/state.width)),Image.Resampling.LANCZOS)
        frame=Image.new("RGB",(1920,1080),(18,19,29))
        frame.paste(panel,((1920-panel.width)//2,(1080-panel.height)//2))
        frame.save(folder/f"1080p-{width}.png",optimize=True)
    state.crop((887,145,1267,810)).save(folder/"zoom-diagnosis.png")
    state.crop((216,160,883,755)).save(folder/"zoom-airframe.png")
    for fore in ["f1e8ef","aba2bd","9ce6d8","ffc077","ff797b"]:
        a=luminance(bytes.fromhex(fore))
        for base in ["11101f","242034"]:
            b=luminance(bytes.fromhex(base))
            print(f"{fore} on {base}: {(max(a,b)+.05)/(min(a,b)+.05):.2f}:1")
