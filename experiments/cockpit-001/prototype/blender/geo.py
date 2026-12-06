"""bmesh helpers for the RX-93 cockpit builders (Blender 5.3).

Everything is authored as real geometry: chamfers are bevels, panel seams are
modelled gaps, vents are recessed slots. No texture atlases, no generated
images. Flat shading everywhere except curved parts, which get smooth shading
with sharp edges by angle so bevel highlights stay crisp.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector


# ------------------------------------------------------------- materials ----
def make_mat(name, color, metallic=0.0, roughness=0.6, emission=None, strength=0.0):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


# ----------------------------------------------------------------- parts ----
class Part:
    """Accumulates primitives into one named mesh object."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.mats = []

    # -- internals --
    def _mi(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def _append(self, tmp, matrix, mat, smooth=False, sharp_angle=None):
        mi = self._mi(mat)
        vmap = {}
        for v in tmp.verts:
            vmap[v] = self.bm.verts.new(matrix @ v.co)
        for f in tmp.faces:
            try:
                nf = self.bm.faces.new([vmap[v] for v in f.verts])
            except ValueError:
                continue
            nf.material_index = mi
            nf.smooth = smooth
        tmp.free()
        return mi

    @staticmethod
    def _xf(center, rot):
        m = Matrix.Translation(Vector(center))
        if rot is not None:
            m = m @ rot
        return m

    # -- primitives --
    def box(self, size, center, mat, chamfer=0.0, rot=None, taper=None):
        """Chamfered box. taper=(sx, sy) scales the +Z face for wedge shapes."""
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0)
        for v in tmp.verts:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if taper is not None:
            for v in tmp.verts:
                if v.co.z > 0.0:
                    v.co.x *= taper[0]
                    v.co.y *= taper[1]
        if chamfer > 0.0:
            bmesh.ops.bevel(
                tmp,
                geom=list(tmp.edges),
                offset=chamfer,
                offset_type="OFFSET",
                segments=1,
                profile=0.5,
                affect="EDGES",
                clamp_overlap=True,
            )
        return self._append(tmp, self._xf(center, rot), mat)

    def cyl(self, radius, depth, center, mat, axis="Z", segs=24, radius2=None, chamfer=0.0, rot=None):
        tmp = bmesh.new()
        bmesh.ops.create_cone(
            tmp,
            cap_ends=True,
            cap_tris=False,
            segments=segs,
            radius1=radius,
            radius2=radius if radius2 is None else radius2,
            depth=depth,
        )
        if chamfer > 0.0:
            rim = [e for e in tmp.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
            bmesh.ops.bevel(tmp, geom=rim, offset=chamfer, offset_type="OFFSET", segments=1,
                            profile=0.5, affect="EDGES", clamp_overlap=True)
        base = {"Z": Matrix.Identity(4), "X": Matrix.Rotation(math.radians(90), 4, "Y"),
                "Y": Matrix.Rotation(math.radians(-90), 4, "X")}[axis]
        m = self._xf(center, rot) @ base
        mi = self._append(tmp, m, mat, smooth=True)
        return mi

    def sphere(self, radius, center, mat, segs=32, rings=16):
        tmp = bmesh.new()
        bmesh.ops.create_uvsphere(tmp, u_segments=segs, v_segments=rings, radius=radius)
        return self._append(tmp, self._xf(center, None), mat, smooth=True)

    def prism(self, pts, depth, center, mat, plane="XY", rot=None, chamfer=0.0):
        """Extrude a 2D polygon. plane selects which axes the polygon lives in."""
        tmp = bmesh.new()
        def to3(p, z):
            if plane == "XY":
                return (p[0], p[1], z)
            if plane == "YZ":
                return (0.0, p[0], p[1]) if False else (z, p[0], p[1])
            return (p[0], z, p[1])  # XZ
        lo = [tmp.verts.new(to3(p, -depth * 0.5)) for p in pts]
        hi = [tmp.verts.new(to3(p, depth * 0.5)) for p in pts]
        n = len(pts)
        tmp.faces.new(list(reversed(lo)))
        tmp.faces.new(hi)
        for i in range(n):
            j = (i + 1) % n
            tmp.faces.new([lo[i], lo[j], hi[j], hi[i]])
        bmesh.ops.recalc_face_normals(tmp, faces=list(tmp.faces))
        if chamfer > 0.0:
            bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=chamfer, offset_type="OFFSET",
                            segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
        return self._append(tmp, self._xf(center, rot), mat)

    def quad(self, corners, mat, uv=True):
        """Screen quad. corners[0] must be the viewer's bottom-left."""
        mi = self._mi(mat)
        vs = [self.bm.verts.new(Vector(c)) for c in corners]
        f = self.bm.faces.new(vs)
        f.material_index = mi
        if uv:
            for loop, coord in zip(f.loops, ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))):
                loop[self.uv].uv = coord
        return mi

    def tube_between(self, p0, p1, radius, mat, segs=16, radius2=None):
        """Cylinder spanning two points."""
        a, b = Vector(p0), Vector(p1)
        d = b - a
        length = d.length
        if length < 1e-6:
            return None
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        return self.cyl(radius, length, tuple((a + b) * 0.5), mat, axis="Z", segs=segs,
                        radius2=radius2, rot=rot)

    def bellows(self, p0, p1, r_in, r_out, rings, mat, segs=24):
        """Corrugated sleeve between two points (neck seal)."""
        a, b = Vector(p0), Vector(p1)
        d = b - a
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        tmp = bmesh.new()
        total = d.length
        ring_verts = []
        steps = rings * 2
        for i in range(steps + 1):
            t = i / steps
            r = r_out if i % 2 == 1 else r_in
            ring = []
            for s in range(segs):
                ang = 2.0 * math.pi * s / segs
                ring.append(tmp.verts.new((math.cos(ang) * r, math.sin(ang) * r, (t - 0.5) * total)))
            ring_verts.append(ring)
        for i in range(steps):
            for s in range(segs):
                s2 = (s + 1) % segs
                tmp.faces.new([ring_verts[i][s], ring_verts[i][s2], ring_verts[i + 1][s2], ring_verts[i + 1][s]])
        bmesh.ops.recalc_face_normals(tmp, faces=list(tmp.faces))
        return self._append(tmp, self._xf(tuple((a + b) * 0.5), rot), mat, smooth=False)

    def slot_row(self, origin, u, v, nrm, count, pitch, length, width, depth, mat):
        """Row of recessed slots. origin is the centre of the first slot; u is the row
        direction, v the slot length direction, nrm the outward surface normal."""
        u_v, v_v, n_v = Vector(u), Vector(v), Vector(nrm)
        for i in range(count):
            c = Vector(origin) + u_v * (i * pitch) - n_v * (depth * 0.5)
            rot = Matrix((u_v, v_v, n_v)).transposed().to_4x4()
            self.box((width, length, depth), tuple(c), mat, rot=rot)

    # -- finish --
    def finish(self, collection=None, sharp_angle_deg=32.0):
        me = bpy.data.meshes.new(self.name)
        self.bm.normal_update()
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        if sharp_angle_deg is not None:
            me.set_sharp_from_angle(angle=math.radians(sharp_angle_deg))
        ob = bpy.data.objects.new(self.name, me)
        (collection or bpy.context.scene.collection).objects.link(ob)
        return ob


def rot_from_axes(x_axis, y_axis, z_axis):
    """4x4 rotation whose columns are the given world axes."""
    m = Matrix((Vector(x_axis), Vector(y_axis), Vector(z_axis))).transposed()
    return m.to_4x4()


def new_collection(name):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col
