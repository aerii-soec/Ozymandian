# Usage: python3 roblox/tests/run.py   (needs the `luau` CLI on PATH, or set LUAU=/path/to/luau)
import glob,os,re,subprocess,sys,tempfile
here=os.path.dirname(os.path.abspath(__file__))
root=os.path.abspath(os.path.join(here,'..','..'))
names=["CombatConfig","CombatTypes","HitDetectionMath","CombatStateMachine","StateAttributes","M0Diagnostics","SweeperAI","ServerCombatResolver","AimSource"]
files={os.path.basename(f).split('.')[0]:f for f in glob.glob(root+'/roblox/src/**/*.luau',recursive=True)}
out=[open(here+'/mock.luau').read(),"local MODS={}; local CACHE={}\nlocal function M(n) if not CACHE[n] then CACHE[n]=MODS[n]() end return CACHE[n] end\n"]
for n in names:
    s=open(files[n]).read().replace('--!strict','')
    s=re.sub(r'require\([^)]*?\.(\w+)\)',r'M("\1")',s)
    s=re.sub(r'script(\.Parent)+[\w.]*','nil',s) if 'require' in s else s
    s=s.replace('export type','type')
    out.append(f'MODS["{n}"]=function()\n{s}\nend\n')
out.append(open(here+'/tests.luau').read())
bundle=os.path.join(tempfile.gettempdir(),'oz_bundle.luau')
open(bundle,'w').write('\n'.join(out))
r=subprocess.run([os.environ.get('LUAU','luau'),bundle],capture_output=True,text=True)
print(r.stdout+r.stderr,end='')
sys.exit(1 if r.returncode or 'FAIL' in r.stdout else 0)
