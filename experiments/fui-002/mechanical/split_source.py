"""Recover edge-connected shells even where two independent solids touch at a single vertex."""
import os
from pathlib import Path
import trimesh
source=Path(os.environ["OP3_DESCRIPTION"])/"meshes"
out=source.parent/"study-shells"
out.mkdir(exist_ok=True)
for stem in ("body","ra2","ra3"):
    mesh=trimesh.load(source/(stem+".stl"))
    pieces=sorted(mesh.split(only_watertight=False),key=lambda m:(-len(m.faces),*m.centroid))
    for rank,piece in enumerate(pieces):
        piece.export(out/f"{stem}-{rank:02}.stl")
