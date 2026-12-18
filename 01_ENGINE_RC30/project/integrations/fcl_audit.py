"""FCL narrow-phase audit of BlockStory proxy OBBs. Not a mesh or solver certificate."""
import argparse, json, math, time
from pathlib import Path

def audit(trace, out):
    import fcl
    import numpy as np
    start = time.monotonic()
    summary = {"status":"PASS_EXECUTION", "scope":"sampled proxy OBBs, not exact mesh; contacts require review", "frames":0,"pairs":0,"findings":{},"truncated":False,"unsupported_glb_actors":[],"excluded_adjacent_joint_pairs":0}
    for line in Path(trace).open(encoding='utf-8'):
        if time.monotonic()-start > 90:
            summary.update(status='PARTIAL_TIMEOUT',truncated=True); break
        row=json.loads(line); boxes=row['boxes']; objects=[]
        summary['unsupported_glb_actors']=sorted(set(summary['unsupported_glb_actors']) | set(row.get('unsupported_glb_actors',[])))
        for b in boxes:
            rot=np.asarray(b['axes'],dtype=float).T
            # box orientation is symmetric under axis sign flip; correct mirrored basis
            if np.linalg.det(rot)<0: rot[:,2]*=-1
            size=np.maximum(np.asarray(b['half'],dtype=float)*2,0.0001)
            objects.append(fcl.CollisionObject(fcl.Box(*size),fcl.Transform(rot,np.asarray(b['center'],dtype=float))))
        summary['frames']+=1
        for i,a in enumerate(boxes):
            for j in range(i+1,len(boxes)):
                b=boxes[j]; ac,bc=a['category'],b['category']
                if ac==bc=='world': continue
                if ac==bc=='prop': continue  # intentional containment/support not modeled
                if ac==bc=='actor' and a['owner']==b['owner']:
                    # Torso/thigh share the hip joint in this pivot rig. Do not treat that pair as external penetration.
                    if {a['part'],b['part']}=={'torso','leg'} and (':Thigh' in a['id'] or ':Thigh' in b['id']):
                        summary['excluded_adjacent_joint_pairs']+=1; continue
                    if not ({a['part'],b['part']} & {'torso','head'} and {a['part'],b['part']} & {'arm','hand','leg'}): continue
                if {ac,bc}=={'actor','prop'}:
                    actor,p=(a,b) if ac=='actor' else (b,a)
                    if p.get('holder')==actor['owner'] and actor['part'] in ('arm','hand'): continue
                    if p.get('holder')=='': continue # static prop covered by world obstacles where registered
                if {ac,bc}=={'prop','world'}:
                    prop,world=(a,b) if ac=='prop' else (b,a)
                    if not prop.get('holder') or world['owner']=='prop:'+prop['owner']: continue
                # broadphase bounding sphere to reduce native calls
                if math.dist(a['center'],b['center'])>math.sqrt(sum(x*x for x in a['half']))+math.sqrt(sum(x*x for x in b['half'])): continue
                summary['pairs']+=1
                req=fcl.CollisionRequest(num_max_contacts=4,enable_contact=True)
                res=fcl.CollisionResult(); fcl.collide(objects[i],objects[j],req,res)
                depth=max((abs(float(c.penetration_depth)) for c in res.contacts),default=0.0)
                if depth<0.025: continue
                key=' | '.join((row['scene'],a['id'],b['id']))
                if key not in summary['findings']:
                    if len(summary['findings'])>=500: summary['truncated']=True; continue
                    summary['findings'][key]={'first_s':row['t'],'last_s':row['t'],'samples':0,'max_proxy_depth_m':0.0}
                v=summary['findings'][key]; v['last_s']=row['t']; v['samples']+=1; v['max_proxy_depth_m']=max(v['max_proxy_depth_m'],depth)
        if summary['frames']>=1200: summary['truncated']=True; break
    if not summary['frames']: summary['status']='NO_NEW_SAMPLES'
    summary['geometry_status']='REVIEW_CANDIDATES' if summary['findings'] else 'NO_CANDIDATES_IN_SAMPLES'
    summary['elapsed_s']=round(time.monotonic()-start,3)
    Path(out).write_text(json.dumps(summary,indent=2),encoding='utf-8')
    return summary

def selftest():
    import fcl, numpy as np
    a=fcl.CollisionObject(fcl.Box(1,1,1))
    for x,expected in [(0.3,True),(1.2,False)]:
        b=fcl.CollisionObject(fcl.Box(1,1,1),fcl.Transform(np.array([x,0.,0.])))
        result=fcl.CollisionResult(); hit=fcl.collide(a,b,fcl.CollisionRequest(enable_contact=True),result)
        assert bool(hit)==expected,(x,hit)
    # End-to-end trace smoke: one forbidden proxy overlap, one clear pair.
    import tempfile
    with tempfile.TemporaryDirectory() as td:
        td=Path(td); trace=td/'trace.jsonl'; out=td/'audit.json'
        def box(id,cat,owner,part,x):
            return dict(id=id,category=cat,owner=owner,part=part,center=[x,0,0],half=[.5,.5,.5],axes=[[1,0,0],[0,1,0],[0,0,1]])
        trace.write_text(json.dumps(dict(t=0,scene='smoke',boxes=[box('torso','actor','a','torso',0),box('hand','actor','a','hand',.3),box('wall','world','wall','obstacle',3)]))+'\n',encoding='utf-8')
        result=audit(trace,out); assert result['frames']==1 and len(result['findings'])==1,result
    print('FCL_SMOKE_PASS')
if __name__=='__main__':
    p=argparse.ArgumentParser(); p.add_argument('--selftest',action='store_true'); p.add_argument('--trace'); p.add_argument('--out'); a=p.parse_args()
    if a.selftest:selftest()
    else: audit(a.trace,a.out)
