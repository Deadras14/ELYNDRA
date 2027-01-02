# ELYNDRA — Open-World Environment, Monster Placement, Boss Scale & Performance Overhaul Report

**Status**: `COMPLETE`  
**Engine**: Godot `4.8.stable.official.6b1d9928d`  
**Backup Tag**: `backup/pre-world-boss-perf-overhaul` (`b7510ac`)  

---

## A & B. Full Downloads Environment Asset Inventory (6 Archives Audited)

| Archive (`~/Downloads/`) | Size | License | Format & Contents | Integration Status |
|---|---:|---|---|---|
| `Sunfall-Mill-Stylized-3D-Village-v1.1.zip` | 52.17 MB | Free Game Asset License v1 (Commercial OK) | 31 stylized fantasy village GLBs (1–3 MB each) | **Integrated** into `assets/environments/sunfall_village/` & placed as **Sunfall Outpost Hamlet** in `The Verdant Reach` |
| `Hand_Painted_Crystals_Rocks_and_Ruins.zip` | 379.72 MB | Hand-Painted Stylized Pack README | 72 lightweight stylized GLBs (crystals, cliffs, ruins) | **Integrated** curated hero GLBs into `assets/environments/hand_painted_ruins/` & placed in **Ancient Ruins** & **Corrupted Boss Sanctum** |
| `FreeCozyCampfireStarter_Universal_v1.zip` | 84.45 MB | 100% Free Commercial Royalty-Free (Tuckaway Studio) | 1 combined camp GLB (4.20 MB) | Cataloged (Arrival camp already uses live KromaFX3D campfire + smoke) |
| `stylized-nature-weather-lite-v1.0.zip` | 5.37 MB | Commercial OK (z27mohammed) | Godot 4 weather/sky demo | Cataloged for future dynamic weather expansion |
| `AlpineWinterBiome_FBX_GLB_PNG.zip` | 435.91 MB | Commercial OK (no attribution required) | 10 snow biome GLBs (10–27 MB each, 3 LODs) | Cataloged for future Alpine Winter biome (excluded from emerald forest to keep cohesive art direction) |
| `Ruins1_(AssetPack4).zip` | 364.64 MB | No license file included | 0 GLBs (FBX/textures only) | **Excluded** pending license verification |

---

## C & D. Integrated World Regions & Monster Placement (`scenes/world/verdant_reach.tscn`)
1. **Forest of Clearing & Sunfall Outpost Hamlet** (`z ∈ [+4..+28]`):
   - Integrated `watermill.glb`, `amber-cottage.glb`, `teal-cottage.glb`, `village-well.glb`, `market-stall.glb`, `hay-cart.glb` with convex collision.
   - Beginner encounters: **Azure Slime** (`BrookAzureSlime` by Whispering Brook) & **Goblin Skirmisher** (`HollowGoblinSkirmisher` near Mossy Hollow).
2. **Warden's Overlook Highlands** (`x ≈ -21, z ≈ 11.5`):
   - Phase 7 Climb -> Ledge Mantle -> Aetherwing Mantle Glide course framed by `Rock_Arch_Natural.glb`.
3. **Ancient Ruins & Forgotten Shrine** (`x ∈ [-12..+10], z ∈ [-28..-12]`):
   - Framed by `Ruin_Arch_Intact.glb`, `Ruin_Arch_Broken.glb`, `Ruin_Altar.glb`.
   - Guardian encounter: **Stone Sentinel** (`ShrineStoneSentinel`, `model_scale = 1.15`, `2.65m` capsule height, `territory_radius = 14.0m`).
4. **Corrupted Boss Sanctum (Dedicated Boss Arena)** (`center: (24.0, -23.0)`):
   - Cleared flat `11m` arena ring separated from normal forest paths, framed by `Crystal_Outcrop_Arch.glb`, 4× `Crystal_Spire_Large.glb`, `Crystal_Cluster_Medium_A/B.glb`, `Rock_Boulder_Angular.glb`, crimson sanctum lighting, and Glyphlux Dark Summon Circle.
   - Dedicated Boss: **Infernal Demon Lord** (`SanctumInfernalDemonLord`).
- Expanded `NavigationRegion3D` covers `x ∈ [-28..+36], z ∈ [-35..+24]` across all 4 regions.

---

## E. Monster AI, Combat Slots & Territory Leash
- **`CombatSlotManager` (`combat/enemies/combat_slot_manager.gd`)**: Assigns 8 radial non-overlapping slots around the player (`dist = 1.53m` verified between Goblin & Slime) so multiple enemies never stack.
- **Territory Leash & Return-Home (`combat/enemies/enemy_base.gd`)**: Records `home_position` on `_ready()`; disengages and steers home via `NavigationAgent3D` when exceeding `territory_radius`.
- **AI Distance Tiers**: Near (`<=24m`) = 60 Hz; Mid (`24–42m`) = 10 Hz (`0.10s`); Far (`>42m`) = 4 Hz (`0.25s`).

---

## F & G. Boss Scale & Boss Battle AI (`combat/enemies/infernal_demon_lord_boss.gd`)
- **Imposing Scale**: `model_scale = 1.35` -> **`4.32m` presentation height** (`>2.4×` protagonist `1.75m`).
- **Synchronized Physics & Combat**: `body_height = 4.25m`, `body_radius = 1.05m`, `hitbox_size = Vector3(3.2, 3.0, 3.9)`, `nav_agent.radius = 1.20m`, `max_health = 320.0`.
- **Boss State Machine**: `DORMANT` -> `INTRO` (roar + title banner `"INFERNAL DEMON LORD — SOVEREIGN OF THE ASHEN SANCTUM"` + Arcflux EMP + camera shake) -> `PHASE_1` -> `PHASE_2` Enrage (`<= 50% HP`: faster `guillotine_crown`, faster chase, explosion/EMP transition) -> `DEFEATED` (Cinelux cinder dissolve + `+250 EXP` boss reward banner).

---

## H, I, J, K, L & M. Graphics, 3-Tier Mobile Presets, QA & Remaining Notes
- **3-Tier `QualitySettings` (`scripts/systems/quality_settings.gd`)**:
  - `PERFORMANCE` (30 FPS cap, grass `0.28`, shadows `32m`, particles `6`, VFX cap `4`)
  - `BALANCED` (mobile default, grass `0.55`, shadows `48m`, particles `12`, VFX cap `6`)
  - `HIGH` (desktop/flagship, grass `1.0`, shadows `85m`, particles `24`, VFX cap `8`)
- **Visual Evidence**:
  - `docs/phase7_world/screenshots/1_sunfall_hamlet_village.png`
  - `docs/phase7_world/screenshots/2_corrupted_boss_sanctum_scale.png`
- **Remaining Notes**: Physical Android/iOS hardware profiling was not executed on-device in this macOS session; `Ruins1_(AssetPack4).zip` remains excluded pending license verification; `AlpineWinterBiome` is reserved for a dedicated future winter biome region.
