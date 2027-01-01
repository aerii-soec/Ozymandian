# Roadmap

> **Region 1 launch update (2027-01-02):** the [Region 1 launch specification](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) is the canonical implementation plan for `roblox-game/`. Historical M0/slice material below is retained for reference; conflicting class, world, progression, equipment, population, session and boss assumptions are superseded. No legacy code or data is deleted by this planning change.

Status: Proposed. No dates. **M0 is the immediate development priority.** Server authority is a preferred experiment, not a proven implementation. Do not start M1 production until M0 passes or the fallback is selected and its validation spike passes. Preserve the existing game identity and concepts in [[Vision and Pillars]] and [[Vertical Slice]].

| # | Milestone | Contents | Passes when |
|---|---|---|---|
| M0 | **Technical validation prototype (immediate — Awaiting manual test)** | T-01 authority foundation; T-02 combat simulation; T-03 server melee hit detection; T-04 lock-on/camera; T-05 animation synchronization; T-06 four-player Sweeper encounter; T-07 latency/mobile stress (`Implemented / Static review complete / Awaiting manual test`); conditional T-08 (`Not started`) | Every applicable M0 acceptance criterion below passes on a single validated architecture (`T-01`–`T-07` server authority or conditional `T-08` conventional fallback) and evidence is recorded. If server authority fails an architecture-related criterion after one documented correction pass, follow the fallback gate. |
| M1 | Four-player combat prototype | One arena: lock-on, attacks, stamina, block, Rebuke, dodge, Fracture, Sweeper, downed and revive, scaling | Four players on mixed devices play 10 minutes and want to fight again; no critical M0 issue regresses. |
| M2 | Death loop and progression | Obelisk, rest vote, Waterskin, Renown, Effigy, levels, maul, respec, saving | Progress survives rejoining; no duplication. |
| M3 | The Surveyor | Two phases, scaling, rewards | A tester can say why they died. |
| M4 | Sessions | Camp, parties, reserved servers, reconnect | A party of four travels and recovers from a disconnect. |
| M5 | Ankle Fields and Undercroft | Region, tide, Tally Guard, Jar Runner, journal | Testers find the boss without being told. |
| M6 | Polish and closed playtest | Art, sound, UI | Holds 30+ FPS on the reference phone. |

## M0 acceptance criteria
M0 is incomplete until the evidence demonstrates all applicable criteria below on the selected architecture (including security and performance). Rollback-specific clauses apply only to the server-authority path (`T-01`–`T-07`). If activated, `T-08` passes only when the conventional fallback satisfies every applicable M0 criterion below together with the `T-08` pass/fail criteria in [[Task Breakdown]]:

- Four players can fight simultaneously in the same encounter.
- Client manipulation cannot grant unauthorized displacement/movement, damage, or enemy state changes; the prototype exposes no client route that can grant rewards or persistent progression.
- Each attack hits each target at most once, including with re-entry, simultaneous attacks, rollback/resimulation (server-authority path only), and replayed or repeated requests (fallback path).
- Server melee detection works against moving targets, including four moving players and multiple NPCs.
- Attacks do not pass through the tested thin, thick and angled walls (and on the conditional `T-08` fallback, server-side movement/collision validation blocks wall clipping and range/obstruction bypasses while keeping legitimate movement, sprint, dodge, and knockback functional).
- Lock-on acquisition/switching and server-usable aim/facing work while moving and dodging; touch controls work.
- Attack, dodge and stagger animations remain understandable after correction; interruption and rollback/resimulation (server-authority path only) do not leave stuck state or duplicate hit effects.
- Enemy AI and attack telegraphs behave consistently for all four players; threat selection and cooperative Fracture breaks resolve once on the server.
- No critical combat or movement state becomes permanently stuck during encounter, correction, and stress tests (and on the conditional `T-08` fallback, invalid movement does not cause persistent desynchronization or stuck states).
- Essential combat actions are usable on mobile.
- Performance is measured and documented on PC and the reference phone, including server simulation cost and client frame rate under four-player load.
- Tests cover 100, 200 and 300 ms simulated latency with four simultaneous players. Record corrections, state divergence, telegraph agreement and any criterion that fails.

## M0 fallback gate
Separate M0 failures into two categories before activating `T-08` in [[Task Breakdown]].

### A. Architecture-related failures
These may trigger `T-08` (see [[Roblox Architecture]] and [[Networking and Security]]):
- Server/client simulation disagreement.
- Input synchronization failure.
- Rollback or resimulation failure.
- Unreliable authoritative melee resolution.
- Camera aim transport failure that cannot be corrected within the authority model.
- Critical server-authority performance limitations.

### B. Non-architecture failures
These require their own corrective work and must **not** automatically trigger `T-08`:
- Crowded mobile controls.
- Poor telegraph readability.
- Unsatisfactory combat feel.
- Incorrect weapon balance.
- Poor animation presentation.
- General performance problems unrelated to server authority.

### Decision process
1. Identify and reproduce the failure.
2. Determine whether it is architecture-related (Category A) or non-architecture (Category B).
3. Attempt and document one reasonable correction within the current model.
4. If the architecture-related failure remains after that documented correction, activate `T-08`.
5. Compare both architectures under equivalent test conditions (same Studio/place fixture, four players, 100/200/300 ms latency, reference phone and measurements).
6. Select the architecture that passes all applicable M0 combat, security and performance criteria (and, if `T-08` was activated, all `T-08` pass/fail criteria in [[Task Breakdown]]), and record the reproduced failure, correction attempt, comparison and decision in [[Decision Log]].

Do not assume the conventional architecture is automatically better, and do not select an architecture based on feel or preference alone.

## Cut order if scope slips
Journal, then optional ridge reward, then maul, then Jar Runner. Cutting a Confirmed concept needs your approval.

## After the slice
Cistern City, rites and INT, echo ally, more weapons. Ozymandian Expansion remains a separate project with independent progression and content (C4). See [[Exploration and Regions]].

## Related
[[Vertical Slice]] · [[Task Breakdown]] · [[Dependencies]] · [[Testing Strategy]] · [[Risk Register]]
