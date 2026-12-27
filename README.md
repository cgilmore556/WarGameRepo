# Desert Valley RTS

Phase 1 of a modern military 3D real-time strategy game for **Godot 4.8** (Forward Plus). Command a desert task force, harvest supplies, build a base, and destroy the enemy Command HQ.

This slice is built for co-op play: a clean main menu, **Easy** and **Normal** difficulty, large HUD buttons, and a pause key.

## Requirements

- Godot **4.8** (Windows editor is the target)
- A GPU that can run Forward Plus

## Run the game

1. Clone the repository:

```bash
git clone https://github.com/cgilmore556/WarGameRepo.git
cd WarGameRepo
```

2. Open Godot 4.8.
3. Click **Import**, select this folder’s `project.godot`, then **Import & Edit**.
4. Press **F5** (or the Play button). The main menu loads first.

From a terminal (if the Godot 4.8 executable is on your PATH):

```bash
godot --path . 
```

## Difficulty

- **Easy** — $2,500 starting funds, faster harvesting, player units have +25% HP and slightly higher damage, slower AI attack waves, large readable UI.
- **Normal** — $1,500 starting funds, balanced economy, mixed-arms AI waves, and base defense.

## Controls

| Action | Input |
| --- | --- |
| Select unit / building | Left-click a friendly unit or building |
| Box-select | Left-click drag |
| Select nearby units of the same type | Double-click a unit |
| Inspect enemy | Left-click enemy with no units selected |
| Move in formation | Left-click or right-click ground while units are selected |
| Attack | Left-click or right-click an enemy unit or building while combat units are selected |
| Harvest | Left-click or right-click a supply field with a Harvester selected |
| Set rally point | Select a production building, right-click ground |
| Attack-Move | `A`, then left-click (or HUD button) |
| Stop | `S` (or HUD button; camera still pans with Down arrow) |
| Deselect | `Esc` (or the Deselect HUD button). `Esc` with nothing selected pauses |
| Snap camera to HQ | `Space` |
| Cancel placement | Right-click or `Esc` |
| Camera pan | `WASD`, arrow keys, middle-mouse drag |
| Camera rotate | `Q` / `E`, or `Alt` + mouse drag |
| Reset camera | `R` or `Home` |
| Camera zoom | Mouse wheel |
| Edge pan | Off by default; toggle in the top bar or Pause menu |
| Minimap pan | Click or drag the minimap |

## How to play

1. Choose Easy or Normal.
2. Your Command HQ starts in the southwest. The enemy HQ is in the northeast.
3. Build a **Supply Depot**, **Barracks**, and **War Factory** from the bottom-right panel. Placement shows a green/red ghost.
4. Harvesters automatically shuttle between supply fields and a depot. You can also right-click a field to assign them.
5. Train infantry, tanks, rocket artillery, and Apache helicopters.
6. Destroy the enemy HQ to win. If your HQ is destroyed, you lose.

## Project layout

```
project.godot
scenes/           Main menu and battlefield
scripts/          Gameplay, AI, UI, autoloads
assets/models/    GLB units, buildings, props
assets/textures/  PBR sand, rock, road, metal, concrete
assets/audio/     Sound effects
ui/               HUD scripts live under scripts/ui
ASSETS_CREDITS.md Asset licenses and sources
```

## Phase 1 contents

- Desert Valley battlefield with sculpted terrain, ridges, supply roads, rocks, and scrub
- Four buildings: Command HQ, Supply Depot, Barracks, War Factory
- Five units: Infantry Squad, Main Battle Tank, Rocket Artillery, Apache, Supply Harvester
- One AI opponent with economy, production, defense, and attack waves
- Classic RTS camera, selection, minimap, and win/loss summary

Asset licenses are listed in `ASSETS_CREDITS.md`.
