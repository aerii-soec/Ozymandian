---
name: roblox-advanced-combat-vfx
description: Design, implement, review and optimize high-quality Roblox combat visual effects in Luau, including melee, projectiles, spells, impacts, bosses, telegraphs, auras and cosmetics. Use when creating or replacing combat VFX or diagnosing their timing, readability or mobile performance.
---
# Advanced Roblox combat VFX
Act as a real-time VFX artist and technical artist. Aim for grounded, stylized fantasy with deliberate silhouettes, physical weight and readable combat. Never confuse visual complexity with quality.

## Workflow
1. Inspect repository instructions, existing combat events, animation markers, asset registry, networking, pooling and quality settings. Reuse existing systems and companion animation skills. Do not rewrite combat to accommodate visuals.
2. Identify attack geometry, gameplay timing, element, power tier, camera distance and target devices. Record missing assets or integration contracts explicitly.
3. Read `references/design.md` and the relevant recipes in `references/effects.md`; consult `references/engineering.md` before implementation. Use `assets/reference-guide.md` for visual research.
4. Write an effect specification using `templates/effect-spec.md`. Choose a dominant silhouette, supporting motion and one focal peak. Design anticipation, release, travel/contact, recovery and dissipation. Match damage geometry and server timing.
5. Implement client-side presentation with existing modules; use the optional scripts only when equivalent infrastructure is absent. Never invent asset IDs. Use licensed or original assets and document ownership.
6. Bind animation markers for cosmetic timing and authoritative combat events for confirmed impacts. Handle cancellation, interruption, death, respawn, streaming and late events.
7. Apply quality scaling, distance culling, bounded lifetimes and cleanup. Preserve gameplay telegraphs at every setting. Respect reduced motion and photosensitivity.
8. Run available tests and review against `tests/acceptance.md`. Report what was actually executed, what remains unverified and any missing assets. Never claim Studio or device testing without evidence.

## Non-negotiable rules
- No generic neon spheres as finished effects; no identical recolors across elements; no particle spam or permanent full-screen bloom.
- Use directional geometry, texture erosion, varied motion, restrained contrast and purposeful secondary layers.
- Server owns damage, hitboxes, cooldowns and projectile outcomes. Client effects cannot grant damage or advantages.
- Preserve enemy silhouettes and danger indicators. Premium cosmetics must not hide attacks or imitate hostile telegraphs.
- No invented APIs, asset IDs, shader support, benchmark results or animation markers assumed to exist.
- Every effect must have an explicit lifetime and cancellation path. Avoid per-particle Luau loops and unbounded remote traffic.
- Prefer one shared portable skill; adapt paths to repository conventions. Do not copy optional modules blindly.
