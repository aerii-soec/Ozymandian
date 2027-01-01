# M0 Manual Validation Report Template

Copy this into `11- Changelog/YYYY-MM-DD M0 Manual Validation Report.md`, then fill it in. Do not fill the template itself. Steps and evidence rules: [[M0 Manual Validation Checklist]]. Criteria: [[Roadmap]]. Use **PASS / FAIL / UNVERIFIED**; leave UNVERIFIED when in doubt.

---

# YYYY-MM-DD: M0 Manual Validation Report

Tester:
Dates run:
Evidence folder:

## 1. Environment
| Item | Value |
|---|---|
| Roblox Studio version (File → About) | |
| Studio OS | |
| Commit (`git rev-parse --short HEAD`), and any uncommitted changes | |
| Place file used | |
| Place file SHA-256 | |
| Published place ID / version (phone run) | |
| Beta features enabled | |

### Workspace property values (Properties panel, not assumed)
| Property | Expected | Observed |
|---|---|---|
| `AuthorityMode` | Server | |
| `NextGenerationReplication` | Enabled | |
| `PlayerScriptsUseInputActionSystem` | Enabled | |
| `SignalBehavior` | Deferred | |
| `UseFixedSimulation` | Enabled | |
| `StreamingEnabled` | true | |
| `StreamingMinRadius` / `StreamingTargetRadius` | record | |
| `OzAllowUnverifiedRemoteAim` | unset (true only for S08 comparison) | |

### Boot
| Check | Observed |
|---|---|
| Red errors in Output (paste) | |
| Server unit tests | /7 |
| `mispredictionCount` available? (K1) | yes / unavailable |
| `rollbackCount` available? | yes / unavailable |
| `raycastInSim` tested / ok | |

## 2. Players and devices
| Seat | Account | Device | OS | Input | Specs |
|---|---|---|---|---|---|
| P1 | | PC | | keyboard + mouse | CPU / GPU / RAM: |
| P2 | | | | | |
| P3 | | | | | |
| P4 | | | | | |
| Gamepad | | model: | | gamepad | |
| Reference phone | | model: | version: | touch | Roblox app version: |

## 3. Latency setup
Method: Network Simulator / Studio Settings → Network (circle one). Interpretation: added round-trip / one-way.

| Profile | Run label | Inbound ms | Outbound ms | Jitter ms | Loss % | `IncomingReplicationLag` | Observed `ping_ms` P1 to P4 | Players |
|---|---|---|---|---|---|---|---|---|
| L0 | | 0 | 0 | 0 | 0 | 0 | | |
| L100 | | 50 | 50 | 0 | 0 | 0 | | |
| L200 | | 100 | 100 | 0 | 0 | 0 | | |
| L300 | | 150 | 150 | 0 | 0 | 0 | | |

`[NET]` lines from each client window:
```text
```

## 4. Results by task
| Task | Scenarios | Result | Evidence files | Notes |
|---|---|---|---|---|
| T-01 Authority foundation | S01, S02 | UNVERIFIED | | |
| T-02 Combat simulation | S03, S04 | UNVERIFIED | | |
| T-03 Melee hit detection | S05, S06, S07 | UNVERIFIED | | |
| T-04 Lock-on and camera | S08 | UNVERIFIED | | |
| T-05 Animation synchronization | S09 | UNVERIFIED | | |
| T-06 Four-player encounter | S10 | UNVERIFIED | | |
| T-07 Stress, security, mobile | S11 to S16 | UNVERIFIED | | |

