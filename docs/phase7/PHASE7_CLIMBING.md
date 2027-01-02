# ELYNDRA — Phase 7 Climbing & Ledge Mantle Specification

## 1. Explicit Surface Designation
Only geometry explicitly configured with **both**:
1. Group `"climbable_surface"`, AND
2. Physics Layer 6 (`collision_layer` includes bit `32`, e.g. `1 | 32 = 33`)
can be climbed. Non-climbable cliffs, props, ruins, and enemies are strictly rejected.

## 2. Climbing Mechanics
- **Probing**: Forward chest (`y+1.05m`) and waist (`y+0.65m`) raycasts (`0.90m`) validate `absf(normal.y) <= 0.35`.
- **Entry**: Push deliberately into a climbable wall (`dot > 0.45`) or press `F` / mobile `Climb`.
- **Movement**: 2D wall-plane movement (`climb_speed = 2.65 m/s`) maintaining `wall_standoff = 0.42m` and facing `-wall_normal`.
- **Detach & Cooldown**: `Space` jumps off away from the wall (`out = 4.2`, `up = 5.4`); `F` or `Ctrl`/`C` drops cleanly. A `0.38s` `climb_reentry_cooldown` prevents instant re-grab loops.
- **Surface Loss & Floor Exit**: Losing wall contact exits cleanly to fall; climbing down onto a floor exits cleanly to grounded locomotion.

## 3. Ledge Mantle
- Triggered when pushing upward near the top edge (head probe clear) and downward ledge probe finds flat ground (`normal.y >= 0.72`).
- **Overhang / Headroom Guard**: Upward and landing clearance raycasts (`1.65m`) reject blocked ceilings or overhangs so the player never clips through geometry.
- **Motion**: Smooth `0.42s` Bezier arc ending grounded at the landing point.

## 4. Authored World Course
**Warden's Overlook** in `scenes/world/verdant_reach.tscn` (`scripts/world/verdant_reach_runtime.gd`, western ridge at `x = -21.0, z = 11.5`):
- `ClimbableOverlookWall`: `5.4m` carved stonework wall with horizontal handhold rungs and teal rune side-trim.
- `WardensOverlookTerrace`: Elevated lookout deck reached via ledge mantle.
- `OverlookGlideLedge`: Cantilevered stone launch ledge overlooking Whispering Brook and the main trail.
