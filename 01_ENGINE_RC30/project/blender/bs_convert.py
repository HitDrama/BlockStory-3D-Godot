# BlockStory - script Blender TIN CAY (di kem tool, khong lay tu goi tai nguyen).
# Chay: blender -b --factory-startup -Y [file.blend] --python-exit-code 1 -P bs_convert.py -- <src> <dst.glb> <json opts>
# Viec: nhap FBX/OBJ/DAE (hoac dung .blend da mo, khong auto-run script), ap dung bien doi, xuat GLB (Y len, co hoat anh).
import sys, json, os
import bpy

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if len(argv) < 2:
    print("BS_CONVERT=FAIL thieu tham so")
    sys.exit(1)
src, dst = argv[0], argv[1]
opts = json.loads(argv[2]) if len(argv) > 2 else {}
ext = os.path.splitext(src)[1].lower()

if ext != ".blend":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    if ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=src)
    elif ext == ".obj":
        if hasattr(bpy.ops.wm, "obj_import"):
            bpy.ops.wm.obj_import(filepath=src)
        else:
            bpy.ops.import_scene.obj(filepath=src)
    elif ext == ".dae":
        bpy.ops.wm.collada_import(filepath=src)
    else:
        print("BS_CONVERT=FAIL dinh dang khong ho tro: " + ext)
        sys.exit(1)

scale = float(opts.get("scale", 1.0))
if abs(scale - 1.0) > 1e-6:
    for ob in bpy.context.scene.objects:
        if ob.parent is None:
            ob.scale = (ob.scale[0] * scale, ob.scale[1] * scale, ob.scale[2] * scale)
# bo camera / den (Godot dung den cua boi canh)
for ob in list(bpy.context.scene.objects):
    if ob.type in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(ob, do_unlink=True)
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_yup=True, export_apply=True, export_animations=True)
print("BS_CONVERT=OK " + dst)