## 5. Results by acceptance criterion
| ID | Checklist row | Arch. | Result | Evidence files | Notes |
|---|---|---|---|---|---|
| C01 | [[M0 Manual Validation Checklist#C01]] | SA | UNVERIFIED | | |
| C02 | [[M0 Manual Validation Checklist#C02]] | SA | UNVERIFIED | | |
| C03 | [[M0 Manual Validation Checklist#C03]] | SA | UNVERIFIED | | |
| C04 | [[M0 Manual Validation Checklist#C04]] | SA | UNVERIFIED | | |
| C05 | [[M0 Manual Validation Checklist#C05]] | SA | UNVERIFIED | | |
| C06 | [[M0 Manual Validation Checklist#C06]] | SA | UNVERIFIED | | |
| C07 | [[M0 Manual Validation Checklist#C07]] | SA | UNVERIFIED | | |
| C08 | [[M0 Manual Validation Checklist#C08]] | SA | UNVERIFIED | | |
| C09 | [[M0 Manual Validation Checklist#C09]] | SA | UNVERIFIED | | |
| C10 | [[M0 Manual Validation Checklist#C10]] | SA | UNVERIFIED | | |
| C11 | [[M0 Manual Validation Checklist#C11]] | SA | UNVERIFIED | | |
| C12 | [[M0 Manual Validation Checklist#C12]] | SA | UNVERIFIED | | |

`SA` = server authority (T-01 to T-07). Change it only if [[Task Breakdown]] T-08 is activated.

## 6. Performance
Under four-player load. Corrections are **end minus start** for the run. Write `unavailable`, never 0, for a counter that could not connect.

| Metric | L0 | L100 | L200 | L300 | Phone (natural network) |
|---|---|---|---|---|---|
| Client FPS P1 (typical / lowest seen) | | | | | |
| Client FPS P2 | | | | | n/a |
| Client FPS P3 | | | | | n/a |
| Client FPS P4 | | | | | n/a |
| Server `AvgStepMs` (resolver + AI only, K2) | | | | | |
| Server `PeakStepMs` | | | | | |
| `OverBudgetSteps` / `ServerStepCount` | | | | | |
| `[SERVER HZ]` / physics FPS | | | | | n/a |
| Rollbacks P1 / P2 / P3 / P4 | | | | | |
| Mispredictions P1 / P2 / P3 / P4 | | | | | |
| Run duration (minutes) | | | | | |
| Client memory MB (target under 1 GB) | | | | | |
| Receive KB/s (target under 50) | | | | | |
| `ping_ms` | | | | | |

MicroProfiler screenshots:

### Divergence and telegraphs
| Run | Time | Players | What differed (position, state, HP, telegraph) | Recovered? | Evidence |
|---|---|---|---|---|---|
| | | | | | |

If none: write "none observed" and how long you watched.

### Snapshot blocks
Paste the start and end blocks for each run, unedited.
```text
```

## 7. Security
| Item | Value |
|---|---|
| Fuzz clicks (which clients, during what) | |
| `FuzzRequestsHandled` before → after | |
| `SecurityRejects` before → after | |
| HP / Fracture / enemy state changed? | |
| Server errors or warnings (paste) | |
| `AvgStepMs` / `PeakStepMs` before → after | |
| Server stayed responsive? | |

### Manipulation attempts (S13)
| Attempt | Server value before | Server value after | Client corrected? | Result |
|---|---|---|---|---|
| Teleport | | | | |
| Fly / upward velocity | | | | |
| Own HP and stamina | | | | |
| Enemy HP | | | | |
| Oversized move input | | | | |
| Forged remotes | | | | |
| Studio-only buttons in published place | | | | |
| Reward / persistence route found? | | | | |

## 8. Correction attempt log
Required for every FAIL. [[Roadmap]] allows the fallback gate only after **one documented correction attempt**.

### F-01
| Field | Entry |
|---|---|
| Criterion / scenario / run | |
| What happened | |
| Reproduction steps and rate (e.g. 3 of 5) | |
| Evidence | |
| Category: A (architecture) or B (non-architecture), and why | |
| Correction attempted (what changed, commit) | |
| Retest conditions (same as original?) | |
| Retest result and evidence | |
| Still failing? | |

Category A examples in [[Roadmap]]: simulation disagreement; input synchronization; rollback or resimulation; unreliable authoritative melee resolution; camera aim transport that cannot be corrected within the authority model; critical server-authority performance limitations.
Category B: crowded mobile controls; poor telegraph readability; combat feel; weapon balance; animation presentation; performance problems unrelated to server authority.

## 9. Known limits met during this run
List any of K1 to K9 from [[M0 Manual Validation Checklist]] that affected a result, and any new one.

## 10. Final decision (owner)
| Field | Entry |
|---|---|
| Criteria PASS / FAIL / UNVERIFIED (counts) | / / |
| Category A failures still open after correction | |
| Category B failures still open | |
| Decision: keep server authority / activate T-08 / hold for more testing | |
| Reason, with evidence | |
| Comparison run needed (only if T-08 activated) | |
| Recorded in [[Decision Log]] (date) | |
| M0 complete? (M1 stays blocked until yes) | |
