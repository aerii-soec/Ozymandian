# Motion design and clip recipes
Author at a consistent sample rate (30 or 60 fps as appropriate); inspect curves and poses, not just frame count. Use spline interpolation with controlled tangents; avoid overshoot on planted contacts. Use stepped holds only for intentional accents. Bake at sufficient sampling for fast strikes. Check loop seam pose and velocity.

| Clip | Starting duration | Direction |
|---|---|---|
| Idle | 3–6 s | subtle breathing, weight shifts, asymmetrical shoulders; no synchronized bobbing |
| Walk | 0.8–1.4 s cycle | contact, down, passing, up; heel/toe roll, pelvis shift, counter-swing |
| Run | 0.55–0.9 s cycle | forward lean, stronger arm swing, flight phase where appropriate |
| Start/stop | 0.15–0.4 s | transfer weight, plant and settle; preserve responsiveness |
| Turn | 0.25–0.6 s | lead with gaze and torso, step feet, avoid spinning on planted feet |
| Light attack | 0.45–0.8 s | readable windup, fast release, contact, follow-through |
| Heavy attack | 0.9–1.8 s | load hips, compress stance, accelerate, recover weight |
| Hit reaction | 0.2–0.5 s | directional recoil, staggered torso/head response |
| Death | 1–2.5 s | loss of support, gravity, settle; no instant reset |

Durations are starting points only; use actual combat windows. For a walk cycle use contact at 0%, down at 12.5%, passing at 25%, up at 37.5%, opposite contact at 50%, mirror through 100%. Use asymmetry where character design demands it. Match stride length divided by cycle time to actual speed. For in-place clips, measure foot travel relative to pelvis and tune playback speed within a sensible range; choose another gait if outside it. Foot locking is optional and must not fight authored motion; test on slopes and steps.

Attack example normalized timing: 0–35% anticipation, 35–50% acceleration, contact near 50%, 50–70% follow-through, 70–100% recovery. Actual markers must follow existing combat design. Use arcs through shoulders, elbows and wrists; power originates at feet and hips. Secondary motion lags primary movement by a few frames as appropriate. Avoid uniform easing, identical mirrored attacks, sliding, hyperextension and idle noise during precise attacks.
