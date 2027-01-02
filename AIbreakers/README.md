# AIbreakers Animation Engine — initial executable release
Windows: extract ZIP, run `powershell -ExecutionPolicy RemoteSigned -File .\install.ps1` from the extracted folder. Requires Blender and Python 3 for engine/tests. Restart agents. Installer copies named skill directories into user skill locations; existing same-name files may be overwritten.

## Commands
Run `python -m unittest discover -s tests` from the package root.
Run `blender -b -P engine/blender_tool.py -- inspect model.glb rig.json` to inspect an armature. Use the actual Blender executable path if not on PATH.
Run `blender -b -P engine/blender_tool.py -- animate model.glb result.blend --motion motion.json` to apply local quaternion tracks. JSON format: duration in seconds, tracks keyed by exact bone name, each key containing time and rotation in WXYZ order; optional markers with name/time. Generate axial motion using `engine/motion.py` function axial with explicit bone names. Export FBX from Blender manually, import and publish in Studio manually. Blender timeline markers do not automatically become Roblox animation events: recreate them in Studio. MarkerEffects.lua binds callbacks to published animation markers; damage must remain server authoritative.

## Scope and limitations
13 skills are installed. Executable features: armature inspection, axial wave generation, quaternion track validation and Blender keyframe insertion; Roblox marker binding module. Auto-rigging, IK, retargeting, cinematic camera authoring, VFX creation and FBX export are documented workflows, not implemented automation. No Studio MCP server included. Universal rig compatibility and visual quality are not verified. Blender, Windows installer and Studio require local testing. No proprietary RoAutomation source was used or inspected. This is an initial release, not feature parity.

## References (public documentation entry points, not verified in this session)
- https://docs.blender.org/api/current/
- https://create.roblox.com/docs/animation
- https://agentskills.io/
- https://roautomation.dev/
