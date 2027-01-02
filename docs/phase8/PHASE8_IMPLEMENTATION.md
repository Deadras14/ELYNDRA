# ELYNDRA — Phase 8 Implementation Notes

- **Architecture**: Minimal `scenes/dungeons/hollowlight_sanctum.tscn` root + `HollowlightSanctumRuntime` (`scripts/dungeon/hollowlight_sanctum_runtime.gd`) building modular architecture with 4 shared PBR/noise materials and 1 shadow-casting `DirectionalLight3D` for mobile efficiency.
- **Hazards (`scripts/dungeon/timed_energy_hazard.gd`)**: 2 staggered floor panels in Sunken Passage (`SAFE 1.8s` -> `TELEGRAPH amber 1.1s` -> `ACTIVE crimson 0.9s`). Deals `15.0` damage strictly through `PlayerCombatController.hurtbox.receive_hit(DamageInfo)` with `0.85s` hit cooldown; resets cleanly on player death/respawn.
- **Combat**: Reuses existing `StoneSentinelEnemy` (`scenes/enemies/stone_sentinel.tscn`) in Guardian Hall with baked `GuardianHallNavRegion` (`NavigationRegion3D`).
- **Reward & Persistence (`scripts/dungeon/heart_relic_interactable.gd`)**: Claims `Heart of Hollowlight` via `CharacterStore.add_relic_to_active_inventory()`, sets `hollowlight_sanctum_cleared = true`, prevents duplicate claims, and unlocks `HeartReturnPortal` back to `The Verdant Reach`.
- **Scene Transitions (`scripts/dungeon/dungeon_portal_interactable.gd`)**: Uses `LoadingScreen.transition_to()` for real threaded overworld <-> dungeon loading.
