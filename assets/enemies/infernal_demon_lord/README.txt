================================================================================
BOSS DEMO PACK  (1 rigged & animated 3D boss)
Version 1.0  (2026-12-18)
Made by Natan
Made by Natan
================================================================================

This is the FREE DEMO of the Boss Pack: 1 boss (Infernal Demon Lord) with all 17 animations.
The full Boss Pack contains 5 bosses: Infernal Demon Lord, Frost Colossus, Drakon Overlord,
Magma Drake and Thunder Behemoth.

1 stylized, high-detail fantasy boss in GLB and FBX for Unity, Unreal Engine, Godot and
Blender, with its own 2048 px texture, a Mixamo-style skeleton and 17 ready-made animation
clips inside the file.
(The model is AI-generated with Tripo and finished in Blender: scaled, oriented,
floor-fitted and exported.)

--------------------------------------------------------------------------------
1. CONTENTS
--------------------------------------------------------------------------------
/GLB/        infernal_demon_lord.glb (skeleton + skinned mesh + 17 clips + texture)
/FBX/        infernal_demon_lord.fbx (same content, texture embedded)
/Textures/   infernal_demon_lord_basecolor.jpg (2048 x 2048)
/Previews/   a front render, a 3/4 render and an animated preview GIF
README.txt, LICENSE.txt

  Name                 File                   Height   Triangles
  Infernal Demon Lord  infernal_demon_lord    3.2 m    39,874
  Crimson horned demon, molten cracks, spiked obsidian armour.

--------------------------------------------------------------------------------
2. TECHNICAL SPECIFICATIONS
--------------------------------------------------------------------------------
- Scale:     1 unit = 1 metre. Height 3.2 m (big on purpose).
- Pivot:     bottom-centre; feet on the ground (lowest point of the rest pose at 0).
- Facing:    front faces -Y in Blender (= +Z in glTF). Y-up in GLB and FBX.
- Pose:      A-pose in rest pose.
- Skeleton:  65 bones, Mixamo naming (mixamorig:Hips, mixamorig:Spine ...), Tripo
             auto-rig (biped). One skinned mesh.
- Texture:   one 2048 x 2048 base-colour .jpg, embedded in GLB and FBX. No PBR
             maps (no normal / roughness / metallic maps). Glow effects are painted
             into the texture (no emissive map).
- Mesh:      about 39,900 triangles.
- Animation: 17 clips at 24 fps, stored as separate clips/takes:

  Clip name           Length   Use
  idle                15.3 s   idle loop
  walk                 2.3 s   walk loop
  run                  1.2 s   move / charge loop
  jump                 2.2 s   jump
  attack_01            2.2 s   attack variant 1 (punch combo)
  attack_02            2.8 s   attack variant 2 (punch combo)
  attack_03            2.6 s   attack variant 3 (punch combo)
  attack_kick_01       2.5 s   attack variant 4 (heavy kick)
  attack_kick_02       1.4 s   attack variant 5 (quick kick)
  hit_01               1.3 s   hit reaction (body)
  hit_02               1.8 s   hit reaction (head)
  death                5.6 s   death (falls and stays lying)
  defeated_standing    8.5 s   standing "defeated" pose (alternative to death)
  roar_01              3.5 s   roar / enrage
  roar_02              2.2 s   roar / enrage (short)
  special_cast         5.4 s   special / charge-up attack
  victory              5.7 s   victory pose

- Floor fit: every clip was lifted so its lowest point does not sink below the floor.

--------------------------------------------------------------------------------
3. ANIMATION NOTES (please read)
--------------------------------------------------------------------------------
- The clips are Tripo's preset biped animations (Mixamo-style), retargeted onto the
  boss. They are generic humanoid motions (boxing, kicking, angry gestures), not
  hand-made monster animations: they look best at game camera distance. The boss
  holds no weapon.
- attack_01-03 are boxing combos from a guarded stance; attack_kick_01/02 are the
  strongest hits. roar_01/02 are angry gestures (the mouth does not open: no facial
  animation). special_cast is a spell-cast motion.
- Root motion: the clips keep the movement of the Hips bone. walk and run travel
  forward. Strip the Hips root motion in your engine if you want in-place movement.
- Big shoulder armour, spikes and horns can intersect the arms or neck in extreme poses
  (for example arms fully raised in victory).
- The boss has no wings, no extra limbs and no separate tail/cloth/jaw bones.

--------------------------------------------------------------------------------
4. CHECKED
--------------------------------------------------------------------------------
The GLB and FBX were re-imported in Blender: 1 armature with 65 bones, 17 clips,
texture present.

--------------------------------------------------------------------------------
5. LICENSE & USAGE RIGHTS
--------------------------------------------------------------------------------
See LICENSE.txt. Use in unlimited personal and commercial projects; do not resell or
redistribute the raw files. Credit is not required, but always appreciated!

Made by Natan
================================================================================
