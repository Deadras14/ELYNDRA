# ELYNDRA — CHARACTER RIG SPECIFICATION

Generated read-only by `blender/scripts/characters/validate_rig_actions.py` (Blender 5.3.1).
Source `.blend` files were **not** modified.

## Summary Comparison

| Metric | HERO_MALE | HERO_FEMALE |
| --- | --- | --- |
| Source `.blend` | `blender/characters/male/HERO_MALE.blend` | `blender/characters/female/HERO_FEMALE.blend` |
| Armature Name | `Armature` | `Armature` |
| Total Bones | 215 | 311 |
| Core (`Root` + `J_Bip_*`) Bones | 53 | 53 |
| Existing Actions | ['T-Pose'] | ['T-Pose', 'T-Pose.001'] |

- **Core `J_Bip_*` bone names identical:** `True`
- **Core `J_Bip_*` hierarchy identical:** `True`
- **Extra non-core bones (Male only):** 76 (hair/clothing secondary bones)
- **Extra non-core bones (Female only):** 172 (hair/clothing secondary bones)

## Core Bone Local Rotation Axes (`HERO_MALE` Rest Pose, Armature Space)

In Blender bone space, `+Y` points along the bone (head → tail). Local `X`/`Z` are perpendicular:

| Bone | Parent | Local X | Local Y (Bone Dir) | Local Z | Head (m) |
| --- | --- | --- | --- | --- | --- |
| `Root` | `None` | `(1.000, 0.000, -0.000)` | `(0.000, 0.000, 1.000)` | `(0.000, -1.000, 0.000)` | `(0.000, 0.000, 0.000)` |
| `J_Bip_C_Hips` | `Root` | `(1.000, 0.000, 0.000)` | `(0.000, -0.126, 0.992)` | `(0.000, -0.992, -0.126)` | `(0.000, -0.004, 1.017)` |
| `J_Bip_C_Spine` | `J_Bip_C_Hips` | `(1.000, 0.000, 0.000)` | `(-0.000, -0.151, 0.989)` | `(0.000, -0.989, -0.151)` | `(-0.000, -0.017, 1.075)` |
| `J_Bip_C_Chest` | `J_Bip_C_Spine` | `(1.000, 0.000, -0.000)` | `(0.000, 0.122, 0.993)` | `(0.000, -0.993, 0.122)` | `(0.000, -0.021, 1.200)` |
| `J_Bip_C_UpperChest` | `J_Bip_C_Chest` | `(1.000, 0.000, -0.000)` | `(0.000, 0.332, 0.943)` | `(0.000, -0.943, 0.332)` | `(-0.000, -0.005, 1.319)` |
| `J_Bip_C_Neck` | `J_Bip_C_UpperChest` | `(1.000, 0.000, 0.000)` | `(-0.000, -0.119, 0.993)` | `(0.000, -0.993, -0.119)` | `(-0.000, 0.038, 1.465)` |
| `J_Bip_C_Head` | `J_Bip_C_Neck` | `(1.000, 0.000, 0.000)` | `(-0.000, -0.011, 1.000)` | `(0.000, -1.000, -0.011)` | `(-0.000, 0.027, 1.557)` |
| `J_Bip_L_Shoulder` | `J_Bip_C_UpperChest` | `(-0.141, -0.000, -0.990)` | `(0.990, -0.000, -0.141)` | `(-0.000, -1.000, 0.000)` | `(0.025, 0.029, 1.436)` |
| `J_Bip_L_UpperArm` | `J_Bip_L_Shoulder` | `(-0.000, -0.000, -1.000)` | `(1.000, -0.000, -0.000)` | `(-0.000, -1.000, 0.000)` | `(0.153, 0.029, 1.418)` |
| `J_Bip_L_LowerArm` | `J_Bip_L_UpperArm` | `(-0.000, -0.000, -1.000)` | `(1.000, 0.000, -0.000)` | `(0.000, -1.000, 0.000)` | `(0.373, 0.029, 1.418)` |
| `J_Bip_L_Hand` | `J_Bip_L_LowerArm` | `(-0.000, -0.000, -1.000)` | `(1.000, 0.000, -0.000)` | `(0.000, -1.000, 0.000)` | `(0.623, 0.029, 1.418)` |
| `J_Bip_R_Shoulder` | `J_Bip_C_UpperChest` | `(-0.141, 0.000, 0.990)` | `(-0.990, -0.000, -0.141)` | `(0.000, -1.000, 0.000)` | `(-0.025, 0.029, 1.436)` |
| `J_Bip_R_UpperArm` | `J_Bip_R_Shoulder` | `(-0.000, 0.000, 1.000)` | `(-1.000, -0.000, -0.000)` | `(0.000, -1.000, 0.000)` | `(-0.153, 0.029, 1.418)` |
| `J_Bip_R_LowerArm` | `J_Bip_R_UpperArm` | `(-0.000, 0.000, 1.000)` | `(-1.000, -0.000, -0.000)` | `(0.000, -1.000, 0.000)` | `(-0.373, 0.029, 1.418)` |
| `J_Bip_R_Hand` | `J_Bip_R_LowerArm` | `(-0.000, 0.000, 1.000)` | `(-1.000, -0.000, -0.000)` | `(0.000, -1.000, 0.000)` | `(-0.623, 0.029, 1.418)` |
| `J_Bip_L_UpperLeg` | `J_Bip_C_Hips` | `(-1.000, 0.000, 0.000)` | `(-0.000, 0.021, -1.000)` | `(-0.000, -1.000, -0.021)` | `(0.085, 0.000, 0.973)` |
| `J_Bip_L_LowerLeg` | `J_Bip_L_UpperLeg` | `(-1.000, -0.000, 0.000)` | `(-0.000, 0.066, -0.998)` | `(0.000, -0.998, -0.066)` | `(0.085, 0.009, 0.585)` |
| `J_Bip_L_Foot` | `J_Bip_L_LowerLeg` | `(1.000, 0.000, 0.000)` | `(0.000, -1.000, -0.005)` | `(0.000, 0.005, -1.000)` | `(0.085, 0.036, 0.129)` |
| `J_Bip_L_ToeBase` | `J_Bip_L_Foot` | `(1.000, 0.000, -0.000)` | `(-0.000, -1.000, -0.010)` | `(-0.000, 0.010, -1.000)` | `(0.085, -0.101, 0.051)` |
| `J_Bip_R_UpperLeg` | `J_Bip_C_Hips` | `(-1.000, 0.000, -0.000)` | `(0.000, 0.021, -1.000)` | `(-0.000, -1.000, -0.021)` | `(-0.085, 0.000, 0.973)` |
| `J_Bip_R_LowerLeg` | `J_Bip_R_UpperLeg` | `(-1.000, -0.000, 0.000)` | `(-0.000, 0.066, -0.998)` | `(0.000, -0.998, -0.066)` | `(-0.085, 0.009, 0.585)` |
| `J_Bip_R_Foot` | `J_Bip_R_LowerLeg` | `(1.000, 0.000, 0.000)` | `(0.000, -1.000, -0.005)` | `(0.000, 0.005, -1.000)` | `(-0.085, 0.036, 0.129)` |
| `J_Bip_R_ToeBase` | `J_Bip_R_Foot` | `(1.000, 0.000, -0.000)` | `(-0.000, -1.000, -0.010)` | `(-0.000, 0.010, -1.000)` | `(-0.085, -0.101, 0.051)` |

