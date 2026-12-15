"""Shared UV, vertex-AO, normal, studio proof and on-disk GLB checks."""
import math
import json
import struct
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from pathlib import Path
import bpy

def surface_quality(meshes, ao_radius=.32, samples=20):
    coords, faces = [], []
    for o in meshes:
        o.data.update()
        start = len(coords)
        coords.extend(o.matrix_world @ v.co for v in o.data.vertices)
        faces.extend([i+start for i in p.vertices] for p in o.data.polygons)
    tree = BVHTree.FromPolygons(coords, faces)
    prior = bpy.context.view_layer.objects.active
    for o in meshes:
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=.012)
        bpy.ops.object.mode_set(mode="OBJECT")
        if hasattr(bpy.ops.object, "shade_smooth_by_angle"):
            bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
        else:
            for p in o.data.polygons:
                p.use_smooth = True
        col = o.data.color_attributes.get('Col') or o.data.color_attributes.new(name='Col', type='BYTE_COLOR', domain='POINT')
        nmatrix = o.matrix_world.to_3x3().inverted_safe().transposed()
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            n = (nmatrix @ v.normal).normalized()
            if n.length < .5:
                n = Vector((0,0,1))
            b = n.cross(Vector((0,0,1) if abs(n.z)<.9 else (1,0,0))).normalized()
            tangent = n.cross(b)
            occlusion = 0.0
            for i in range(samples):
                u = (i + .5)/samples; angle = i * 2.3999632297
                d = u**.5*(math.cos(angle)*b + math.sin(angle)*tangent) + (1-u)**.5*n
                _, _, _, dist = tree.ray_cast(p + n*.003, d, ao_radius)
                if dist is not None:
                    occlusion += (1.0-dist/ao_radius)**.45
            vcol = max(.40, 1.0 - .68*occlusion/samples)
            col.data[v.index].color = (vcol,vcol,vcol,1)
        o.data.color_attributes.active_color = col
        o.select_set(False)
    bpy.context.view_layer.objects.active = prior

def _point(o, at):
    o.rotation_euler = (Vector(at)-o.location).to_track_quat('-Z','Y').to_euler()

def studio_proof(path, target, camera_location, size, resolution=(760,650), samples=22):
    # Run after export; the studio is not part of the asset.
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'; scene.cycles.samples = samples; scene.cycles.use_denoising = bool(getattr(bpy.app.build_options, "cycles_embree", False) and getattr(bpy.app.build_options, "openimagedenoise", False))
    scene.render.resolution_x, scene.render.resolution_y = resolution
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.world = bpy.data.worlds.new("StudioWorld")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes.get('Background').inputs[0].default_value = (.16,.20,.25,1)
    scene.world.node_tree.nodes.get('Background').inputs[1].default_value = .3
    bpy.ops.object.camera_add(location=camera_location)
    cam = bpy.context.object
    _point(cam, target); cam.data.lens=55; scene.camera=cam
    def lamp(name, offset, watts, tint, diameter):
        base=Vector(target)
        light=bpy.data.lights.new(name,'AREA'); light.energy=watts*size*size
        light.color=tint; light.shape='DISK'; light.size=diameter*size
        obj=bpy.data.objects.new(name,light); scene.collection.objects.link(obj)
        obj.location=base+Vector(offset)*size; _point(obj, target)
    lamp('Warm key',(-1.2,-1.5,2.1),365,(1,.85,.68),1.35)
    lamp('Cool fill',(1.85,-.4,1.15),200,(.68,.83,1),1.8)
    lamp('Edge light',(.4,1.7,1.75),490,(1,.9,.76),1.1)
    bpy.ops.mesh.primitive_plane_add(size=size*100,location=(0,0,-.02))
    ground=bpy.data.materials.new('StudioSlate'); ground.diffuse_color=(.055,.072,.084,1)
    ground.use_nodes=True
    ground.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=ground.diffuse_color
    bpy.context.object.data.materials.append(ground)
    clay=bpy.data.materials.new('Clay Override');clay.use_nodes=True
    shader=clay.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(.84,.84,.84,1); shader.inputs['Roughness'].default_value=.68
    p=Path(path); p.parent.mkdir(parents=True,exist_ok=True)
    # Leave the slate floor and lighting identical in both proofs; only the
    # model changes. Materials are already exported, then restored in memory.
    originals = {}
    floor = bpy.context.object
    for ob in scene.objects:
        if ob.type == 'MESH' and ob != floor:
            slots = ob.data.materials
            originals[ob.name] = list(slots)
            if not slots:
                slots.append(clay)
            else:
                for i in range(len(slots)):
                    slots[i] = clay
    scene.render.filepath=str(p.with_name(p.stem+'-clay.png'));bpy.ops.render.render(write_still=True)
    for name, original in originals.items():
        slots = bpy.data.objects[name].data.materials
        if not original:
            slots.clear()
        else:
            for i, material in enumerate(original):
                slots[i] = material
    scene.render.filepath=str(p.with_name(p.stem+'-material.png'));bpy.ops.render.render(write_still=True)
    # Blend no dependency on system image tools: compose both PNGs in Blender.
    import numpy as np
    images=[]
    for suffix in ('-clay.png','-material.png'):
        im=bpy.data.images.load(str(p.with_name(p.stem+suffix)),check_existing=False)
        buf=np.empty(resolution[0]*resolution[1]*4,np.float32); im.pixels.foreach_get(buf)
        images.append(buf.reshape((resolution[1],resolution[0],4)))
    side=bpy.data.images.new('Comparative proof',width=resolution[0]*2,height=resolution[1],alpha=False)
    side.pixels.foreach_set(np.concatenate(images,axis=1).reshape(-1))
    side.filepath_raw=str(p); side.file_format='PNG'; side.save()

def inspect_glb(path):
    with open(path,'rb') as f:
        magic, version, _ = struct.unpack('<4sII',f.read(12))
        assert magic == b'glTF' and version==2
        size, typ = struct.unpack('<I4s',f.read(8)); assert typ == b'JSON'
        d=json.loads(f.read(size))
    primitives=[p for m in d['meshes'] for p in m['primitives']]
    count=sum(d['accessors'][p.get('indices',p['attributes']['POSITION'])]['count']//3 for p in primitives)
    return {'tris':count,'meshes':len(d['meshes']),'primitives':len(primitives),
            'all_uv':all('TEXCOORD_0' in p['attributes'] for p in primitives),
            'all_vertex_ao':all('COLOR_0' in p['attributes'] for p in primitives),
            'animations':[a.get('name','') for a in d.get('animations',[])],
            'skin_count':len(d.get('skins',[]))}
