#!/usr/bin/env python3
"""Run the offline suite, then build both place files from the same source with Rojo.

Usage: python3 roblox/build.py   (needs `luau` and `rojo` on PATH)
"""
import os
import re
import subprocess
import sys

here = os.path.dirname(os.path.abspath(__file__))
build = os.path.join(here, '..', 'build')

subprocess.run([sys.executable, os.path.join(here, 'tests', 'run.py')], check=True)
for name in ('Ozymandian_M0.rbxlx', 'Ozymandian_M0.rbxl'):
    subprocess.run(['rojo', 'build', os.path.join(here, 'default.project.json'),
                    '-o', os.path.join(build, name)], check=True)

# Values as they appear in the currently committed XML
with open(os.path.join(build, 'Ozymandian_M0.rbxlx'), encoding='utf-8') as f:
    xml = f.read()
bad = []
for prop, value in (('AuthorityMode', '0'), ('UseFixedSimulation', '2'),
                    ('NextGenerationReplication', '2'),
                    ('PlayerScriptsUseInputActionSystem', '2')):
    if not re.search(rf'<token name="{prop}">{value}</token>', xml):
        bad.append(prop)
if bad:
    sys.exit(f'BUILD REJECTED: XML lost or changed {bad}. Do not ship either file.')
print('Built both files; XML settings preserved. Check the same values on the .rbxl in Studio.')
