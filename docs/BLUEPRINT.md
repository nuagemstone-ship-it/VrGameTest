# Blueprint

The contract between workers. The director owns this file. If something here does not work, say so in your report; do not change it yourself.

## Who owns what
| Owner | Files |
|---|---|
| director | `project.godot`, `export_presets.cfg`, CI, `scenes/main.tscn`, `scenes/test_room.tscn`, `docs/BLUEPRINT.md`, `DIRECTION.md` |
| movement-coder | `scripts/player/`, `scenes/player/`, `tests/player_*` |
| gameplay-coder | `scripts/gameplay/`, `scenes/gameplay/`, `shaders/`, `tests/gameplay_*` |
| blender-artist | `art/`, `assets/models/` |
| game-designer | `docs/GAME_PLAN.md`, `docs/PROGRESS.md` |

## Physics layers
1 `world` (every surface you can touch, push off, grip and climb), 2 `loose` (cut pieces), 3 `player` (head and body), 4 `holdable` (knife), 5 `sliceable` (standing plants).
Hands collide with layer 1 only. Anything on layer 1 can be gripped. Moving things on layer 1 carry a gripping hand along.

## Player (movement-coder)
`scenes/player/player.tscn`, root `Player` (`scripts/player/player.gd`, group `player`). Placing it in a scene is all that is needed; it starts XR itself using `scripts/xr_start.gd`.
- `Player.left_hand`, `Player.right_hand`: `PlayerHand`
- `Player.head`: the `XRCamera3D`
- `Player.teleport(to: Transform3D)`: clears all velocity and hand contacts
- `Player.velocity: Vector3`
- signals `launched(speed: float)`, `landed(speed: float)`
- `PlayerHand` signals `planted(point: Vector3, normal: Vector3, speed: float)`, `unplanted()`, `gripped(body: Node3D)`, `ungripped()`
- `PlayerHand.held: Holdable` (null when empty), `PlayerHand.velocity: Vector3` (world space, smoothed), `PlayerHand.pulse(strength: float, seconds: float)` for haptics
- The visible hand stays where it is planted, even if the real hand goes into the wall.
- `scripts/player/feel.gd` (`class_name Feel extends Resource`) with every tuning value, saved to `user://feel.tres`.
- `scenes/player/feel_panel.tscn`: a small panel of physical sliders you drag with your hands. Hidden until both thumbsticks are clicked together.

## Holding things
`scripts/player/holdable.gd`, `class_name Holdable extends Node3D`, written by movement-coder, extended by gameplay-coder.
- `@export var holster: StringName`: `&"chest"` (knife). The holster point follows the body smoothly.
- Reach a holster and squeeze grip to take the item. Let go and it snaps back to its holster, so nothing is ever lost.
- A hand holding an item can still push off surfaces, but cannot grip them.
- Virtual functions: `_on_taken(hand: PlayerHand)`, `_on_stowed()`, `_on_held(hand: PlayerHand, delta: float)` (every physics step while held)
- `@export var grip_offset: Transform3D`: where the item sits in the hand

## Slicing (gameplay-coder)
- `Slicer.slice(mesh: ArrayMesh, plane: Plane, inside: Material) -> Array[ArrayMesh]`: two closed meshes, or empty if the plane misses.
- `Plant` (`scripts/gameplay/plant.gd`): a standing crop on layers 1 and 5, made from a `PlantKind` resource (model, inside colour, stump height, regrow seconds, seed/pickup value). What is cut off becomes a `LoosePiece` on layer 2. What is still rooted regrows.
- `LoosePiece`: a rigid body, sliceable again, collected by itself.
- `Knife` extends `Holdable`.
- `Harvest` (`scripts/gameplay/harvest.gd`), one node in the player's scene tree, made by gameplay-coder. It replaces the bag, and there is no bag anywhere.
  - A piece not cut again for about 1 s and within about 3 m of the player flies along a curve into the nearest hand that is not holding the knife. Pieces go one after another, each with a pop that rises in pitch and a small haptic tick.
  - Carried plants show as small glowing seeds circling that wrist, coloured by kind. Generated in code, no model.
  - Pouring: hold a hand over something in the group `pour_target` (method `accepts(kind: PlantKind) -> int`, `pour(kind: PlantKind) -> void`) and the seeds stream out, no button needed.
  - `counts: Dictionary`, signals `collected(kind, total)`, `poured(kind, target)`.

## Models (blender-artist)
Files are `assets/models/<name>.glb`, metres, -Z forward, origin where it is held or planted. No materials inside: colour is in vertex colours, and Godot adds the toon and outline materials. Models that can be sliced are one closed mesh.
Collision for scenery: add a simplified closed mesh named `<Name>-colonly` (Godot turns it into a static collider).

## Look
`shaders/toon.gdshader` (light in flat bands, multiplies vertex colour) with `shaders/outline.gdshader` as its `next_pass`. No full-screen effects. One shadowed sun on the farm; in the cave, glow is faked with bright unshaded colour and a few small lights without shadows.

## Budget on Quest 3 (targets, unproven until tested)
90 Hz target, 72 Hz minimum. About 300k triangles and 150 draw calls in view. Slicing must not take more than about 2 ms on the main thread, measured on this machine and reported with that caveat.
