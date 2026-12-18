# RC18C Motion & Contact QA
- No Scene JSON changes; old scenes remain supported.
- Sequential output uses per-actor upper-arm and forearm quaternion rate guard (600 deg/s, max continuity dt 0.12s). Reset at cuts, actor rebuild, gaps, render scene start. Raw seek/preflight remains stateless. This is a safety bound, not professional animation blending.
- Surface support plane is continuous rather than choosing an extreme AABB corner. Conservative gap possible. Cup and banana are carried forward of the hand with fixed-slot yaw transitions. Pickup and placement distance still require visual review.
- Table components are narrow-phase OBBs of actual meshes for arm checks and FCL, while route planning retains conservative broad obstacles. Torso-thigh adjacent joint pairs excluded from FCL audit with explicit count. Other overlaps remain candidates. Seat constraints not solved.
- Film QC reports ARM_RATE_LIMITED, ARM_TABLE_OVERLAP, USE_CONTACT_MISS, original warnings, raw arm rate and measured use error. Review those, not just peak filtered speed.
- No third-party animation library added; FCL and Mink retain previous scopes. No Jolt/Blender download.
