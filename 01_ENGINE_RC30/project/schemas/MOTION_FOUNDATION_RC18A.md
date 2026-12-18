# RC18A Motion Foundation — scope and acceptance

No scene schema changes. Existing move/gait/action fields are retained. Native timeline evaluation is deterministic and independent of prior rendered frames.

- Move distance: smooth trapezoidal speed integration, identical start/end and path geometry. Heading averages a small distance window along the route. Sharp polyline corners remain in root path.
- Standard/slow/fast walk for procedural core characters: distance-driven foot targets and sagittal two-link solve, separate footwear pivot. Blend to idle at boundaries. This is an approximation, not full world-space planted-foot optimization on turns, slopes, or contact actions. GLB uses existing gait.
- Multi-key action tracks: shape-preserving cubic interpolation between intermediate keys. Other actions remain existing procedural clips; no external mocap loaded.
- Native UI FAST 30 FPS; CINEMATIC/ULTRA 60 FPS. Renderer already supports 60. Rendering cost increases; old user projects remain unchanged on disk.
- Motion QC: compares local joint quaternion angular velocity and root speed across consecutive fresh render frames, same shot and actor instance; reports 720 deg/s counts as diagnostic, not certification. Collision and FCL reports stay separate.
- FCL/Mink: reuse RC17X venv only after re-probe. Mink remains a synthetic probe, FCL remains proxy audit. No Jolt retry in RC18A; no Blender required.

## Next architecture: actual animation clips
The current core is a hierarchy of Node3D pivots, not a conventional imported Skeleton3D animation library. Professional animation requires original/licensed animation clips, a mapping/retarget adapter, blending, root motion and contact constraints. Evaluate native Godot 4.3 AnimationLibrary/BoneMap before new C++ dependency. Sources consulted (no code imported):
- https://docs.godotengine.org/en/4.3/tutorials/assets_pipeline/retargeting_3d_skeletons.html
- https://docs.godotengine.org/en/4.3/tutorials/assets_pipeline/importing_3d_scenes/import_configuration.html
- https://github.com/GuilhermeGSousa/godot-motion-matching (newer version needs Godot 4.4+; root-motion clips required)
- https://guillaumeblanc.github.io/ozz-animation/documentation/ (MIT skeletal animation runtime; not a motion library)

## Acceptance
Same RC17C collision film, one render at cinematic 60 FPS. Compare walking and start/stop, compare cup/banana and gestures; inspect film_qc.json motion_review and FCL. No claim of parity with benchmark. If new motion regresses, retain RC17X; identify module from consolidated report.
