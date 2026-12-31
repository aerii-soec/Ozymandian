# 2026-12-31: Architecture validation revision

Revised the technical architecture plan and made M0 the immediate gate before full production. No Roblox scripts or game build were created.

## Architecture corrections
- Kept four players, lock-on, free build and the separate Ozymandian Expansion intact as confirmed decisions in [[Decision Log]].
- Reframed Roblox server authority as the preferred but unverified first experiment, with explicit client, server and shared-simulation responsibilities and a measurable server-validated fallback.
- Defined Input Action System types and per-player synchronization without treating `Direction3D` as camera forward. Added camera-ray conversion, aim/facing validation, freshness/rate checks and the unverified transport/replay boundary.
- Kept server mathematical melee hit detection as the preferred prototype while listing moving-target, arc, target bounds, obstruction, simultaneous attacks, interruption, duplicate prevention, authoritative confirmation, predicted effects and rollback requirements.
- Clarified client-side lock-on selection, target invalidation and streaming, boss aim points, mobile behavior and attack/dodge interaction.
- Specified prediction/correction behavior for animations, interruptions, stagger/dodge, predicted versus confirmed effects, remote players and stale track/state recovery.
- Added four-player telegraph, threat, cooperative Fracture, revive, simultaneous attack, latency and mobile coverage.

## M0 and task IDs
- Replaced the old M0 spikes with T-01 through T-07 in [[Task Breakdown]] and added aligned acceptance, fallback and test evidence gates in [[Roadmap]], [[Dependencies]], [[Testing Strategy]] and [[Risk Register]].
- Renumbered production tasks after inserting M0. The prior HUD and remote-router tasks were shifted to T-17 and T-20 here and are now T-18 and T-21 in [[Task Breakdown]]; [[2026-12-31 Audit Follow-up]] notes its older IDs.
- Added M0 greybox/test assets and aligned the mobile streaming plan with the streaming validation requirement.
- Added official Roblox sources and a list of assumptions still unverified in [[Technical Sources]].

## Changed documents
[[Decision Log]] · [[Combat]] · [[Damage and Weapons]] · [[Lock-on]] · [[Sessions]] · [[Aggro and Scaling]] · [[Roblox Architecture]] · [[Networking and Security]] · [[Dependencies]] · [[Roadmap]] · [[Task Breakdown]] · [[Testing Strategy]] · [[Risk Register]] · [[Technical Sources]] · [[Performance and Mobile]] · [[Asset List]] · [[Vertical Slice]] · [[2026-12-31 Audit Follow-up]]
