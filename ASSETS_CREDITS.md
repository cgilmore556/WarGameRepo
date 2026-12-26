# Asset Credits

All third-party assets used in Desert Valley RTS are free for this project under the licenses below. Generated models and synthesized audio created for this repository are original work.

## 3D models

### tevy.dev (CC0 1.0)

Source: [https://tevy.dev](https://tevy.dev)  
License: CC0 1.0 Universal — no attribution required. Credit is given here anyway.

Downloaded as GLB, then meshopt-decoded and dequantized so Godot 4.8 can import them.

- Main Battle Tank
- Tracked Infantry Fighting Vehicle
- Military Utility Vehicle
- Military Guard Tower
- Timber and Sandbag Bunker
- Sandbag Firing Position
- Straight Sandbag Wall
- Sandbag Wall Corner
- Pine Supply Crate
- Granite Boulder
- Half-Buried Boulder
- Large / Medium / Small / Flat Limestone Boulder
- Giant and Young Saguaro Cactus
- Barrel Cactus
- Large Prickly Pear Cactus
- Savanna Thornbush
- Dead Thornbush
- Aircraft Hangar
- Steel Warehouse
- Factory Hall
- Assault Rifle
- Articulated Dump Truck
- Armoured Scrap Truck

### Mint (CC0 1.0)

Source: [https://mint.gg](https://mint.gg)  
License: CC0 1.0 Universal — no attribution required. Credit is given here anyway.

- Realistic Soldier (desert camouflage)
- Soldier in Camouflage Uniform
- Special Forces Soldier
- Attack Helicopter (reference / static)
- Military Barracks Building
- Army Base
- Military Utility 4x4
- Military Truck / Army Cargo Truck
- Armored Personnel Carrier
- Concrete Bunker
- Sandbag Wall Barricade
- Wooden Military Crate
- Military Checkpoint
- Radio Telescope Dish
- Helicopter Landing Pad
- Industrial Metal Warehouse
- Factory Building
- Shipping Container / 40 Foot Shipping Container
- Wooden Pallet
- Portable Generator

### Generated for this project

Original multi-part PBR GLB models created with Python/trimesh for gameplay pieces that needed named moving parts or missing silhouettes:

- Apache attack helicopter (`apache.glb`) with separate main and tail rotors
- Rocket artillery vehicle (`rocket_artillery.glb`) with elevating launcher
- Supply harvester (`harvester.glb`)
- Command HQ (`command_hq.glb`) with rotating radar node
- Supply Depot (`supply_depot.glb`)
- War Factory (`war_factory.glb`) with helipad
- Supply field marker, rally flag, selection ring

These generated models use Poly Haven PBR textures listed below.

## Textures

### Poly Haven (CC0)

Source: [https://polyhaven.com](https://polyhaven.com)  
License: CC0. Poly Haven asks that users be aware of the source; no attribution is required.

1K JPG PBR sets (diffuse, OpenGL normal, roughness, AO):

- `aerial_sand`
- `coast_sand_rocks_02`
- `rock_boulder_dry`
- `aerial_rocks_02`
- `brown_mud_rocks_01`
- `asphalt_02`
- `metal_plate_02`
- `rusty_metal_02`
- `concrete_floor_worn_001`

## Audio

All sound effects in `assets/audio/` were procedurally synthesized for this project (UI clicks, radio confirms, rifle bursts, tank cannon, rocket launch, helicopter rotor loop, explosions, building placement, harvest, victory/defeat stings). They are original and free to use with this game.

## Engine

Godot Engine 4.8 — [https://godotengine.org](https://godotengine.org) — MIT License.
