================================================================================
HAND PAINTED ROCKS & CLIFFS
18 stylized rocks, boulders and cliff pieces, 6 painted stone types
================================================================================

Thank you for downloading Hand Painted Rocks & Cliffs, part of the Hand Painted
series. Cliff faces, a natural arch, boulders, rock piles, slabs, a stepping
path and small scatter pieces. Every model has its own hand-painted textures,
with each flat plane painted as one shape, pale highlights along the ridges and
darker crevices, in six stone types.

--------------------------------------------------------------------------------
WHAT'S INCLUDED
--------------------------------------------------------------------------------
Models/GLB/   18 x .glb, one per model, Limestone textures embedded
              + Rocks_and_Cliffs_All.glb (all 18 in a row)
Models/FBX/   18 x .fbx, one per model
              + Rocks_and_Cliffs_All.fbx
Textures/     One folder per model, 7 PNG maps each (1024 x 1024):
                <Model>_<Stone>_Albedo.png    x 6 stone types
                <Model>_ORM.png               shared by all stone types
              Stones: Limestone, Sandstone, Slate, Terracotta, Basalt, Mossy
Source/       Hand_Painted_Rocks_and_Cliffs.blend (Blender 5.3)
              All 18 models with six ready materials each
              (M_<Model>_Limestone ... M_<Model>_Mossy), textures linked from
              ../Textures.
Previews/     Listing images and turntable GIFs.

--------------------------------------------------------------------------------
TEXTURE MAPS (per model)
--------------------------------------------------------------------------------
_Albedo.png    Base colour (sRGB). Each plane painted with soft brush strokes,
               lit from above, pale broken highlights along the sharp ridges
               and darker crevices. Mossy has moss painted on the upper faces.
_ORM.png       Linear. R = ambient occlusion, G = roughness, B = metallic (0).
               Fully matte stone (roughness about 0.95).

The light and shade are painted in, so no normal map is needed. To change the
stone, swap the Albedo map for another stone of the same model; the ORM map
stays the same.

--------------------------------------------------------------------------------
ENGINE NOTES
--------------------------------------------------------------------------------
- 1 material per model, so 1 draw call each.
- Real-world scale in metres. Pivot at the centre of the base, at the origin.
- Bases sit on Z = 0 (the wide ledge sinks up to 12 cm below it so it beds
  into the ground).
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
Rock_Arch_Natural          1,020   6.04 x 2.00 x 3.40
Rock_Boulder_Angular         318   2.05 x 1.51 x 1.50
Rock_Boulder_Hero            536   2.16 x 1.67 x 1.30
Rock_Boulder_Wide            310   2.57 x 1.53 x 1.09
Rock_Cliff_Front_Corner      880   5.03 x 4.38 x 3.53
Rock_Cliff_Front_Tall      1,126   6.04 x 3.16 x 4.11
Rock_Cliff_Ledge_Wide        658   5.07 x 2.60 x 2.16
Rock_Flat_Platform           312   2.68 x 1.92 x 0.49
Rock_Monolith_Pillar         494   2.56 x 1.45 x 3.16
Rock_Pebble_Scatter          720   1.25 x 0.74 x 0.22
Rock_Pile_Large            1,222   3.86 x 2.80 x 1.83
Rock_Pile_Medium             842   2.67 x 2.09 x 1.15
Rock_Pile_Rubble             882   2.01 x 1.52 x 0.66
Rock_Shelf_Overhang          502   2.88 x 1.41 x 1.62
Rock_Slab_Stacked            658   2.57 x 1.60 x 1.06
Rock_Small_Trio              498   1.77 x 0.99 x 0.51
Rock_Spire_Cluster           578   2.00 x 1.28 x 1.88
Rock_Stepping_Path           590   2.61 x 0.98 x 0.23
Total                     12,146

--------------------------------------------------------------------------------
LICENSE
--------------------------------------------------------------------------------
You may use these assets in personal and commercial games and projects,
modified or unmodified. You may not resell or redistribute the assets
themselves, on their own or as part of another asset pack.
