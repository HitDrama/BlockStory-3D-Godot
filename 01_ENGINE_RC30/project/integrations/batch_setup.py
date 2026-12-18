"""Independent optional backends. Runs on customer's Windows; no global installs."""
import argparse, json, os, subprocess, sys, urllib.request, zipfile, shutil, hashlib, pathlib, time, traceback, struct
P=pathlib.Path
p=argparse.ArgumentParser(); p.add_argument('--engine',required=True); p.add_argument('--report',required=True); p.add_argument('--godot',required=True); a=p.parse_args()
engine=P(a.engine); report=P(a.report); project=engine/'project'; scripts=project/'integrations'; deps=engine/'integrations'; deps.mkdir(exist_ok=True); report.mkdir(exist_ok=True)
results={}
if not ((3,10)<=sys.version_info[:2]<=(3,12) and struct.calcsize('P')==8):
    results={name:{'status':'SKIP','reason':'requires existing Python 3.10–3.12 x64'} for name in ('fcl','mink','jolt','blender')}
    for dst in (report/'integration_status.json',deps/'integration_status.json'):dst.write_text(json.dumps(results,indent=2),encoding='utf-8')
    sys.exit(0)
(deps/'integration_status.json').write_text('{}',encoding='utf-8')
def run(name,cmd,timeout=120,marker=None):
    log=report/(name+'.txt')
    with log.open('w',encoding='utf-8') as f:
        f.write('COMMAND '+repr([str(x) for x in cmd])+'\n');f.flush()
        try:
            r=subprocess.run([str(x) for x in cmd],stdout=f,stderr=subprocess.STDOUT,timeout=timeout,check=False)
        except subprocess.TimeoutExpired: raise RuntimeError('TIMEOUT '+name)
    txt=log.read_text(encoding='utf-8',errors='replace')
    if r.returncode or (marker and marker not in txt): raise RuntimeError(f'{name} exit={r.returncode} marker={marker}; see log')
    return txt

def py_module(name,requirements,script,marker):
    v=deps/name; exe=v/'Scripts'/'python.exe'
    prior=engine.parent/'engine-v1.0-rc17x'/'integrations'/name/'Scripts'/'python.exe'
    if not exe.exists() and prior.exists():
        try:
            run(name+'_reused_probe',[prior,script]+(['--selftest'] if name=='fcl' else []),marker=marker)
            run(name+'_versions',[prior,'-m','pip','freeze'])
            return {'status':'PASS','python':str(prior),'requirements':requirements,'scope':'FCL production proxy audit' if name=='fcl' else 'synthetic IK probe only','reused':True}
        except Exception:
            pass
    if not exe.exists():run(name+'_venv',[sys.executable,'-m','venv',v])
    # Reuse only if actual smoke succeeds; repair a failed module in isolation.
    try: run(name+'_probe',[exe,script]+(['--selftest'] if name=='fcl' else []),marker=marker)
    except Exception:
        run(name+'_install',[exe,'-m','pip','--disable-pip-version-check','install','--only-binary=:all:','--index-url','https://pypi.org/simple','--timeout','20','--retries','1',*requirements],timeout=240)
        run(name+'_probe',[exe,script]+(['--selftest'] if name=='fcl' else []),marker=marker)
    run(name+'_versions',[exe,'-m','pip','freeze'])
    return {'status':'PASS','python':str(exe),'requirements':requirements,'scope':'FCL production proxy audit' if name=='fcl' else 'synthetic IK probe only'}

