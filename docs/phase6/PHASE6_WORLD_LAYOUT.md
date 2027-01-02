# ELYNDRA — Phase 6 World Layout: The Verdant Reach

**Scene:** `res://scenes/world/verdant_reach.tscn`  
**Runtime Script:** `res://scripts/world/verdant_reach_runtime.gd`  
**Footprint:** `96m × 96m` (`X: -48..+48`, `Z: -48..+48`), natural cliff/ridge & dense forest perimeter.

---

## 1. Top-Down Spatial Map (North = `-Z`)

```text
                         NORTH (-Z = -48)
        [Dense Ridge Cliffs & Ancient Forest Boundary]
                           ┌───────────────┐
                           │ 6b. SANCTUM   │  (0, -34)
                           │   OVERLOOK    │
                           └──────▲────────┘
                                  │ [D] Ancient Gate (0, -28)
                           ┌──────┴────────┐
                           │ 6a. FORGOTTEN │  (0, -22)
                           │    SHRINE     │  [B] Shrine Seal (0, -21.5)
                           └──────▲────────┘
        ~~~~~~~                   │                   \
       ~ BROOK ~                  │  2. ANCIENT        \  7. RETURN
      ~  (W)    ~   ┌─────────┐   │   STONE TRAIL       \    LOOP
     ~  x=-14    ~  │4. HIDDEN│   │                      \
    ~             ~~│  SIDE   │<--┤                       ┌──────────────┐
    ~  [Ford]     ~~│CLEARING │   │                       │ 5. ENEMY     │
    ~  (-14, -4)  ~~│(-24,-4) │   │                       │  ENCOUNTER   │
     ~            ~ │[C] Relic│   │                       │   POCKET     │
      ~           ~ └─────────┘   │                       │  (16, -2)    │
       ~         ~                │                       │ Forest Scout │
        ~       ~                 │                       └──────┬───────┘
         ~~~~~~~                  │                              │
                                  │   [A] Lore Tablet (3.8, 17)  │
                           ┌──────┴────────┐                     │
                           │ 1. ARRIVAL    │<────────────────────┘
                           │   CLEARING    │
                           │ Spawn (0, 22) │
                           │[E] Waystone   │  (-3.5, 20.5)
                           └───────────────┘
                         SOUTH (+Z = +48)
```

---

## 2. Zone Breakdown & Coordinates

| # | Zone | Center `(X, Z)` | Purpose & Landmarks |
| --- | --- | --- | --- |
| 1 | **Arrival Clearing** | `(0, 22)` | Safe player spawn facing `-Z` directly toward the Forgotten Shrine silhouette on the north ridge. Contains **Arrival Waystone (Checkpoint)** at `(-3.5, 20.5)` and **Ancient Lore Tablet** at `(3.8, 17.0)`. |
| 2 | **Ancient Stone Trail** | `X ≈ sin(Z*0.12)*1.6`, `Z: +20 → -18` | Winding stone flagstone trail framed by broken columns, mossy boulders, roots, wildflowers, and wind-animated stylized grass. |
| 3 | **Whispering Brook** | `X ≈ -14 + sin(Z*0.10)*2.4` | Shallow crystal-clear stream (`WATER_LEVEL = -0.30`) with safe riverbed collision, stepping-stone ford at `(-14, -4)`, and a ruined alcove overlook on the west bank. |
| 4 | **Hidden Side Clearing** | `(-24, -4)` | Off-trail mossy hollow framed by `MR_Gateway_Small`, fallen columns, and drifting golden pollen motes. Holds the **Sunleaf Sigil** collectible relic (`VERDANT_RELIC_PEDESTAL.glb`). |
| 5 | **Enemy Encounter Pocket** | `(16, -2)` | Sunken Watchpost framed by `MR_Wall_Short`/`MR_Column_Broken_*` with a baked `NavigationRegion3D` and patrolling **Forest Scout** (`patrol_waypoints` around `(14, -6)`, `(20, -2)`, `(14, 4)`). |
| 6 | **Forgotten Shrine & Ancient Gate** | `(0, -22)` & `(0, -28)` | Elevated stone temple terrace (`MR_Temple_Platform`, `MR_Temple_Stair`, `MR_Temple_Dais`, `MR_Column_Whole`) housing the **Shrine Seal** (`(0, -21.5)`) and **Ancient Gate** (`(0, -28.0)`) leading to the **Sanctum Overlook** (`(0, -34)`). |
| 7 | **Return Loop** | `(10, -18) → (16, 8) → (0, 22)` | Natural ridge-side return trail linking the Shrine and Watchpost back to the Arrival Clearing. |

---

## 3. Natural Boundary & Traversal Rules

- Terrain smoothly rises into steep mossy cliffs beyond radius `36m–46m`, lined with dense trees and boulder clusters so the player is guided naturally without relying on invisible walls.
- All playable slopes stay below `PlayerController.floor_max_angle` (`50°`; actual trail/ford slopes `< 18°`).
- Stream riverbed sits at `y ≈ -0.58` (`water_level = -0.30`), keeping water shallow (`~0.28m`) and safely traversable on foot at the ford.