## Core Bone Local Rotation Axes (`HERO_FEMALE` Rest Pose, Armature Space)

| Bone | Parent | Local X | Local Y (Bone Dir) | Local Z | Head (m) |
| --- | --- | --- | --- | --- | --- |
| `Root` | `None` | `(1.000, 0.000, -0.000)` | `(-0.000, 0.000, 1.000)` | `(0.000, -1.000, 0.000)` | `(0.000, 0.000, 0.000)` |
| `J_Bip_C_Hips` | `Root` | `(1.000, 0.000, 0.000)` | `(-0.000, -0.126, 0.992)` | `(0.000, -0.992, -0.126)` | `(0.000, -0.004, 0.966)` |
| `J_Bip_C_Spine` | `J_Bip_C_Hips` | `(1.000, 0.000, 0.000)` | `(0.000, -0.151, 0.989)` | `(0.000, -0.989, -0.151)` | `(-0.000, -0.016, 1.017)` |
| `J_Bip_C_Chest` | `J_Bip_C_Spine` | `(1.000, 0.000, -0.000)` | `(-0.000, 0.122, 0.993)` | `(0.000, -0.993, 0.122)` | `(0.000, -0.019, 1.129)` |
| `J_Bip_C_UpperChest` | `J_Bip_C_Chest` | `(1.000, 0.000, -0.000)` | `(0.000, 0.332, 0.943)` | `(0.000, -0.943, 0.332)` | `(-0.000, -0.004, 1.235)` |
| `J_Bip_C_Neck` | `J_Bip_C_UpperChest` | `(1.000, 0.000, 0.000)` | `(-0.000, -0.119, 0.993)` | `(0.000, -0.993, -0.119)` | `(-0.000, 0.033, 1.366)` |
| `J_Bip_C_Head` | `J_Bip_C_Neck` | `(1.000, 0.000, 0.000)` | `(-0.000, -0.011, 1.000)` | `(0.000, -1.000, -0.011)` | `(0.000, 0.024, 1.439)` |
| `J_Bip_L_Shoulder` | `J_Bip_C_UpperChest` | `(-0.141, 0.000, -0.990)` | `(0.990, -0.000, -0.141)` | `(-0.000, -1.000, -0.000)` | `(0.021, 0.025, 1.339)` |
| `J_Bip_L_UpperArm` | `J_Bip_L_Shoulder` | `(0.000, 0.000, -1.000)` | `(1.000, -0.000, 0.000)` | `(-0.000, -1.000, -0.000)` | `(0.095, 0.025, 1.329)` |
| `J_Bip_L_LowerArm` | `J_Bip_L_UpperArm` | `(-0.000, -0.000, -1.000)` | `(1.000, 0.000, 0.000)` | `(0.000, -1.000, 0.000)` | `(0.312, 0.025, 1.329)` |
| `J_Bip_L_Hand` | `J_Bip_L_LowerArm` | `(-0.000, -0.000, -1.000)` | `(1.000, 0.000, 0.000)` | `(0.000, -1.000, 0.000)` | `(0.517, 0.025, 1.329)` |
| `J_Bip_R_Shoulder` | `J_Bip_C_UpperChest` | `(-0.141, -0.000, 0.990)` | `(-0.990, -0.000, -0.141)` | `(0.000, -1.000, -0.000)` | `(-0.021, 0.025, 1.339)` |
| `J_Bip_R_UpperArm` | `J_Bip_R_Shoulder` | `(0.000, -0.000, 1.000)` | `(-1.000, -0.000, 0.000)` | `(0.000, -1.000, -0.000)` | `(-0.095, 0.025, 1.329)` |
| `J_Bip_R_LowerArm` | `J_Bip_R_UpperArm` | `(-0.000, 0.000, 1.000)` | `(-1.000, -0.000, -0.000)` | `(0.000, -1.000, 0.000)` | `(-0.312, 0.025, 1.329)` |
| `J_Bip_R_Hand` | `J_Bip_R_LowerArm` | `(-0.000, 0.000, 1.000)` | `(-1.000, -0.000, -0.000)` | `(-0.000, -1.000, 0.000)` | `(-0.517, 0.025, 1.329)` |
| `J_Bip_L_UpperLeg` | `J_Bip_C_Hips` | `(-1.000, 0.000, 0.000)` | `(-0.000, 0.021, -1.000)` | `(-0.000, -1.000, -0.021)` | `(0.074, 0.000, 0.927)` |
| `J_Bip_L_LowerLeg` | `J_Bip_L_UpperLeg` | `(-1.000, -0.000, 0.000)` | `(-0.000, 0.066, -0.998)` | `(0.000, -0.998, -0.066)` | `(0.074, 0.009, 0.547)` |
| `J_Bip_L_Foot` | `J_Bip_L_LowerLeg` | `(1.000, 0.000, 0.000)` | `(0.000, -1.000, -0.005)` | `(0.000, 0.005, -1.000)` | `(0.074, 0.034, 0.112)` |
| `J_Bip_L_ToeBase` | `J_Bip_L_Foot` | `(1.000, 0.000, -0.000)` | `(-0.000, -1.000, -0.010)` | `(-0.000, 0.010, -1.000)` | `(0.074, -0.068, 0.050)` |
| `J_Bip_R_UpperLeg` | `J_Bip_C_Hips` | `(-1.000, 0.000, 0.000)` | `(-0.000, 0.021, -1.000)` | `(-0.000, -1.000, -0.021)` | `(-0.074, 0.000, 0.927)` |
| `J_Bip_R_LowerLeg` | `J_Bip_R_UpperLeg` | `(-1.000, -0.000, 0.000)` | `(-0.000, 0.066, -0.998)` | `(0.000, -0.998, -0.066)` | `(-0.074, 0.009, 0.547)` |
| `J_Bip_R_Foot` | `J_Bip_R_LowerLeg` | `(1.000, 0.000, 0.000)` | `(0.000, -1.000, -0.005)` | `(0.000, 0.005, -1.000)` | `(-0.074, 0.034, 0.112)` |
| `J_Bip_R_ToeBase` | `J_Bip_R_Foot` | `(1.000, 0.000, -0.000)` | `(0.000, -1.000, -0.010)` | `(-0.000, 0.010, -1.000)` | `(-0.074, -0.068, 0.050)` |

