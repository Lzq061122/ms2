"""Sampled service-plate graduation. Only the scale and guides live on this asset."""
from math import cos, sin, radians
from PIL import Image, ImageDraw

def make_scale(dest):
    im = Image.new("RGBA", (655*2, 500*2))
    d = ImageDraw.Draw(im)
    pale = (153,181,192,160)
    shadow = (115,147,174,93)
    def line(points,color,width):
        d.line([(round(x*2),round(y*2)) for x,y in points], fill=color, width=width*2)
    def point(angle,r):
        a=radians(angle)
        return (328+r*cos(a),250+r*sin(a))
    for i in range(144):
        a=i*2.5
        if 76<a<108 or 252<a<286:
            continue
        major=i%6==0
        line((point(a,227),point(a,216 if major else 222)),pale if major else shadow,2 if major else 1)
    for begin,end in ((6,55),(107,164),(180,232),(287,354)):
        line([point(a,233) for a in range(begin,end+1)],shadow,2)
    for y in range(42,460,46):
        line(((16,y),(31 if y%92==42 else 25,y)),pale,1)
    for dx,dy,flipx,flipy in ((12,14,1,1),(642,14,-1,1),(12,485,1,-1),(642,485,-1,-1)):
        line(((dx,dy+flipy*14),(dx,dy),(dx+flipx*26,dy)),pale,2)
    im.resize((655,500), Image.Resampling.LANCZOS).save(dest)

