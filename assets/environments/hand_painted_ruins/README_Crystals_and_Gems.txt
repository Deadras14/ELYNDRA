================================================================================
HAND PAINTED CRYSTALS & GEMS
20 stylized crystal formations and cut gems, 6 painted colourways
================================================================================

Thank you for downloading Hand Painted Crystals & Gems, the first pack in the
Hand Painted series. Crystal walls, spires, clusters, an arch, floating shards,
cut gems and small scatter pieces. Every model has its own hand-painted
textures, with painted edge highlights that follow its facets, in six colours.

--------------------------------------------------------------------------------
WHAT'S INCLUDED
--------------------------------------------------------------------------------
Models/GLB/   20 x .glb, one per model, Glacial Ice textures embedded
              + Crystals_and_Gems_All.glb (all 20 in a row)
Models/FBX/   20 x .fbx, one per model
              + Crystals_and_Gems_All.fbx
Textures/     One folder per model, 13 PNG maps each (1024 x 1024 for the
              large pieces, 512 x 512 for gems and small pieces):
                <Model>_<Colour>_Albedo.png    x 6 colourways
                <Model>_<Colour>_Emissive.png  x 6 colourways
                <Model>_ORM.png                shared by all colourways
              Colours: Ice (Glacial Ice), Jade, Sapphire, Ruby, Amber, Amethyst
Source/       Hand_Painted_Crystals_and_Gems.blend (Blender 5.3)
              All 20 models with six ready materials each
              (M_<Model>_Ice ... M_<Model>_Amethyst), textures linked from
              ../Textures.
Previews/     Listing images.

--------------------------------------------------------------------------------
TEXTURE MAPS (per model)
--------------------------------------------------------------------------------
_Albedo.png    Base colour (sRGB). Painted facets with a light and a shadow
               side, soft brush strokes, a deep-to-light gradient from root
               to tip and painted highlights along every outer edge.
_ORM.png       Linear. R = ambient occlusion, G = roughness, B = metallic (0).
               Facets are glossy so they catch the light like cut stone; the
               edges are glossier still.
_Emissive.png  Emission (sRGB). A soft glow along the edges and at the tips,
               made for an emission strength of 1. Turn it up or down to taste.

The lighting is painted in, so no normal map is needed. To change colour, swap
the Albedo and Emissive maps for another colour of the same model; the ORM
map stays the same.

--------------------------------------------------------------------------------
ENGINE NOTES
--------------------------------------------------------------------------------
- 1 material per model, so 1 draw call each.
- Real-world scale in metres. Pivot at the centre of the base.
- Crystal bases sink 4 to 10 cm below Z = 0 so they sit into the ground
  without gaps. Gems rest on Z = 0. Crystal_Floating_Set hovers above it.
- GLB: drop in and go (Godot, Unity with glTFast, Three.js, Blender).
- FBX: the material is named M_<Model>_Ice. Assign the maps from
  Textures/<Model>/ (Albedo, ORM, Emissive) in your engine.
- Godot: use the ORM map for AO / Roughness / Metallic with the channels above.
- Unity (URP Lit): albedo -> Base Map, emissive -> Emission. Roughness is
  in the ORM green channel (Unity reads smoothness, so invert it).
- Unreal: albedo -> Base Color, ORM R/G/B -> AO / Roughness / Metallic,
  emissive -> Emissive Color.

--------------------------------------------------------------------------------
MODEL LIST
--------------------------------------------------------------------------------
Model                       Tris   Size W x D x H (m)
Crystal_Shard_Small_A         96   0.29 x 0.29 x 0.86
Crystal_Shard_Small_B         92   0.46 x 0.43 x 0.72
Crystal_Shard_Medium_A       180   0.69 x 0.49 x 1.54
Crystal_Cluster_Small_A      324   0.81 x 0.74 x 1.25
Crystal_Cluster_Small_B      414   1.03 x 0.73 x 0.99
Crystal_Cluster_Medium_A     660   1.40 x 1.07 x 1.98
Crystal_Cluster_Medium_B     512   1.11 x 1.13 x 1.70
Crystal_Spire_Large          922   2.02 x 1.66 x 3.25
Crystal_Wall_Segment_A       888   2.85 x 1.36 x 2.66
Crystal_Wall_Segment_B       540   2.13 x 1.05 x 2.32
Crystal_Floating_Set         340   0.92 x 0.61 x 1.27
Crystal_Outcrop_Arch         674   2.66 x 1.10 x 2.28
Gem_Cut_Diamond              124   0.40 x 0.38 x 0.35
Gem_Cut_HexPrism             116   0.30 x 0.23 x 0.42
Gem_Cut_Teardrop             144   0.30 x 0.21 x 0.43
Gem_Cut_Shield               100   0.30 x 0.16 x 0.45
Gem_Cut_Octahedron            44   0.31 x 0.32 x 0.37
Crystal_Tiny_Nugget_A        208   0.38 x 0.30 x 0.39
Crystal_Tiny_Nugget_B        268   0.35 x 0.32 x 0.47
Crystal_Tiny_Fan             344   0.44 x 0.24 x 0.53
Total                      6,990

--------------------------------------------------------------------------------
LICENSE
--------------------------------------------------------------------------------
You may use these assets in personal and commercial games and projects,
modified or unmodified. You may not resell or redistribute the assets
themselves, on their own or as part of another asset pack.
