# Roadmap

Status: Proposed. No dates. **M0 is the immediate development priority.** Server authority is a preferred experiment, not a proven implementation. Do not start M1 production until M0 passes or the fallback is selected and its validation spike passes. Preserve the existing game identity and concepts in [[Vision and Pillars]] and [[Vertical Slice]].

| # | Milestone | Contents | Passes when |
|---|---|---|---|
| M0 | **Technical validation prototype (immediate)** | T-01 authority foundation; T-02 combat simulation; T-03 server melee hit detection; T-04 lock-on/camera; T-05 animation synchronization; T-06 four-player Sweeper encounter; T-07 latency/mobile stress | Every M0 acceptance criterion below passes and evidence is recorded. If not, follow the measurable fallback gate. |
| M1 | Four-player combat prototype | One arena: lock-on, attacks, stamina, block, Rebuke, dodge, Fracture, Sweeper, downed and revive, scaling | Four players on mixed devices play 10 minutes and want to fight again; no critical M0 issue regresses. |
| M2 | Death loop and progression | Obelisk, rest vote, Waterskin, Renown, Effigy, levels, maul, respec, saving | Progress survives rejoining; no duplication. |
| M3 | The Surveyor | Two phases, scaling, rewards | A tester can say why they died. |
| M4 | Sessions | Camp, parties, reserved servers, reconnect | A party of four travels and recovers from a disconnect. |
| M5 | Ankle Fields and Undercroft | Region, tide, Tally Guard, Jar Runner, journal | Testers find the boss without being told. |
| M6 | Polish and closed playtest | Art, sound, UI | Holds 30+ FPS on the reference phone. |

## M0 acceptance criteria
M0 is incomplete until the evidence demonstrates all of these:

- Four players can fight simultaneously in the same encounter.
- Client manipulation cannot grant damage or change enemy state; the prototype exposes no client route that can grant rewards or persistent progression.
- Each attack hits each target at most once, including with rollback, re-entry and simultaneous attacks.
- Server melee detection works against moving targets, including four moving players and multiple NPCs.
- Attacks do not pass through the tested thin, thick and angled walls.
- Lock-on acquisition/switching and server-usable aim/facing work while moving and dodging; touch controls work.
- Attack, dodge and stagger animations remain understandable after correction; interruption and rollback/resimulation (on the server-authority path) do not leave stuck state or duplicate hit effects.
- Enemy AI and attack telegraphs behave consistently for all four players; threat selection and cooperative Fracture breaks resolve once on the server.
- No critical combat state becomes permanently stuck during encounter and stress tests.
- Essential combat actions are usable on mobile.
- Performance is measured and documented on PC and the reference phone, including server simulation cost and client frame rate under four-player load.
- Tests cover 100, 200 and 300 ms simulated latency with four simultaneous players. Record corrections, state divergence, telegraph agreement and any criterion that fails.

## M0 fallback gate
If server authority fails any criterion after one documented correction pass, build/measure the conventional server-validated spike in [[Roblox Architecture]] and [[Networking and Security]]. Choose the fallback when it passes the combat/security criteria that the authority attempt failed and does not create a new critical failure at the same latency/player/device conditions. Document the reproduced failure, attempted correction, fallback comparison and resulting decision in [[Decision Log]]. Do not select an architecture based on feel or preference alone.

## Cut order if scope slips
Journal, then optional ridge reward, then maul, then Jar Runner. Cutting a Confirmed concept needs your approval.

## After the slice
Cistern City, rites and INT, echo ally, more weapons. Ozymandian Expansion remains a separate project with independent progression and content (C4). See [[Exploration and Regions]].

## Related
[[Vertical Slice]] · [[Task Breakdown]] · [[Dependencies]] · [[Testing Strategy]] · [[Risk Register]]
