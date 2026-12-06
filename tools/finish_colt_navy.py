"""Prepare the user-supplied Colt Navy for Crackshot (Blender 4.3+).

Run: blender -b --python tools/finish_colt_navy.py
Preserves the supplied silhouette; adds normals, named parts, finishes and
surface-fitted silver snake inlays. Detailed finishes are shaded in Godot.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(ROOT / "art/pistol/colt_navy_source.glb"))
parts = sorted((o for o in bpy.context.scene.objects if o.type == "MESH"), key=lambda o: o.name)
transforms = {o: o.matrix_world.copy() for o in parts}
NAMES = ["WalnutLeft", "BluedCylinder", "LoadingLink", "LeverScrew",
         "BarrelWedge", "CaseHardenedFrame", "CylinderArbor", "Lockwork",
         "WalnutRight", "LoadingLever", "OctagonalBarrel"]


def material(name, color, metal, rough):
    result = bpy.data.materials.new(name)
    result.diffuse_color = (*color, 1)
    result.use_nodes = True
    bsdf = result.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    return result


steel = material("Navy blued steel", (.075, .09, .105), .88, .31)
case = material("Navy case hardened steel", (.28, .26, .24), .80, .34)
wood = material("Navy oiled walnut", (.19, .061, .025), .0, .33)
brass = material("Navy aged brass", (.58, .39, .13), .82, .33)
silver = material("Navy silver snake", (.73, .77, .78), .92, .25)
black = material("Navy dark recess", (.016, .019, .021), .40, .49)

for i, obj in enumerate(parts):
    # Recover original CAD coordinates before assigning one consistent game fit.
    obj.data.transform(Matrix.Scale(1000, 4) @ transforms[obj])
    obj.parent = None
    obj.matrix_world = Matrix.Identity(4)
    obj.name = NAMES[i]
    obj.data.materials.clear()
    obj.data.materials.append(wood if i in (0, 8) else case if i in (2, 5, 9) else steel)
    if i == 5:
        obj.data.materials.append(brass)
        for face in obj.data.polygons:
            z = sum(obj.data.vertices[v].co.z for v in face.vertices) / len(face.vertices)
            face.material_index = int(z < 9.1)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.00001)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(obj.data)
    bm.free()
    for face in obj.data.polygons:
        face.use_smooth = True
    bpy.context.view_layer.objects.active = obj
    split = obj.modifiers.new("Preserve CAD creases", "EDGE_SPLIT")
    split.split_angle = math.radians(38)
    bpy.ops.object.modifier_apply(modifier=split.name)

# The supplied lockwork mesh contains a disconnected trigger and hammer.
lock = parts[7]
trigger = lock.copy()
trigger.data = lock.data.copy()
bpy.context.collection.objects.link(trigger)
trigger.name = "Trigger"
for obj, keep_upper in ((lock, True), (trigger, False)):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    remove = [f for f in bm.faces if (f.calc_center_median().z > 10) != keep_upper]
    bmesh.ops.delete(bm, geom=remove, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
lock.name = "Hammer"


def catmull(points, steps=10):
    result = []
    padded = [points[0]] + points + [points[-1]]
    for i in range(1, len(padded) - 2):
        a, b, c, d = [Vector(p) for p in padded[i - 1:i + 3]]
        for j in range(steps):
            t = j / steps
            result.append(.5 * ((2*b) + (-a+c)*t + (2*a-5*b+4*c-d)*t*t + (-a+3*b-3*c+d)*t*t*t))
    return result + [Vector(points[-1])]


def make_snake(grip, side):
    tree = BVHTree.FromPolygons([v.co for v in grip.data.vertices],
                                [p.vertices for p in grip.data.polygons])
    path = []
    for i in range(151):
        a = i / 150 * math.tau * 2.65
        h = a / math.tau
        path.append(Vector((-15.95 + .30*h + (1.35-.09*h)*math.cos(a),
                            2.20 + .59*h + .46*math.sin(a))))
    path += catmull([path[-1], (-14.9, 4.35), (-14.7, 5.55),
                     (-14.25, 6.8), (-13.95, 7.85), (-13.30, 8.20), (-12.65, 8.20)], 12)[1:]
    normal = Vector((0, side, 0))
    vertices, faces = [], []
    for i, point in enumerate(path):
        hit, _, _, _ = tree.ray_cast(Vector((point.x, side*10, point.y)), -normal)
        if hit is None:
            raise ValueError("Snake left the walnut grip: " + str(point))
        tangent = path[min(i+1, len(path)-1)] - path[max(0, i-1)]
        tangent = Vector((tangent.x, 0, tangent.y)).normalized()
        across = tangent.cross(normal).normalized()
        radius = .22 * min(1, .24 + i*.12)
        for j in range(10):
            angle = j / 10 * math.tau
            vertices.append(hit + normal*(.075+.07*math.sin(angle)) + across*(radius*math.cos(angle)))
        if i:
            for j in range(10):
                a = (i-1)*10+j
                b = (i-1)*10+(j+1)%10
                faces.append((a, b, b+10, a+10))
    faces += [tuple(reversed(range(10))), tuple(range((len(path)-1)*10, len(path)*10))]
    mesh = bpy.data.meshes.new("Coiled silver snake")
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(silver)
    snake = bpy.data.objects.new("SilverSnake" + ("Left" if side > 0 else "Right"), mesh)
    bpy.context.collection.objects.link(snake)
    for p in mesh.polygons:
        p.use_smooth = True
    end = path[-1]
    hit = tree.ray_cast(Vector((end.x, side*10, end.y)), -normal)[0]
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, location=hit + normal*.12)
    head = bpy.context.object
    head.name = snake.name + "Head"
    head.scale = (.42, .12, .23)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    head.data.materials.append(silver)
    # Small dark eye remains legible at inspection distance.
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=4,
                                      location=hit + Vector((.16, side*.235, .075)))
    eye = bpy.context.object
    eye.name = snake.name + "Eye"
    eye.scale = (.045, .026, .045)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    eye.data.materials.append(black)


make_snake(parts[0], 1)
make_snake(parts[8], -1)

# The export converts Blender Z-up to glTF Y-up. Fit the grip around the
# existing firing-hand anchor; point the bore along Godot -Z.
fit = Matrix(((0, -.014, 0, 0), (.014, 0, 0, .168), (0, 0, .014, -.174), (0, 0, 0, 1)))
for obj in list(bpy.context.scene.objects):
    if obj.type == "MESH":
        obj.data.transform(fit @ obj.matrix_world)
        obj.matrix_world = Matrix.Identity(4)
    else:
        bpy.data.objects.remove(obj, do_unlink=True)

root = bpy.data.objects.new("ColtNavyExterior", None)
bpy.context.collection.objects.link(root)
for obj in list(bpy.context.scene.objects):
    if obj.type == "MESH":
        obj.parent = root


def pivot(name, obj, source_point):
    p = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(p)
    p.parent = root
    p.location = fit @ Vector(source_point)
    obj.parent = p
    obj.location = -p.location
    return p


pivot("ArticulatedHammer", lock, (-9.5, 0, 11.4))
pivot("ReloadCylinder", parts[1], (-4.661987, 0, 12.698076))
bpy.ops.export_scene.gltf(filepath=str(ROOT / "art/pistol/blondie_navy.glb"),
                          export_format="GLB", export_yup=True, export_animations=False)
print("COLT NAVY FINISH: exported supplied model, eleven source parts, bilateral silver snakes")