def jolt():
    target=deps/'jolt_probe'; target.mkdir(exist_ok=True)
    archive=deps/'jolt_0.14.0.zip'
    url='https://api.github.com/repos/godot-jolt/godot-jolt/releases/tags/0.14.0-stable'
    if not archive.exists():
        req=urllib.request.Request(url,headers={'User-Agent':'BlockStory-Integration-QA','Accept':'application/vnd.github+json'})
        with urllib.request.urlopen(req,timeout=25) as r: rel=json.load(r)
        candidates=[x for x in rel['assets'] if x['name'].lower().endswith('.zip') and 'godot-jolt' in x['name'].lower()]
        if len(candidates)!=1:raise RuntimeError('Release ZIP not uniquely resolved: '+repr([x['name'] for x in candidates]))
        asset=candidates[0]; download=asset['browser_download_url']
        if not download.startswith('https://github.com/godot-jolt/godot-jolt/releases/download/0.14.0-stable/'):raise RuntimeError('unexpected download URL')
        with urllib.request.urlopen(download,timeout=45) as r, archive.with_suffix('.part').open('wb') as f: shutil.copyfileobj(r,f)
        tmp=archive.with_suffix('.part'); digest=hashlib.sha256(tmp.read_bytes()).hexdigest()
        if asset.get('digest') and asset['digest']!='sha256:'+digest:raise RuntimeError('upstream digest mismatch')
        if tmp.stat().st_size!=asset['size']:raise RuntimeError('size mismatch')
        tmp.replace(archive)
    with zipfile.ZipFile(archive) as z:
        if z.testzip():raise RuntimeError('ZIP CRC failure')
        names=z.namelist(); manifests=[n for n in names if n.endswith('.gdextension') and '/addons/' in '/'+n]
        if len(manifests)!=1:raise RuntimeError('expected one .gdextension')
        prefix=manifests[0].split('addons/',1)[0]
        for n in names:
            if not n.startswith(prefix+'addons/') or n.endswith('/'):continue
            rel=P(n[len(prefix):]); dest=(target/rel).resolve()
            if not dest.is_relative_to(target.resolve()):raise RuntimeError('unsafe ZIP path')
            dest.parent.mkdir(parents=True,exist_ok=True); dest.write_bytes(z.read(n))
    (target/'project.godot').write_text('config_version=5\n[application]\nconfig/name="BlockStory Jolt Probe"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n',encoding='utf-8')
    shutil.copyfile(scripts/'jolt_probe.gd.txt',target/'probe.gd')
    run('jolt_import',[a.godot,'--headless','--path',target,'--import'],timeout=120)
    run('jolt_probe',[a.godot,'--headless','--path',target,'--script','res://probe.gd'],marker='JOLT_EXTENSION_LOAD_PASS')
    return {'status':'PASS','version':'0.14.0-stable','sha256':hashlib.sha256(archive.read_bytes()).hexdigest(),'scope':'isolated GDExtension load only, production physics unchanged'}

def blender():
    exe=shutil.which('blender')
    if not exe:
        roots=[P(os.environ.get('ProgramFiles',r'C:\Program Files'))/'Blender Foundation']
        candidates=[x for r in roots if r.exists() for x in r.glob('Blender*/blender.exe')]; exe=str(sorted(candidates)[-1]) if candidates else None
    if not exe:return {'status':'SKIP','reason':'Blender not installed or detected'}
    run('blender_probe',[exe,'--background','--factory-startup','--python-exit-code','1','--python',scripts/'blender_bvh_probe.py'],marker='BLENDER_BVH_SMOKE_PASS')
    return {'status':'PASS','scope':'BVH overlap smoke only; no Blender addon copied'}
for name,fn in [('fcl',lambda:py_module('fcl',['python-fcl==0.7.0.11','numpy==1.26.4'],scripts/'fcl_audit.py','FCL_SMOKE_PASS')),('mink',lambda:py_module('mink',['mink==0.0.13','mujoco==3.3.7','daqp'],scripts/'mink_probe.py','MINK_SMOKE_PASS')),('jolt',lambda:{'status':'DEFERRED','reason':'RC17X download HTTP 403; not required by motion engine; no repeated download'}),('blender',blender)]:
    print('MODULE '+name,flush=True)
    try:results[name]=fn()
    except Exception as e:results[name]={'status':'FAIL','reason':str(e)}; (report/(name+'_exception.txt')).write_text(traceback.format_exc(),encoding='utf-8')
    (report/'integration_status.json').write_text(json.dumps(results,indent=2),encoding='utf-8')
    print(name,results[name]['status'],flush=True)
# Only expose FCL as production audit backend if its smoke passed in this run.
(deps/'integration_status.json').write_text(json.dumps(results,indent=2),encoding='utf-8')
print('BATCH_COMPLETE',flush=True)
