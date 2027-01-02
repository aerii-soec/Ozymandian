import bpy, sys, json, argparse
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from motion import validate
p=argparse.ArgumentParser(); p.add_argument('mode',choices=['inspect','animate']); p.add_argument('source'); p.add_argument('output'); p.add_argument('--motion'); p.add_argument('--rig'); p.add_argument('--fps',type=int,default=30)
a=p.parse_args(sys.argv[sys.argv.index('--')+1:])
bpy.ops.wm.read_factory_settings(use_empty=True)
if a.source.lower().endswith('.blend'): bpy.ops.wm.open_mainfile(filepath=a.source)
elif a.source.lower().endswith('.fbx'): bpy.ops.import_scene.fbx(filepath=a.source)
else: bpy.ops.import_scene.gltf(filepath=a.source)
rigs=[o for o in bpy.context.scene.objects if o.type=='ARMATURE']
if a.mode=='inspect':
    Path(a.output).write_text(json.dumps([{'name':r.name,'bones':[{'name':b.name,'parent':b.parent.name if b.parent else None,'head':list(b.head_local),'tail':list(b.tail_local)} for b in r.data.bones]} for r in rigs],indent=2)); sys.exit(0)
rig=next((r for r in rigs if r.name==a.rig),None) if a.rig else (rigs[0] if len(rigs)==1 else None)
if rig is None: raise ValueError('select a unique armature with --rig')
s=validate(json.loads(Path(a.motion).read_text())); rig.animation_data_clear()
scene=bpy.context.scene; scene.render.fps=a.fps; scene.frame_start=1; scene.frame_end=round(s['duration']*a.fps)+1
for name,keys in s['tracks'].items():
    b=rig.pose.bones[name]; b.rotation_mode='QUATERNION'
    for k in keys:
        b.rotation_quaternion=k['rotation']; b.keyframe_insert(data_path='rotation_quaternion',frame=1+k['time']*a.fps)
for m in s.get('markers',[]): scene.timeline_markers.new(m['name'],frame=1+round(m['time']*a.fps))
bpy.ops.wm.save_as_mainfile(filepath=str(Path(a.output).resolve()))
