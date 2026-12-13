# Godot RTS Map Generator

Standalone Godot 4 procedural terrain and resource generator extracted from an RTS game.

## Features
- Seeded heightfields, mountain borders and flattened player starts.
- Grassland, desert, forest and snow presets (height profiles, preview palettes and forest/desert tree counts).
- Adjustable map size (104–512 tiles), 1–4 players and resource density.
- Optional rotational terrain and resource symmetry for 2 or 4 players.
- Interactive preview with zoom, generation timing and JSON export.
- Terrain interpolation, slope and building footprint checks.

## Quick start
Import `project.godot` in Godot 4 and press F5. Controls from left to right: seed, map size, players, biome, density, symmetry, Generate. Seed 0 selects a random seed. Export JSON saves the heightfield and map metadata.

Copy `addons/rts_map_generator` into another Godot project to use the generator classes. The optional editor plugin opens the demo when installed.

```gdscript
var map := RTSMapGenerator.new()
map.map_tiles = 160
map.biome = "forest"
map.resource_density = 1.25
map.symmetric = true
map.generate(2, 12345)
print(map.height_at(0, 0))
print(map.to_dictionary())
```

## Limitations
Placement is best effort; density is a target, not a guaranteed count. Symmetric mode may reject deposits that cannot be placed as a complete rotational group; it does not guarantee competitive balance. Three-player symmetry is not supported. Biomes are presets, not complete ecological simulations. JSON schema version 1 uses row-major heights and XYZ world positions. This is a data generator, not a navigation mesh or 3D renderer.

## Testing
The original 0.1 demo was opened successfully in Godot 4.8 by the project owner. Version 0.2 requires runtime validation. Test repeated nonzero seeds, all biomes, 104 and 512 tiles, 2/4 player symmetry, zoom and JSON export. No performance benchmark is claimed.
