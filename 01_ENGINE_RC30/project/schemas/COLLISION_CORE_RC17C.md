# RC17C collision core — design and acceptance

## Scope and implementation
Independent GDScript implementation of segment/AABB slab intersection and oriented bounding-box separating axis test, plus conservative body-profile clearance and bounded post-IK elbow search. No external repository code or binaries incorporated. Runtime applies globally, not per example. The route algorithm uses existing AStarGrid2D; endpoints and every segment must pass clearance; authored paths are checked again using each actor's profile. A failed route holds the prior location. Ground prop routes use conservative maximum horizontal dimension; aircraft/boats retain existing special behavior. Proxies can reject usable narrow passages. Static standing point relocation can shift reach distance; contact-specific approach planning is not finished. Dynamic actor/prop collision response, seat contact and carried items require future work.

Arm guard tests distal upper arm, forearm, palm and outer fingers against torso and head bounding boxes. It allows a small tolerance at contact; exact shoulder twist can preserve the grip pivot but not necessarily the surface contact or object orientation. Fallback may change hand position or leave overlap unresolved. Legs, clothing/hair, GLB, all mesh-level collision, motion between arm frames, full-body coupling and smooth constrained IK remain unimplemented. Camera system not changed.

## Sources considered in prior research (not dependencies)
- https://github.com/flexible-collision-library/fcl — potential native geometry backend; requires build and benchmark.
- https://github.com/kevinzakka/mink — potential constrained IK design; MuJoCo representation needed.
- https://github.com/godot-jolt/godot-jolt — optional future physics backend for compatible Godot version; no binary bundled.
- https://github.com/EstebanBarreiro/anti_intersection_control — Blender BVH concept; no GPL addon code bundled.
- https://docs.godotengine.org/en/4.3/classes/class_physicsdirectspacestate3d.html — future Godot shape-query integration; not used by this geometric first pass.

## Acceptance
1. Launcher must pass import and 17 dedicated runtime geometry/path cases before Studio opens. Full legacy selftest not yet run.
2. Render existing RC17 sample for A/B; new sample includes these scenes and adds a park detour and gestures.
3. Inspect `film_qc.json`: warnings are not pass certification. `collision_core_frames` aggregates new frame diagnostics; cached frames are excluded. Check missing route, moved grip, hand/body intersection and visually inspect frame-to-frame motion.
4. Compare against eight reference films. Keep RC17B as rollback. Only expand to RC18 after motion/contact regression tests on other body types and environments.
