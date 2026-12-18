"""Isolated collision-aware IK candidate. Does not modify the production rig."""
import json
import numpy as np
import mujoco
import mink
XML='''<mujoco><worldbody>
<geom name="torso" type="box" pos="0 0 0.25" size=".19 .12 .25"/>
<body name="upper" pos=".30 0 .42"><joint name="shoulder" type="hinge" axis="0 1 0" range="-90 90" limited="true"/>
<geom name="upper_geom" type="capsule" fromto="0 0 0 .20 0 0" size=".035"/>
<body name="fore" pos=".20 0 0"><joint name="elbow" type="hinge" axis="0 1 0" range="-100 100" limited="true"/>
<geom name="fore_geom" type="capsule" fromto="0 0 0 .20 0 0" size=".035"/><site name="hand" pos=".20 0 0" size=".015"/></body></body></worldbody></mujoco>'''
model=mujoco.MjModel.from_xml_string(XML); cfg=mink.Configuration(model)
task=mink.FrameTask(frame_name='hand',frame_type='site',position_cost=1.0,orientation_cost=0.0,lm_damping=1.0)
goal=np.array([.62,0,.25]); task.set_target(mink.SE3.from_translation(goal))
limit=mink.CollisionAvoidanceLimit(model,geom_pairs=[(['upper_geom','fore_geom'],['torso'])],minimum_distance_from_collisions=.015,collision_detection_distance=.12)
limits=[mink.ConfigurationLimit(model),limit]
for _ in range(160):
    v=mink.solve_ik(cfg,[task],.03,'daqp',damping=1e-3,limits=limits); cfg.integrate_inplace(v,.03)
err=float(np.linalg.norm(cfg.data.site_xpos[model.site('hand').id]-goal))
distances=[float(mujoco.mj_geomDistance(model,cfg.data,model.geom(g).id,model.geom('torso').id,1.0,np.zeros(6))) for g in ('upper_geom','fore_geom')]
print(json.dumps({'goal_error_m':err,'min_clearance_m':min(distances),'q':cfg.q.tolist(),'scope':'synthetic 2-link rig only'}))
assert err<.04 and min(distances) >= .01,(err,distances)
print('MINK_SMOKE_PASS')