## Full Core Bone List (Shared)

```text
Root
J_Bip_C_Hips
J_Bip_C_Spine
J_Bip_C_Chest
J_Bip_C_UpperChest
J_Bip_C_Neck
J_Bip_C_Head
J_Bip_L_Shoulder
J_Bip_L_UpperArm
J_Bip_L_LowerArm
J_Bip_L_Hand
J_Bip_L_Index1
J_Bip_L_Index2
J_Bip_L_Index3
J_Bip_L_Little1
J_Bip_L_Little2
J_Bip_L_Little3
J_Bip_L_Middle1
J_Bip_L_Middle2
J_Bip_L_Middle3
J_Bip_L_Ring1
J_Bip_L_Ring2
J_Bip_L_Ring3
J_Bip_L_Thumb1
J_Bip_L_Thumb2
J_Bip_L_Thumb3
J_Bip_R_Shoulder
J_Bip_R_UpperArm
J_Bip_R_LowerArm
J_Bip_R_Hand
J_Bip_R_Index1
J_Bip_R_Index2
J_Bip_R_Index3
J_Bip_R_Little1
J_Bip_R_Little2
J_Bip_R_Little3
J_Bip_R_Middle1
J_Bip_R_Middle2
J_Bip_R_Middle3
J_Bip_R_Ring1
J_Bip_R_Ring2
J_Bip_R_Ring3
J_Bip_R_Thumb1
J_Bip_R_Thumb2
J_Bip_R_Thumb3
J_Bip_L_UpperLeg
J_Bip_L_LowerLeg
J_Bip_L_Foot
J_Bip_L_ToeBase
J_Bip_R_UpperLeg
J_Bip_R_LowerLeg
J_Bip_R_Foot
J_Bip_R_ToeBase
```
