# Original Blender BVH smoke test; no third party GPL addon copied.
import bpy
from mathutils.bvhtree import BVHTree
bpy.ops.mesh.primitive_cube_add(size=1,location=(0,0,0)); a=bpy.context.object
bpy.ops.mesh.primitive_cube_add(size=1,location=(.4,0,0)); b=bpy.context.object

def tree(o):
    return BVHTree.FromPolygons([o.matrix_world @ v.co for v in o.data.vertices],[list(p.vertices) for p in o.data.polygons])
assert tree(a).overlap(tree(b))
b.location.x=2; bpy.context.view_layer.update(); assert not tree(a).overlap(tree(b))
print('BLENDER_BVH_SMOKE_PASS')
