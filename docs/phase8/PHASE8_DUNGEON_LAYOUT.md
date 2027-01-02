# ELYNDRA — Phase 8 Dungeon Layout: The Hollowlight Sanctum

- **Dungeon Scene**: `res://scenes/dungeons/hollowlight_sanctum.tscn` (`HollowlightSanctumRuntime`)
- **Overworld Entrance**: `HollowlightDungeonPortal` in `res://scenes/world/verdant_reach.tscn` at `Vector2(-9.5, -24.5)` (Ancient Ruins terrace, also registered on the World Map).

## Top-Down 8-Room Connected Layout (`7.5m` Ceiling Clearance)
```
                      [7. HEART CHAMBER]  (x:-9..+9, z:-34..-18)
                      Heart of Hollowlight + HeartReturnPortal
                               |
                      == HeartChamberGate == (Opened by Puzzle 2)
                               |
[6. SEAL CHAMBER] ----+--------+--------+---- [5. GUARDIAN HALL]
(x:-24..-6, z:-18..-2)|                 |     (x:+6..+24, z:-18..-2)
Puzzle 2: 3 Dials     |                 |     Stone Sentinel + NavMesh
                      |
               [4. SUNKEN PASSAGE] (x:-6..+6, z:-10..+8)
               2 Timed Energy Panels + Optional Climb Bypass
                      |
             == AtriumNorthGate == (Opened by Puzzle 1)
                      |
[3. RESONANCE CHAMBER] +--- [2. CENTRAL ATRIUM] (x:-9..+9, z:+8..+24)
(x:-24..-9, z:+10..+22)     Vaulted Archways + Lore Clue
Puzzle 1: 3 Pylons                 |
                            [1. ENTRANCE VESTIBULE] (x:-7..+7, z:+24..+35)
                            Spawn (0, 0.15, 31) + EntranceReturnPortal
```
