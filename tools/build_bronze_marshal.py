"""Blender 4.3: blender -b Bronze-Marshal-Felt-and-Drape.blend -P build_bronze_marshal.py -- bronze_marshal.glb."""
import bpy
import math
import sys
from pathlib import Path
from mathutils import Vector, Euler, noise
from math import atan2, acos, cos, degrees, pi, radians, sin
OUT = str(Path(sys.argv[sys.argv.index("--")+1]).resolve())
sc = bpy.context.scene
sc.render.fps = 30
sc.render.fps_base = 1.0

# Keep the original cloth folds, head and hat geometry. Evaluate the original bevels and thickness.
objects = [o for o in sc.objects if o.type in {"MESH", "CURVE"} and o.name != "Ground" and not o.hide_render]
# Reduce subpixel studio bevel tessellation; work on the modeling scene in memory only.
for obj in objects:
    if obj.type == "CURVE":
        obj.data.resolution_u = min(obj.data.resolution_u, 6)
        obj.data.bevel_resolution = min(obj.data.bevel_resolution, 1)
    for modifier in obj.modifiers:
        if modifier.type == "BEVEL":
            modifier.segments = min(modifier.segments, 2 if obj.dimensions.length > .19 else 1)
    if obj.name.startswith(("Both-shoulder sarape", "Connected woven")):
        reduction = obj.modifiers.new("Realtime fabric topology", "DECIMATE")
        reduction.ratio = .57
        reduction.use_collapse_triangulate = True
        obj.modifiers.move(len(obj.modifiers) - 1, 0)
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
vv, pf, roles, ms, smooth = [], [], [], [], []
def bone_for(n, p):
    x,y,z = p
    if n.startswith("Hat"):
        return "head"
    if n.startswith("Sarape"):
        return "cloth_front" if y<0 else "cloth_back"
    s = ".L" if x<0 else ".R"
    if n.startswith(("Both-shoulder sarape","Stitched blanket","Loose woven","Restrained stitch","Low-profile oxidized","Gunmetal inset","Tiny clasp")):
        return "cloth_front" if y<0 else "cloth_back"
    if n.startswith("Connected woven"):
        return "chest"
    if n.startswith(("Long neck", "Neck collar")):
        return "neck"
    if z>2.1:
        return "head"
    if n.startswith(("Pelvic", "Tool belt","Utility belt", "dark traverse")):
        return "pelvis"
    if n.startswith(("Open hip bearing","Hip gimbal","Joint return")):
        return "thigh"+s
    if n.startswith(("Digit","Thumb","Exposed hand","Knuckle","Fitted wrist")):
        return "hand"+s
    if abs(x)>.29:
        if n.startswith(("Asymmetric shoulder","Layered shoulder","Upper arm","Open bicep","Slim arm")):
            return "upper_arm"+s
        return "forearm"+s
    if z<.155:
        return "foot"+s
    if z<.69:
        return "shin"+s
    if z<1.23:
        return "thigh"+s
    return "chest"

for o in objects:
    ev = o.evaluated_get(dg)
    me = ev.to_mesh()
    offset = len(vv)
    pts = [o.matrix_world @ v.co for v in me.vertices]
    role = bone_for(o.name, sum(pts, Vector((0,0,0))) / len(pts))
    vv.extend(pts)
    roles.extend([role]*len(pts))
    for p in me.polygons:
        pf.append(tuple(offset+j for j in p.vertices))
        ms.append(me.materials[p.material_index])
        smooth.append(p.use_smooth)
    ev.to_mesh_clear()

floor = min(v.z for v in vv)
def orient(p):
    # +Y Blender front exports as -Z in Godot/glTF; match all source object transforms first.
    return (-p[0], -p[1], p[2] - floor)
arm_data = bpy.data.armatures.new("Bronze Marshal Skeleton")
rig = bpy.data.objects.new("Rig", arm_data)
sc.collection.objects.link(rig)
bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
def bone(n, p, parent=None, length=.16):
    b=arm_data.edit_bones.new(n)
    b.head=orient(p)
    b.tail=b.head+Vector((0,0,length))
    if parent:
       b.parent=arm_data.edit_bones[parent]
