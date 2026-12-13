# Godot RTS Map Generator

A standalone Godot 4 procedural terrain and resource generator extracted from an RTS game.

## Features
- Seeded simplex noise heightfield, mountain borders and flattened spawn areas.
- Tree, stone, iron and gold deposits, configurable distribution rules.
- Terrain height interpolation, slope and building footprint checks.
- Adjustable map size (104–512 tiles), 1–4 players.
- Interactive top-down demo with seed, size and player controls.

## Quick start
Import `project.godot` into Godot 4 and press F6 on `demo/demo.tscn` or F5. Blue markers are player starts; green, gray, coral and yellow mark deposits. Seed 0 selects a random seed. For integration, copy `addons/rts_map_generator` into your project and use the classes directly. The optional editor plugin opens the demo scene when it is installed too.

```gdscript
var map := RTSMapGenerator.new()
map.map_tiles = 160
map.generate(2, 12345)
print(map.height_at(0, 0))
print(map.resource_nodes.size())
```

`deposit_rules` is a dictionary of cluster count ranges, amount ranges and radii. Placement is best effort: crowded or steep maps can yield fewer deposits. Spawn placement is radial, not a guarantee of competitive balance. The output is data, not a navigation mesh or 3D terrain renderer.

## Status
Initial extraction; runtime testing in Godot is pending. No original game assets are included. See LICENSE after the owner confirms the proposed license.
