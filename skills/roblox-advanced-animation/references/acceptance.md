# Acceptance and QA
Score only from evidence: deformation 20, locomotion/contact 20, combat weight/readability 20, transitions/interruption 15, character identity 10, multiplayer/mobile 10, maintainability 5. Suggested threshold 90/100; untested categories remain unscored. Critical failures block acceptance regardless of score.

- [ ] Source preserved, correct skeleton and normalized weights; no broken or collapsing joints.
- [ ] Inspect front/side/three-quarter views, slow motion and normal speed.
- [ ] Loop seam has no visible pop; planted feet do not slide excessively on flat ground.
- [ ] Test walk/run transitions, stops, turns, slopes and stairs.
- [ ] Test attack interruption, death mid-attack, repeated attacks, stun and respawn.
- [ ] Compare animation contact and server hit window; verify marker-driven VFX cleanup.
- [ ] Verify two-client replication and realistic NPC crowds.
- [ ] Measure frame times on actual mobile and desktop; target 60 FPS where feasible, 30 FPS fallback; report measured results, not promises.
- [ ] Record asset IDs, clip manifest, screenshots/video, test environment and known defects.