bone("root",(0,0,floor),length=.17)
bone("pelvis",(0,.012,1.23),"root")
bone("chest",(0,.01,1.43),"pelvis",.38)
bone("neck",(0,.012,2.00),"chest")
bone("head",(0,.02,2.10),"neck",.25)
bone("cloth_front",(0,-.18,1.86),"chest")
bone("cloth_back",(0,.20,1.86),"chest")
for x, s in [(-1,".L"),(1,".R")]:
    bone("thigh"+s,(x*.16,.01,1.23),"pelvis",.31)
    bone("shin"+s,(x*.17,-.03,.655),"thigh"+s,.27)
    bone("foot"+s,(x*.17,.01,.17),"shin"+s,.15)
    bone("upper_arm"+s,(x*.334,.007,1.944),"chest",.23)
    bone("forearm"+s,(x*.44,-.05,1.55),"upper_arm"+s,.21)
    bone("hand"+s,(x*.48,-.06,1.22),"forearm"+s,.14)
bpy.ops.object.mode_set(mode="OBJECT")

md=bpy.data.meshes.new("Bronze Marshal unified mesh")
md.from_pydata([orient(v) for v in vv],[],pf)
md.update()
mesh=bpy.data.objects.new("BronzeMarshalBody",md)
sc.collection.objects.link(mesh)
groups={b.name:mesh.vertex_groups.new(name=b.name) for b in rig.pose.bones}
for i,(role,p) in enumerate(zip(roles,vv)):
    if role.startswith("cloth"):
        v=max(0.,min(1.,(1.90-p.z)/.58))
        v=v*v*(3-2*v)
        if v>0: groups[role].add([i],v,"REPLACE")
        if v<1: groups["chest"].add([i],1-v,"REPLACE")
    else:
        groups[role].add([i],1.,"REPLACE")
mesh.parent=rig
deform=mesh.modifiers.new("Bronze Marshal deform","ARMATURE")
deform.object=rig
mesh["source"]="Approved Bronze Marshal: Felt and Drape model"
mesh["surface_note"]="Vertex-baked coloration with grouped PBR material response; original distressed geometry remains."
# Map all diffuse colors on export, preserving material families as five draw surfaces rather than dozens.
families = [
  ("Felt and Woven Wool", 0.0,.86),
  ("Graphite and Enamel",.53,.51),
  ("Exposed Alloy",.66,.36),
  ("Patinated Bronze",.69,.43),
  ("Status Lamps",.10,.27),
  ("fps_lower_Felt and Woven Wool",0.0,.86),
  ("fps_lower_Graphite and Enamel",.53,.51),
  ("fps_lower_Exposed Alloy",.66,.36),
  ("fps_lower_Patinated Bronze",.69,.43),

]
for i,(name,metal,rough) in enumerate(families):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    bs=m.node_tree.nodes.get("Principled BSDF")
    a=m.node_tree.nodes.new("ShaderNodeVertexColor")
    a.layer_name="MarshalColor"
    m.node_tree.links.new(a.outputs["Color"],bs.inputs["Base Color"])
    bs.inputs["Metallic"].default_value=metal
    bs.inputs["Roughness"].default_value=rough
    if i==4:
        m.node_tree.links.new(a.outputs["Color"],bs.inputs["Emission Color"])
        bs.inputs["Emission Strength"].default_value=.65
    mesh.data.materials.append(m)
