================================================================================
HAND PAINTED RUINS & STONE
31 stylized ruin pieces and loose stones, 6 painted stone types
================================================================================

Thank you for downloading Hand Painted Ruins & Stone, part of the Hand Painted
series. Broken and whole walls, arches, a doorway, pillars, stairs, floors, a
tower stump, a well, an obelisk, graves, an altar, rubble and loose blocks.
Every piece is one solid low poly mesh shaped as separate bevelled stones, with
its own hand-painted textures in six stone types.

--------------------------------------------------------------------------------
WHAT'S INCLUDED
--------------------------------------------------------------------------------
Models/GLB/   31 x .glb, one per model, Limestone textures embedded
              + Ruins_and_Stone_All.glb (all 31 in a grid)
Models/FBX/   31 x .fbx, one per model
              + Ruins_and_Stone_All.fbx
Textures/     One folder per model, 7 PNG maps each (1024 x 1024 for the big
              pieces, 512 x 512 for the small ones):
                <Model>_<Stone>_Albedo.png    x 6 stone types
                <Model>_ORM.png               shared by all stone types
              Stones: Limestone, Sandstone, Slate, Terracotta, Basalt, Mossy
Source/       Hand_Painted_Ruins_and_Stone.blend (Blender 5.3)
              All 31 models with six ready materials each
              (M_<Model>_Limestone ... M_<Model>_Mossy), textures linked from
              ../Textures.
Previews/     Listing images and turntable GIFs.

--------------------------------------------------------------------------------
TEXTURE MAPS (per model)
--------------------------------------------------------------------------------
_Albedo.png    Base colour (sRGB). Each stone face painted with soft brush
               strokes, lit from above, pale broken highlights along the stone
               edges and darker joints. Mossy has moss patches on the upper
               faces.
_ORM.png       Linear. R = ambient occlusion, G = roughness, B = metallic (0).
               Fully matte stone (roughness about 0.95).

The light and shade are painted in, so no normal map is needed. To change the
stone, swap the Albedo map for another stone of the same model; the ORM map
stays the same.

--------------------------------------------------------------------------------
ENGINE NOTES
--------------------------------------------------------------------------------
- Each piece is a single closed mesh: no loose or floating parts, no faces
  hidden inside, open only underneath where it meets the ground.
- 1 material per model, so 1 draw call each.
- Real-world scale in metres. Pivot at the centre of the base, at the origin.
  Bases sit on Z = 0. Walls are 0.6 m thick, on a 0.52 m stone course.
- GLB: drop in and go (Godot, Unity with glTFast, Three.js, Blender).
- FBX: the material is named M_<Model>_Limestone. Assign the maps from
  Textures/<Model>/ (Albedo, ORM) in your engine.
- Godot: use the ORM map for AO / Roughness / Metallic with the channels above.
- Unity (URP Lit): albedo -> Base Map. Roughness is in the ORM green channel
  (Unity reads smoothness, so invert it).
- Unreal: albedo -> Base Color, ORM R/G/B -> AO / Roughness / Metallic.

--------------------------------------------------------------------------------
MODEL LIST
--------------------------------------------------------------------------------
Model                       Tris   Size W x D x H (m)
Ruin_Altar                   230   2.10 x 1.25 x 0.96
Ruin_Arch_Broken             924   3.76 x 0.86 x 4.00
Ruin_Arch_Intact             996   3.76 x 0.86 x 4.00
Ruin_Block_Broken             54   0.68 x 0.60 x 0.42
Ruin_Block_Large              54   0.85 x 0.60 x 0.42
Ruin_Block_Pair              138   0.92 x 0.67 x 0.77
Ruin_Block_Small              54   0.50 x 0.42 x 0.34
Ruin_Doorway                 689   2.94 x 0.92 x 2.88
Ruin_Floor_Slabs             699   3.21 x 2.41 x 0.18
Ruin_Grave_Broken            174   1.01 x 1.18 x 0.63
Ruin_Grave_Pointed           118   0.90 x 0.50 x 1.23
Ruin_Grave_Round             149   0.95 x 0.50 x 1.13
Ruin_Obelisk                 336   1.40 x 1.40 x 3.65
Ruin_Pillar_Broken           332   0.96 x 0.96 x 1.60
Ruin_Pillar_Drum             106   0.72 x 0.59 x 0.58
Ruin_Pillar_Fallen           432   3.21 x 1.03 x 0.58
Ruin_Pillar_Intact           608   0.96 x 0.96 x 3.40
Ruin_Platform              1,113   3.21 x 3.01 x 0.60
Ruin_Plinth_Broken           195   1.15 x 1.15 x 1.28
Ruin_Rubble_Pile             698   1.85 x 2.04 x 1.28
Ruin_Rubble_Scatter          379   1.17 x 1.12 x 0.38
Ruin_Stairs_Broken           986   2.40 x 2.52 x 1.32
Ruin_Stairs_Intact           789   2.00 x 2.10 x 1.10
Ruin_Tower_Stump           2,745   3.01 x 3.03 x 2.59
Ruin_Wall_Broken           1,304   4.01 x 0.63 x 2.22
Ruin_Wall_Corner           2,112   3.32 x 2.92 x 2.60
Ruin_Wall_End              1,774   3.92 x 1.04 x 3.20
Ruin_Wall_Low                394   3.01 x 0.58 x 1.10
Ruin_Wall_Straight         1,740   4.10 x 0.74 x 2.28
Ruin_Wall_Window           2,082   4.01 x 0.72 x 3.12
Ruin_Well                  1,364   1.67 x 1.82 x 0.94
Total                     23,768

--------------------------------------------------------------------------------
LICENSE
--------------------------------------------------------------------------------
You may use these assets in personal and commercial games and projects,
modified or unmodified. You may not resell or redistribute the assets
themselves, on their own or as part of another asset pack.
