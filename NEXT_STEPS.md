# Ozymandian — Development Roadmap & System Architecture

> **Region 1 release planning update (2027-01-02):** Start with [CODEX_REGION1.md](CODEX_REGION1.md) and the [canonical release plan](09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md). This older file is retained for reference and does not define current release scope.

> **Project Identity:** High-precision, atmospheric Soulslike / Action RPG combat experience built purely for Roblox (.rbxlx / Rojo / Luau).  
> **Core Focus:** Tight responsive combat, reactive defense (parry/dodge), telegraphic boss encounters, and high-impact audiovisual feedback.

---

## 🛑 STRICT AGENT BOUNDARIES (FOR AI / CLAUDE)
1. **PURSUE ROBLOX LUAU ONLY:** Under no circumstances should any web application, HTML5 Canvas, Three.js, or browser prototypes be proposed or generated.
2. **MAINTAIN ROJO PROJECT LAYOUT:** All code additions must match the project's existing structure (`src/client`, `src/server`, `src/shared`).
3. **STRICT TYPING & EFFICIENCY:** Use standard Luau with `!strict` where applicable. Optimize network events by sending IDs/Enums rather than raw strings or entire state tables.

---

## 🎯 Current Milestone: Boss Encounter Stabilization & Combat Polish

Now that the Boss Lock-On and Enemy Attack Telegraphs are restored, this phase focuses on game feel, defensive agency, and boss encounter depth.

---

### Phase 1: Defensive Mechanics (I-Frame Dash & Parry System)

#### 1.1 Directional Dodge / Roll
- **Mechanism:** Integrate an omnidirectional dodge tied to movement input (`Vector3` relative to camera look-vector).
- **I-Frames (Invulnerability Frames):**
  - Allocate a tight window (e.g., `0.2s` - `0.3s`) where the player character's hurtbox tag/state is set to `Invulnerable`.
  - Use an attribute on the character (`Character:SetAttribute("Invulnerable", true)`) validated on both client and server.
- **Cancel Windows:** Allow dodge to cancel the recovery frames of light attacks, but lock dodging during heavy attack windups.

#### 1.2 Perfect Parry & Guard System
- **Input & Window:** Pressing block within a tight window (e.g., `150ms` before impact) flags a `PerfectParry`.
- **Feedback:**
  - High-priority sparks / flash emitter at the contact attachment point.
  - Directional screen nudge and micro hitstop (`task.delay(0.08)` time-dilation or animation freeze).
  - Boss posture/poise damage increase.

---

### Phase 2: Boss State Machine & Phase Transitions

#### 2.1 Modular Boss State Machine (Finite State Machine / Decision Tree)
Refactor or extend the Boss AI script into modular states:
- `Idle` / `Stalking`: Circling player at perimeter distance.
- `Telegraphing`: Attack indicator rendered, locked in windup animation.
- `ActiveFrames`: Hitbox enabled (Shapecast or RaycastHitbox).
- `Recovery`: Punishable vulnerability window for the player.
- `Staggered`: Poise broken, open to critical/riposte damage.

#### 2.2 Phase 2 Awakening Transition
- Trigger at `50%` Boss MaxHealth:
  - Enter an invulnerable roar/burst state.
  - Play arena-wide camera impulse (`Camera.CFrame` shake).
  - Modify attack patterns: reduce recovery windows, add multi-hit string variations, and expand AoE indicator footprints.

---

### Phase 3: Visual & Audio Telegraph Polish (Combat Juice)

#### 3.1 Standardized Indicator Components
Create a unified client-side module (`src/client/Controllers/IndicatorController.luau`):
- **Linear Attack (Cleave/Thrust):** Expanding rectangular/beam projection on the ground.
- **Radial Attack (Slam/Shockwave):** Outward expanding cylinder/circle decal with fill-rate proportional to attack windup time.
- **Perilous / Unblockable Cue:** A distinct glint emitter (red eye flash / kanji / sound cue) indicating attacks that cannot be parried and must be dodged.

#### 3.2 Hitstop & Impact Reaction
- When an attack lands, apply a `0.04s` to `0.08s` local pause on the animation track (`AnimationTrack:AdjustSpeed(0)` followed by `AnimationTrack:AdjustSpeed(1)`).
- Implement client-side impulse screen shake proportional to attack weight (Light / Medium / Heavy / AoE).

---

### Phase 4: Hitbox Verification & Network Architecture

#### 4.1 Spatial Query / Shapecast Hitboxes
- Replace touch-based collisions with `Workspace:Blockcast` or `Workspace:Spherecast` synchronized to animation keyframe markers (`AttackStart`, `AttackEnd`).
- Server remains the ultimate arbiter of damage:
  - Client predicts attack feedback locally.
  - Server checks distance and `Invulnerable` attribute before applying damage to `Humanoid:TakeDamage()`.

---

## 📂 Proposed Directory Structure Additions
