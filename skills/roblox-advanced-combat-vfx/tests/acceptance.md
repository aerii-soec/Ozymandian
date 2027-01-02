# Acceptance checklist
Score each category only with evidence: visual fidelity 20, synchronization 15, impact 15, identity 10, readability 10, mobile performance 15, reliability 10, maintainability 5. Target 90/100; unknown categories remain unscored. Critical failures override score.

- [ ] Inspect at actual gameplay zoom, bright and dark environments, multiple angles.
- [ ] Record normal speed and slow-motion; compare release/contact against animation and server events.
- [ ] Verify hit area matches telegraph at all quality settings; no cosmetic advantage.
- [ ] Test miss, block, parry, hit, cancel, death, respawn, unequip and encounter reset.
- [ ] Test two clients, latency, duplicate/out-of-order events and streaming.
- [ ] Stress repeated casts and simultaneous boss/player effects; measure frame time and memory before/after.
- [ ] Test real low-end mobile, touch camera, small screen and reduced motion.
- [ ] Verify active instances, connections and pool counts return to baseline after tails expire.
- [ ] Verify asset ownership and availability in published experience.
- [ ] Report exact tests run, results, remaining blockers and visual evidence.
