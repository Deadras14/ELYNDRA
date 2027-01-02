# ELYNDRA — Phase 6 Interaction Specification

All Phase 6 world interactions extend `InteractableProp` (`scripts/world/interactable_prop.gd`, group `"interactable"`, `collision_layer = 2`) and use `PlayerController`'s existing `InteractionDetector` (`[E]` on desktop, contextual `Inspect` pill on mobile).

---

## 1. Interactable Matrix

| Interactable | Script | Location `(X, Z)` | Trigger Condition | Behavior & Guardrails |
| --- | --- | --- | --- | --- |
| **Ancient Lore Tablet** | `scripts/world/interactables/lore_tablet_interactable.gd` | `(3.8, 17.0)` | Player within `2.2m` | Opens `CombatHUD` Lore Reader Panel with original *"Chronicle of the Verdant Reach"* text. Dismissible via `[ESC]` or `Close [ESC]` button; does not pause physics or trap input focus. |
| **Ancient Shrine Seal** | `scripts/world/interactables/shrine_mechanism_interactable.gd` | `(0.0, -21.5)` | Player within `2.5m` | Activates **exactly once**. Elevates/spins `SealCrystal`, brightens `OmniLight3D`, spawns self-freeing teal pulse ring VFX, triggers audio hook (`sfx_hit_heavy`), emits `mechanism_activated`, and unlocks the Ancient Gate. Subsequent interactions report steady awakened state without re-triggering. |
| **Sunleaf Sigil (Relic)** | `scripts/world/interactables/collectible_relic_interactable.gd` | `(-24.0, -4.0)` | Player within `2.2m` | Collects **exactly once**. Hides `RelicOrb` + glow light, defers `monitorable = false`, records `&"sunleaf_sigil"` in session state, shows HUD discovery notification, and plays audio hook (`sfx_block`). Duplicate collection is blocked. |
| **Ancient Shrine Gate** | `scripts/world/interactables/ancient_gate_interactable.gd` | `(0.0, -28.0)` | Unlocked by Shrine Seal (or examined within `2.8m`) | Before Shrine activation: stays sealed with `GateBlockerShape.disabled == false` and hints at the Shrine Seal. On activation: smoothly tweens `GateDoorLeft` and `GateDoorRight` apart (`1.68m` over `1.25s`), defers `GateBlockerShape.disabled = true` at `0.45s`, and sets `monitorable = false`. Idempotent — never replays or corrupts once open. |
| **Arrival Waystone** | `scripts/world/interactables/checkpoint_interactable.gd` | `(-3.5, 20.5)` | Player within `2.2m` | Restores player to full HP via `HealthComponent.heal()` and anchors scene-local `respawn_position` to the Arrival Clearing. |

---

## 2. Mobile & Accessibility Safeguards

- Prompts appear only when inside each object's `2.2m–2.8m` interaction sphere, and `PlayerController._refresh_interactable()` always prioritizes the single closest interactable so prompts never fight for focus.
- The `Inspect` pill sits above the action arc (`offset_top = -242`), clear of the Virtual Joystick, Dodge, Jump, Attack, Block, and Skill medallions.
- All HUD panels use high-contrast ivory/gold text on dark slate (`alpha = 0.72–0.92`) with outlined fonts for readability against bright grass and sky.
