# ELYNDRA — Phase 7 Controls (Desktop & Mobile)

## Desktop Controls
| Action | Input | Context |
|---|---|---|
| Start Climbing | Push into climbable wall (`WASD`) or press `F` | Facing a designated `"climbable_surface"` |
| Climb Move | `W/S` (up/down), `A/D` (left/right) | While climbing |
| Ledge Mantle | Hold `W` at top edge of climbable wall | Clear top ledge with open headroom |
| Climb Jump-Off | `Space` | While climbing |
| Climb Drop-Off | `F`, `Ctrl`, or `C` | While climbing |
| Deploy / Fold Aetherwing Mantle | `Space` | While airborne (`clearance >= 0.85m`) |
| Glide Steer | `WASD` + Right-Click Mouse Look | While gliding |
| Cancel Glide | `Space`, `Ctrl`, or `C` | While gliding |

## Mobile / Touch Controls (`scripts/ui/mobile_controls.gd`)
- **Virtual Joystick**: Drives 2D wall climbing and smooth glide steering.
- **Contextual `Climb [F]` / `Drop [F]` Pill**: Appears cleanly above the action arc only when facing a climbable surface or actively climbing.
- **Contextual `Glide [Space]` / `Fold [Space]` Pill**: Appears only when airborne above `min_glide_height` or actively gliding.
- **Jump Button**: Mirrors `Space` behavior (jumps off when climbing, toggles glide in mid-air).
- All existing combat buttons (`ATK`, `HVY`, `BLK`, `DODGE`, `JUMP`, `SPRINT`, 3 skills, and `Inspect`) remain unobstructed.
