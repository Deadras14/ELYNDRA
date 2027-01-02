# ELYNDRA — Phase 7 Asset Register

| Asset | Type | Source / Author | Path | Poly Count | Notes |
|---|---|---|---|---:|---|
| Aetherwing Mantle (Source) | `.blend` | Original (Blender 5.3.1) | `blender/equipment/aetherwing_mantle/AETHERWING_MANTLE.blend` | 448 tris | Generated via `blender/scripts/equipment/build_aetherwing_mantle.py` |
| Aetherwing Mantle (Export) | `.glb` | Original (Blender 5.3.1) | `assets/equipment/aetherwing_mantle/AETHERWING_MANTLE.glb` | 448 tris | `+Y Up`, PBR bronze + emissive crystal + translucent rune canopy |
| Aetherwing Mantle Scene | `.tscn` + `.gd` | Original (Godot 4.8) | `scenes/equipment/AetherwingMantle.tscn`, `scripts/equipment/aetherwing_mantle.gd` | — | Smooth unfold/fold + wing flutter + zero collision bodies |
| Climbing Animations | GLB Clips | Existing Project Assets | `HERO_MALE_ANIMATED.glb`, `HERO_FEMALE_ANIMATED.glb` | — | Reuses verified `ANIM_CLIMB_IDLE`, `ANIM_CLIMB_UP` |
| Glide / Mantle Clips | GLB Clips | Existing Project Assets | `ELYNDRA_MIXAMO_LIB.glb` + Hero GLBs | — | Reuses verified `mixamo/falling_idle` (`Glide`, `0.45x`) & `ANIM_CLIMB_UP` (`Mantle`, `1.75x`) |
| Warden's Overlook Course | Procedural World Nodes | Original (Godot 4.8) | `scripts/world/verdant_reach_runtime.gd` | — | `ClimbableOverlookWall`, `WardensOverlookTerrace`, `OverlookGlideLedge`, `OverlookWindBeacon` |
