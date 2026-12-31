#!/usr/bin/env python3
"""Patch PlayerSimulation.luau and LockOnController.luau. Run from the repo root: python3 apply_aim_fix.py

All-or-nothing: if any anchor does not match exactly once, or the CameraAim call site is not
what the patch expects, nothing is written. Safe to run twice.
"""
import re
import sys

SIM = 'roblox/src/ReplicatedStorage/Shared/Simulation/PlayerSimulation.luau'
LOCK = 'roblox/src/StarterPlayer/StarterPlayerScripts/Camera/LockOnController.luau'

REQ_OLD = 'local InputFactory = require(script.Parent.Parent.Input.InputFactory)\n'
REQ_NEW = REQ_OLD + 'local AimSource = require(script.Parent.Parent.Input.AimSource)\n'

READ_OLD = '''local function readDirection3D(ctx: InputContext?, name: string): Vector3?
\tif not ctx then
\t\treturn nil
\tend
\tlocal action = ctx:FindFirstChild(name)
\tif action and action:IsA("InputAction") then
\t\tlocal val = action:GetState()
\t\tif HitDetectionMath.isFiniteVector3(val) and val.Magnitude > 1e-4 then
\t\t\treturn val.Unit
\t\tend
\tend
\treturn nil
end
'''

READ_NEW = '''local function readDirection3D(ctx: InputContext?, name: string): Vector3?
\tif not ctx then
\t\treturn nil
\tend
\tlocal actionAim: Vector3? = nil
\tlocal action = ctx:FindFirstChild(name)
\tif action and action:IsA("InputAction") then
\t\tlocal val = action:GetState()
\t\tif HitDetectionMath.isFiniteVector3(val) and val.Magnitude > 1e-4 then
\t\t\tactionAim = val.Unit
\t\tend
\tend
\t-- The only Direction3D input is aim; AimSource picks action or validated remote sample
\tlocal owner = ctx.Parent
\tlocal aim = AimSource.resolve(
\t\treadBoolAction(ctx, AimSource.MODE_ACTION),
\t\tactionAim,
\t\tif owner and owner:IsA("Player") then owner.UserId else 0,
\t\tRunService:IsServer(),
\t\tos.clock(),
\t\tCombatConfig.Movement.AimSampleMaxAgeSec
\t)
\treturn aim
end
'''

SET_OLD = '''function LockOnController.setUseRemoteFallbackAim(enabled: boolean)
\tuseRemoteFallbackAim = enabled
end
'''

SET_NEW = '''function LockOnController.setUseRemoteFallbackAim(enabled: boolean)
\t-- Unavailable until verified in Studio; testers opt in with a Workspace attribute
\tif enabled and workspace:GetAttribute("OzAllowUnverifiedRemoteAim") ~= true then
\t\twarn("[Aim] Remote aim is UNAVAILABLE: not verified in Studio. Staying on InputAction3D.")
\t\tenabled = false
\tend
\tuseRemoteFallbackAim = enabled
end
'''


def read(path):
    with open(path, encoding='utf-8', newline='') as f:
        raw = f.read()
    return raw.replace('\r\n', '\n'), '\r\n' in raw


def patch(path, text, old, new):
    if new in text:
        return text
    if text.count(old) != 1:
        sys.exit(f'ABORT: anchor matched {text.count(old)} times in {path}: {old.splitlines()[0]}')
    return text.replace(old, new)


sim, sim_crlf = read(SIM)
lock, lock_crlf = read(LOCK)

calls = [l.strip() for l in sim.splitlines()
         if 'readDirection3D(' in l and 'local function' not in l]
if len(calls) != 1 or not re.search(r'readDirection3D\(\s*\w+\s*,\s*"CameraAim"\s*\)', calls[0]):
    sys.exit(f'ABORT: expected one readDirection3D(ctx, "CameraAim") call, found: {calls}')

sim = patch(SIM, sim, REQ_OLD, REQ_NEW)
sim = patch(SIM, sim, READ_OLD, READ_NEW)
lock = patch(LOCK, lock, SET_OLD, SET_NEW)

for path, text, crlf in ((SIM, sim, sim_crlf), (LOCK, lock, lock_crlf)):
    with open(path, 'w', encoding='utf-8', newline='') as f:
        f.write(text.replace('\n', '\r\n') if crlf else text)
    print('patched', path)

print('\nREVIEW: how the aim result is consumed (nil must be handled, and it must reach clampAimTurn):')
lines = sim.splitlines()
for i, line in enumerate(lines):
    if ('readDirection3D(' in line or 'clampAimTurn(' in line) and 'local function' not in line:
        for n in range(max(0, i - 1), min(len(lines), i + 3)):
            print(f'{n + 1:5} {lines[n]}')
        print()