colors=md.color_attributes.new(name="MarshalColor", type="BYTE_COLOR", domain="CORNER")
md.color_attributes.active_color=colors
mat_cache={}
noise_cache={}
for f, srcm, sm in zip(md.polygons, ms, smooth):
    data=mat_cache.get(srcm.name)
    if not data:
        bs=next(n for n in srcm.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
        base=tuple(bs.inputs["Base Color"].default_value)[:3]
        n=srcm.name.lower()
        metal=bs.inputs["Metallic"].default_value
        family=4 if "signal light" in n else 0 if metal < .10 else 3 if any(s in n for s in ("bronze","brass","fastener","old finish")) else 2 if "brush" in n else 1
        if n=="recessed black cavities": family=0
        response=.22 if family==0 else .15
        if family==4 or "black cavities" in n: response=.01
        # Approximate the original procedural mottling at vertex scale, retain painted physical chips.
        data=(base,family,response)
        mat_cache[srcm.name]=data
    base,family,response=data
    if roles[f.vertices[0]].startswith(("thigh", "shin", "foot")):
        assert family < 4
        family += 5
    f.material_index=family
    f.use_smooth=sm
    for j in f.loop_indices:
        vi=md.loops[j].vertex_index
        if vi not in noise_cache:
            v=vv[vi]
            noise_cache[vi]=noise.noise(v*27)*.65 + noise.noise(v*118)*.35
        value=(1+response*noise_cache[vi])
        colors.data[j].color=tuple(max(0,min(1,c*value)) for c in base)+(1.,)

# Anatomical animation axes: X pitch (positive swings a descending limb forward),
# Y lateral lean and Z twist in exported Blender space. All bones intentionally
# share a canonical local basis; no root-motion translation is exported.
def rot(b,x=0,y=0,z=0):
    q=Euler(tuple(map(radians,(x,y,z))),"XYZ").to_quaternion()
    basis=b.bone.matrix_local.to_quaternion()
    b.rotation_quaternion=basis.inverted()@q@basis

def hips(dy,dz):
    b=rig.pose.bones["pelvis"]
    b.location=b.bone.matrix_local.to_quaternion().inverted()@Vector((0,dy,dz))

def legs(s,y,z,toe=0):
    # Two-link sagittal solve maintains feet at the prescribed heel strike/toeoff height.
    a, b = math.hypot(.575,.04), math.hypot(.485,.04)
    yp, zp = y, z-1.06
    d=min(a+b-.0001, max(abs(a-b)+.001, math.hypot(yp,zp)))
    a0=atan2(yp,-zp)+acos(max(-1.,min(1.,(d*d+a*a-b*b)/(2*d*a))))
    a1=a0-(pi-acos(max(-1.,min(1.,(a*a+b*b-d*d)/(2*a*b)))))
    rest1=atan2(.04,.575)
    rest2=atan2(-.04,.485)
    rot(rig.pose.bones["thigh"+s], degrees(a0-rest1))
    rot(rig.pose.bones["shin"+s], degrees(a1-rest2-a0+rest1))
    rot(rig.pose.bones["foot"+s], toe-degrees(a1-rest2))

def torso(pitch, lean, twist, flap, wind):
    bones=rig.pose.bones
    rot(bones["chest"],pitch,lean,twist)
    rot(bones["neck"],-pitch*.39,-lean*.45,-twist*.65)
    rot(bones["head"],-pitch*.15,-lean*.17,-twist*.15)
    rot(bones["cloth_front"],-abs(flap)-wind,lean*.5+flap*.33,flap*.33)
    rot(bones["cloth_back"],abs(flap)+wind,lean*.5-flap*.39,-flap*.37)

def arms(pitch, swing, bend, out):
    for s,k in [(".L",1),(".R",-1)]:
        rot(rig.pose.bones["upper_arm"+s],pitch+swing*k,-k*out,k*((swing*.10)+3))
        rot(rig.pose.bones["forearm"+s],bend+(swing*.20)*k)
        rot(rig.pose.bones["hand"+s],-bend*.16,-k*3,-k*1.6)

def step(phase,stride,rise,ground):
    # The contact phase is over half the cycle for walking, shorter for sprinting.
    if phase<ground:
        t=phase/ground
        return stride*(1-2*t),0.,-8*max(0.,(t-.72)/.28)
    t=(phase-ground)/(1-ground)
    return stride*(-cos(pi*t)),rise*sin(pi*t),-7*cos(pi*t)

def pose(name,phase):
    p=phase
    t=2*pi*p
    bones=rig.pose.bones
    for b in bones:
        b.location=(0,0,0)
        b.rotation_mode="QUATERNION"
        b.rotation_quaternion=(1,0,0,0)
    if name in {"walk","sprint","crouch_walk"}:
        stride,rise,ground,drop,lean,swing,bend={
            "walk":(.315,.13,.64,.055,-5,21,12),
            "sprint":(.47,.245,.49,.113,-15,31,24),
            "crouch_walk":(.245,.095,.66,.285,-22,11,24),
        }[name]
        dz=-drop+(.018 if name!="sprint" else .032)*cos(2*t)
        dy=-.04 if name=="crouch_walk" else 0
        hips(dy,dz)
        torso(lean+2*cos(2*t),2*sin(t),3.8*sin(t),sin(t-.8)*2.5,(-lean)*.18)
        arms(3,swing*cos(t),bend,8)
        for s,o in [(".L",0),(".R",.5)]:
            y,z,toe=step((p+o)%1,stride,rise,ground)
            legs(s,y-dy,z-dz,toe)
    elif name=="idle":
        dz=-.012+.012*cos(t)
        hips(0,dz)
        torso(1.3*sin(t),.9*sin(t),1.3*sin(t-.7),.8*sin(t-.6),.5)
        arms(0,1.7*sin(t),3,5)
        for s in (".L",".R"): legs(s,.002,-dz,0)
    elif name in ("aim","crouch"):
        aim=name=="aim"
        dz=(-.060 if aim else -.283)+.009*cos(t)
        dy=-.095 if aim else -.13
        hips(dy,dz)
        torso((-9 if aim else -25)+sin(t),1.2*sin(t),(-9 if aim else 0),sin(t)*1.2,3.0)
        arms(31 if aim else 6,8 if aim else 3,40 if aim else 29,9)
        legs(".L",.10-dy,-dz)
        legs(".R",-.11-dy,-dz)
    elif name=="jump":
        e=sin(pi*min(p,.95))**.7
        dz=-.025-.047*e
        hips(0,dz)
        torso(-10*e,3*e,-8*e,6*e,8*e)
        arms(18*e,-17*e,20*e+3,10)
        legs(".L",.15+.18*e,.35*e-dz,-14*e)
        legs(".R",-.09-.07*e,.19*e-dz,-22*e)
    elif name=="fall":
        torso(-9+3*sin(t),2*sin(t),4*sin(t-.5),3*sin(t),13)
        hips(0,-.05)
        arms(18,-12,23,12)
        legs(".L",.27,.37,-13)
        legs(".R",-.19,.22,-20)
    elif name=="land":
        e=sin(pi*(p**.63))**1.65
        dz=-.27*e
        dy=-.09*e
        torso(-24*e,0,2.2*e,6*e,7*e)
        hips(dy,dz)
        arms(17*e,0,20*e+3,9)
        legs(".L",.088-dy,-dz)
        legs(".R",-.080-dy,-dz)
    elif name=="slide":
        dz=-.44+.011*sin(t)
        dy=-.18
        torso(26+2*sin(t),-8,-9,3.4*sin(t),14)
        hips(dy,dz)
        arms(26,20,22,13)
        legs(".L",.49-dy,.030-dz,10)
        legs(".R",.21-dy,.018-dz,5)
    elif name=="climb":
        dz=-.085
        torso(-10,4*sin(t),8*sin(t),4*sin(t),7)
        hips(0,dz)
        arms(98,56*cos(t),37,14)
        legs(".L",.24,.29+.15*sin(t)-dz,18)
        legs(".R",.26,.29-.15*sin(t)-dz,18)
    elif name=="ride":
        hips(-.2,-.38)
        torso(-26,1.6*sin(t),1*sin(t),3*sin(t),17)
        arms(34,0,28,15)
        legs(".L",.19,.56,13)
        legs(".R",.19,.56,13)

# Use NLA track names explicitly, so Godot import gets stable lowercase clip names.
frames={"idle":108,"walk":28,"sprint":19,"crouch":60,"crouch_walk":34,"jump":19,
        "fall":30,"land":15,"slide":32,"aim":56,"climb":31,"ride":32}
rig.animation_data_create()
for name,duration in frames.items():
    act=bpy.data.actions.new(name)
    rig.animation_data.action=act
    for ix in range(duration+1):
        pose(name,ix/duration)
        for b in rig.pose.bones:
            if b.name=="root":
                continue
            b.keyframe_insert("rotation_quaternion",frame=ix+1,group=b.name)
            if b.name=="pelvis":
                b.keyframe_insert("location",frame=ix+1,group=b.name)
    rig.animation_data.action=None
    track=rig.animation_data.nla_tracks.new()
    track.name=name
    track.strips.new(name,1,act)
    track.mute=True

sc.frame_start=1
sc.frame_end=120
sc.frame_set(1)
bpy.ops.object.select_all(action="DESELECT")
mesh.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active=rig
# Export only the complete character. Omit authoring lights, cameras, and floor.
print("MARSHAL_MESH", len(md.vertices), len(md.polygons), len(arm_data.bones), floor, max(v.z for v in vv)-floor)
print("MARSHAL_CLIPS", ",".join(frames))
bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB", use_selection=True,
    export_animations=True,export_animation_mode="NLA_TRACKS", export_yup=True,
    export_vertex_color="MATERIAL",export_all_vertex_colors=False)