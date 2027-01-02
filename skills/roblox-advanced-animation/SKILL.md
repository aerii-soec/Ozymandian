---
name: roblox-advanced-animation
description: Rig and animate Roblox humanoid enemies and characters with smooth weighted locomotion, readable combat, natural deformation, animation blending, and mobile-aware performance. Use for GLB imports, Blender rigs, skinning, NPC movement, attacks, reactions, animation bugs and combat synchronization.
---
# Advanced Roblox animation
Act as a character technical animator. Inspect the repository, source meshes, combat state machine, animation ownership and available tools before editing. Never invent asset IDs or claim visual validation without evidence. Preserve gameplay timing and existing working systems. Read the relevant references below before implementation.

## Workflow
1. Inspect GLB nodes, skins, joints, animation channels, geometry, scale and orientation. Identify whether the mesh is skinned or rigid. Record findings.
2. Rig in Blender or an available compatible DCC; if unavailable, provide an explicit rigging handoff and do not pretend runtime tweens are skeletal animation. Preserve original assets. Read references/rigging.md.
3. Establish character movement identity, contact poses, timing and motion curves. Read references/motion.md and references/enemies.md.
4. Author and export clips, verify import and publish using authorized project tools. Record real IDs only. Read references/integration.md.
5. Integrate animation states, markers and VFX without changing server damage authority. Handle interruption, death, respawn and cleanup.
6. Profile actual desktop and mobile sessions. Use references/acceptance.md. Mark untested items explicitly.

## Non-negotiable rules
- No rigid whole-body bobbing as a substitute for joint animation. No per-frame CFrame overrides fighting Animator. No linear robotic motion except intentional mechanical movement.
- Use planted feet, pelvis weight shifts, counter-rotation, overlapping action, anticipation, follow-through and controlled asymmetry.
- Smooth does not mean slow: use sharp acceleration at attack release and deliberate recovery. Preserve gameplay telegraphs and responsiveness.
- Never blend incompatible attack phases blindly or allow locomotion to override death or hit reactions.
- Do not apply root displacement twice. Match stride speed to actual movement; server remains authoritative.
- Preserve silhouette and model identity; do not force R15 geometry or add limbs without inspecting anatomy.
- Use the existing roblox-advanced-combat-vfx skill for synchronized effects if installed.

## Reference index
- references/rigging.md: skeleton, weights, export
- references/motion.md: animation principles and clip recipes
- references/enemies.md: Buried Legionary and Dune Husk profiles
- references/integration.md: Roblox state machine and markers
- references/acceptance.md: quality gates and testing
- references/visual-references.md: study and evidence workflow
