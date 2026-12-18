# RC18B Motion Clip Bridge

Six original hand-authored upper-body channel clips replace the corresponding pose evaluator gestures; all retain their original registry IDs, duration and loop semantics. Existing footage, action IDs, Voice and CapCut are unaffected. This is not mocap, skeletal retargeting, Ozz, or Motion Matching.

To override a clip in development, put a JSON bank with the exact format of `motion/upper_body_clips.json` at `user://motion_clips_rc18b.json` and restart. The six approved action IDs, durations, upper-body channels, finite angle limits, increasing normalized timestamps and loop seam are validated. Invalid overrides are rejected individually; the packaged clip remains. The override is shared only by RC18B-compatible code and never written by the installer. Do not use unauthorized motion assets.

No root motion, lower-body imported clip, GLB retargeting or skeletal mapping is provided in this release.

The same cup pitch function now drives both target IK and attached-object transform. It is only a small hold-phase variation, not a solution to grip occlusion or unreachable targets.

Test: use scenes.rc17c_collision_review.json; compare at 36–44s, wave and shrug, against RC18A. Also inspect cup and banana. Export 60fps and send the production ZIP (not just launcher ZIP).
