"""Original cut-metal cladding & inspection hardware for the FT-01 demonstrator.
Coordinates match the source modeller (x anatomical right, y up, z aft)."""
import math
import bpy
from mathutils import Vector

def fit(model, parts):
    xyz = model["xyz"]
    mats = model["MATERIALS"]
    def panel(region, name, vertices, depth, thickness, mat):
        count = len(vertices)
        points = [xyz((x,y,depth+t)) for t in (0,thickness) for x,y in vertices]
        faces = [tuple(reversed(range(count))),tuple(range(count,count*2))]
        faces += [(j,(j+1)%count,(j+1)%count+count,j+count) for j in range(count)]
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(points,[],faces)
        mesh.update()
        o=bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(o)
        model["attach"](o,"Inspection",name,mat,.024)
        parts[o]=region
    def spindle(region,name,a,b,r,mat,sides=14,taper=None):
        o=model["cylinder"]("Inspection",name,a,b,r,mat,sides,taper,.009)
        parts[o]=region
    def pipe(region,name,points,r,mat):
        cv=bpy.data.curves.new(name,"CURVE")
        cv.dimensions="3D"
        cv.resolution_u=8
        cv.bevel_depth=r
        cv.bevel_resolution=2
        spline=cv.splines.new("BEZIER")
        spline.bezier_points.add(len(points)-1)
        for bp,p in zip(spline.bezier_points,points):
            bp.co=xyz(p)
            bp.handle_left_type=bp.handle_right_type="AUTO"
        o=bpy.data.objects.new(name,cv)
        bpy.context.collection.objects.link(o)
        o.data.materials.append(mats[mat])
        parts[o]=region
    for s,prefix in [(1,"r"),(-1,"l")]:
        arm,leg=prefix+"_arm",prefix+"_leg"
        def plate(reg,name,pts,z,th,mat):
            panel(reg,name,[(s*x,y) for x,y in pts],z,th,mat)
        # Each shoulder has a stepped leading edge and separate reveal, casting and inset.
        outer=[(2.18,4.09),(2.92,4.71),(4.13,4.53),(4.97,3.17),(4.64,2.22),(4.01,2.43),(3.67,3.17),(2.45,3.39)]
        plate(arm,"Cast pauldron carrier",outer,-.86,1.28,"graphite")
        plate(arm,"Canted top plate",[(2.22,4.09),(2.94,4.64),(4.07,4.46),(4.73,3.37),(4.05,3.51),(3.49,3.92),(2.47,3.75)],-1.14,.28,"shell")
        plate(arm,"Dropped corner plate",[(4.08,3.40),(4.78,3.23),(4.52,2.40),(4.03,2.56),(3.78,3.04)],-1.06,.27,"slate")
        for v in range(3):
            plate(arm,"Counterbored upper vane",[(3.07+.20*v,4.40-.034*v),(3.18+.20*v,4.38-.034*v),(3.48+.20*v,3.99-.034*v),(3.37+.20*v,4.00-.034*v)],-1.172,.07,"graphite")
        # Visual rhythm descends from shoulder edge to elbow collar and wrist.
        for cx,cy in [(2.59,4.03),(4.44,2.75),(1.93,3.85),(1.87,-4.67),(1.74,-6.47)]:
            reg=arm if cx>2 else ("torso" if cy>0 else leg)
            z=-1.19 if reg==arm else (-1.84 if cy>0 else -1.46)
            spindle(reg,"Inspection fastener",(s*cx,cy,z+.08),(s*cx,cy,z-.02),.079,"steel",8)
            spindle(reg,"Socket recess",(s*cx,cy,z-.02),(s*cx,cy,z-.03),.034,"frame",6)
        plate("torso","Collar cheek",[(.16,4.52),(.80,4.60),(2.27,4.08),(2.34,3.70),(1.84,3.76),(.59,4.14),(.20,4.14)],-1.76,.8,"slate")
        plate("torso","Collar milled lip",[(.22,4.51),(.80,4.56),(1.93,4.12),(1.78,4.08),(.72,4.34),(.24,4.33)],-1.81,.13,"steel")
        plate("head","Temple guard",[(.72,6.38),(1.21,6.20),(1.44,5.65),(1.39,4.99),(1.03,4.79),(.83,5.19),(1.02,5.66)],-.98,.77,"graphite")
        plate("head","Temple runner",[(.83,6.29),(1.16,6.12),(1.28,5.77),(1.21,5.47),(1.05,5.64)],-1.01,.12,"shell")
        plate("pelvis","Independent skirt",[(.43,.32),(1.27,.48),(1.89,.18),(1.78,-1.23),(1.33,-1.63),(.80,-1.38)],-1.48,.51,"slate")
        plate("pelvis","Skirt service cover",[(.58,.18),(1.25,.32),(1.64,.09),(1.55,-.70),(1.26,-1.05),(.87,-.87)],-1.53,.13,"shell")
        for i in range(3):
            plate("pelvis","Skirt exhaust slot",[(.85,-.15-i*.15),(1.42,-.05-i*.15),(1.39,-.13-i*.15),(.87,-.23-i*.15)],-1.55,.05,"frame")
        plate(leg,"Distal shin deflector",[(.66,-4.67),(1.03,-4.45),(1.70,-4.62),(2.26,-5.29),(1.86,-6.83),(1.45,-7.01),(1.12,-6.40)],-1.29,.45,"slate")
        plate(leg,"Split shin cover",[(.82,-4.77),(1.08,-4.59),(1.52,-4.73),(1.81,-5.16),(1.50,-6.61),(1.30,-6.53),(1.10,-5.61)],-1.37,.14,"shell")
        plate(leg,"Replaceable fore edge",[(1.85,-5.12),(2.08,-5.36),(1.80,-6.56),(1.59,-6.78)],-1.38,.13,"steel")
        for i in range(2):
            x=3.22+.24*i
            pipe(arm,"Elbow flex line",[(s*x,1.87,-.43),(s*(x+.17),1.59,-.79),(s*(x+.16),1.04,-.81),(s*(x+.12),.68,-.64)],.052,"steel")
        spindle(arm,"Elbow hub face",(s*3.39,1.10,-.30),(s*3.39,1.10,-.67),.40,"frame")
        spindle(arm,"Keyed elbow bearing",(s*3.39,1.10,-.66),(s*3.39,1.10,-.72),.28,"steel",16)
        spindle(arm,"Keyed drive core",(s*3.39,1.10,-.72),(s*3.39,1.10,-.77),.135,"brass",6)
        plate(arm,"Wrist bracer",[(3.0,.62),(3.41,.86),(3.99,.68),(4.11,-.28),(3.80,-1.18),(3.40,-1.27),(3.16,-.60)],-.85,.52,"slate")
        for i in range(4):
            plate(arm,"Forearm heat vane",[(3.27,.36-i*.21),(3.81,.49-i*.21),(3.83,.39-i*.21),(3.29,.25-i*.21)],-.89,.12,"steel")
        for i in range(4):
            x=3.24+.155*i
            pipe(arm,"Finger protective fairing",[(s*x,-1.68,-.17),(s*(x+.03),-1.92,-.28),(s*(x-.02),-2.11,-.13)],.083,"graphite")
        pipe("torso","Harness return",[(s*1.10,2.16,-1.36),(s*1.30,1.70,-1.45),(s*1.29,1.26,-1.42),(s*.89,1.03,-1.24)],.075,"steel")
    for j in range(2):
        x=-1.17+j*.23
        spindle("head","Aerial foot",(x,6.15,.25),(x,6.43,.20),.095,"frame")
        spindle("head","Flexible mast",(x,6.40,.20),(x-.13,7.15-j*.35,.36),.039,"steel",8,.019)

