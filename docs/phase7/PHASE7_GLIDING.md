# ELYNDRA — Phase 7 Aetherwing Mantle Gliding Specification

## 1. Original Gliding Device
- **Name**: **Aetherwing Mantle**
- **Authoring**: Original Blender 5.3.1 asset (`448` triangles) with gilded bronze spine harness, luminous emerald-teal Aether crystal core, and twin unfolding rune-fabric wing vanes (`WingLeft` / `WingRight`).
- **Attachment**: Mounted via `BoneAttachment3D` to `UpperChest` on both `HERO_MALE` (Kaelen) and `HERO_FEMALE` (Lyra). Hidden (`visible = false`) when grounded and smoothly unfolded with gentle wing flutter in flight.

## 2. Flight Tuning (`PlayerTraversalController`)
| Parameter | Default | Purpose |
|---|---:|---|
| `glide_fall_speed` | `-2.1 m/s` | Controlled steady descent (clamped `< -0.25`, never gains altitude) |
| `glide_forward_speed` | `6.2 m/s` | Scenic horizontal carry across valleys/brooks |
| `glide_steer_accel` | `8.5 m/s²` | Responsive mid-air steering with subtle visual banking |
| `min_glide_height` | `0.85 m` | Prevents accidental deployment right above flat ground |
| `max_glide_duration` | `12.0 s` | Bounded flight window (resets on landing; no unrequested stamina UI added) |

## 3. Deploy & Retract Rules
- Eligible only when airborne (`not is_on_floor()`), clearance `>= min_glide_height`, and `velocity.y <= 2.5`.
- Toggled via `Space` in mid-air or the contextual mobile `Glide [Space]` / `Fold [Space]` button.
- Automatically retracts on landing, damage, defeat, hero swap, timeout, or scene exit.
