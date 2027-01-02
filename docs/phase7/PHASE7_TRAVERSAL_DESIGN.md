# ELYNDRA — Phase 7 Traversal Architecture & Design

## 1. Architecture
Traversal is implemented as a modular child controller **`PlayerTraversalController`** (`scripts/player/player_traversal_controller.gd`) owned by `PlayerController` (preserving a single authoritative `CharacterBody3D` and avoiding duplicate controllers).

## 2. State Machine
`PlayerTraversalController.Mode` maintains one authoritative active mode:
- `NONE`: Normal grounded/airborne locomotion, jump, dodge, and combat.
- `CLIMBING`: Attached to a verified `"climbable_surface"` (Layer 6 / `bit 32`).
- `MANTLING`: Timed quadratic Bezier arc (`0.42s`) climbing over a clear top ledge onto flat ground.
- `GLIDING`: Controlled descent with the **Aetherwing Mantle** deployed on `UpperChest`.

## 3. Gameplay & Safety Rules
- **Weapon Stowing**: Dragon Sword automatically holsters to `UpperChest` during climb, mantle, and glide, and restores its previous drawn state on exit.
- **Combat Guard**: Melee attacks, blocking, and manual weapon toggle are blocked while actively climbing, mantling, or gliding.
- **Safe Interruption**: Taking damage, player defeat, hero swap, window focus loss, or scene exit invokes `cancel_all()`, retracting the glider and clearing visual tilt without leaving stuck states.
- **Camera Framing**: `PlayerController._update_traversal_camera_framing()` smoothly pulls `SpringArm3D` to `4.3m` when climbing and `5.6m` when gliding for readable vertical and panoramic framing.
