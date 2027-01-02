# Roblox engineering
Use ParticleEmitter:Emit for bursts; disable continuous emitters when inactive. Use NumberSequence and ColorSequence for authored curves, Lifetime and Speed ranges for variation, LightEmission for controlled glow. Trails require two attachments; Beam endpoints require attachments. Use MeshParts for tapered arcs and rings; TweenService for bounded scale/transparency changes. Flipbook textures must match supported layouts. Roblox does not expose arbitrary custom runtime shaders: approximate distortion using moving translucent geometry and textures.

## Integration contract
Server validates ability, damage and projectile outcome. Replicate compact effect ID, cast ID, phase, timestamp, origin/direction, seed and optional impact normal/material. Validate payloads and rate-limit requests at server boundary. Never accept client damage or arbitrary asset IDs. Deduplicate by cast ID + phase + hit index; expire keys. Local predicted windup may play immediately; reconcile or cancel on rejection. Confirmed impact plays once. Do not transmit individual particles. Use existing event contracts rather than imposing this schema.

Animation markers: inspect actual animation tracks; bind GetMarkerReachedSignal for ChargeStart, SwingStart, ProjectileRelease, TrailEnd only when authored. Disconnect on stop/cancel. Markers are cosmetic timing cues, not authority. Use server events for actual contact. Handle speed changes and interrupted tracks.

## Performance
Suggested starting burst multipliers Low .25, Medium .5, High .75, Ultra 1; preserve mandatory telegraphs separately. Disable cosmetic lights/debris on low; reduce transparent overlap and large screen-filling particles. Cull optional effects by distance and visibility, prioritize local combat and hostile hazards. Pool only frequently reused instances; reset all mutable state, clear particles/trails and disconnect callbacks before reuse. Cap pool size and active effects. Use one shared update loop for moving visuals when needed. No per-frame remote events. Profile on real devices using MicroProfiler and performance stats. Aim for 60 FPS (16.7 ms frame) or stable 30 FPS (33.3 ms frame) on low-end devices; these are targets, not guarantees. Measure baseline versus stress scene and tune budgets.

## Accessibility
Preserve telegraph shape, timing and contrast on all quality levels. Avoid color-only distinctions. Provide reduced camera shake, flash and motion options. Camera feedback is local and bounded; restore state on cancellation. Avoid modifying shared Lighting permanently. Never use full-screen strobing.

## Asset pipeline
Use original/licensed textures and meshes; record source, license, owner, import settings and verified Roblox ID. Author soft alpha edges, avoid excessive transparent padding, test on bright/dark environments. Reuse texture atlases where appropriate. Import and verify permissions in target experience. Missing IDs must be explicit blockers, not fabricated values.
