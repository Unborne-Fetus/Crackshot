# Crackshot

An original first-person Godot prototype about carrying one super-weapon window across an entire arsenal. Made for desktop web play with mouse and keyboard.

**[Web build and downloads](https://github.com/Unborne-Fetus/Crackshot/actions/workflows/web.yml)**. The `crackshot-web` artifact can be served locally; public GitHub Pages hosting is optional.

## Field Test 11 (v0.11.0)

- Sprint remains **30 mph**. The tutorial and Ashfall Yard lead to a continuous **40-square-mile** alien Basin. Follow surveyed routes across glass plains, violet uplands, chitin reefs, brine and crystal anomalies under a ringed giant. Hold **M** for the biome atlas and nearest settlement, post or anomaly.
- The armed training dummies now follow the familiar safety-test mannequin silhouette: molded orange face and limbs, yellow/black calibration circles, mechanical neck and ribbed waist. They retain separate training carbines. Six melee finishers and seven shot-death animations are unchanged.
- The pistol and Deadlock keep their prior strengths. The shotgun handles close groups and heavy breaches; the automatic interrupts an enemy's windup with three quick hits; the rifle reaches 165 m (about 541 ft) and pierces lined-up targets but not solid cover.
- Terrain, props and encounters stream in spatially; the Web build can reduce 3D render resolution under sustained load without lowering HUD or atlas sharpness.

Four rebuilt weapon silhouettes and animated reloads, distance-based footfalls, movement camera bob (stronger while sprinting), directional dashing, and a lower impact grenade arc. The build version is shown in the pause menu. Range signage uses feet. Widescreen and ultrawide viewports expand the range without stretching the image or moving HUD elements away from their corners.

- Walk, sprint, crouch, slide and double-jump with aim independent of locomotion. Crouch while sprinting to slide; clear the low passage before standing. Shots kick the view up and sideways; crouching and aiming down sights both steady it. Aim stays where recoil moves it until you correct it. Health rapidly recovers after five seconds without a hit. Q dashes; five melee knockouts charge E for a four-second energy shield. The shield blocks damage while leaving your gun usable.
- Shotgun, full-auto, pistol, and long-range rifle. Magazines hold 8 shotgun shells, 40 automatic rounds, 16 pistol rounds, or 6 rifle rounds, with unlimited reserve. Press F near a visible enemy for one of six fast finishers. You cannot take damage during the animation, and your gun stays equipped. The pistol uses a two-handed grip. In its super mode, one trigger press queues a burst across visible targets, taking down Scouts and Sentries in one shot, while armored Heavies take more. Guns deal less damage across longer distances.
- Activate an on-demand, timed super. Your support hand grabs and operates controls to physically alter the same weapon, then reverses the operation when the super ends. Swap weapons to use a different enhanced form on the same countdown. There is no shot cap and neither swapping nor pressing the activation key again refreshes the active window. Supers emphasize their weapons' strengths with tradeoffs, rather than replacing normal gunplay.
- Hold G to preview the longer throw arc, then release to throw. Quickly tap G twice to roll the grenade along the floor. It carries your sprint, slide, or strafe momentum without slowing you, and firearms wait until the grenade leaves your hand. The small grenade icon gains color as it becomes ready. Shots and grenades break only irregular shards near an impact on marked panels. Pistol is low, automatic mid, rifle high, shotgun and grenade full. Untouched sections stay solid, and irregular pieces fall as debris. Grenades also do more damage to nearby enemies. Restart the range to rebuild its walls.
- Start in Pressure Hall. The rear shutter opens as you approach and leads into Sentry Foundry. The far shutter marked CRACKSHOT leads into the extended tutorial. After movement, shooting and breach practice, fight a first live training dummy and work through a covered crash-test dummy drill. Its final shutter exits the facility into Ashfall Yard, an outdoor route with nonliving remnants. The pause menu can respawn targets or enemies in your current area without resetting your loadout or the breach. Models are original procedural Godot 3D geometry, not imported game assets.

## Controls

| Input | Action |
| --- | --- |
| WASD or arrow keys | Move |
| Mouse | Look |
| Shift | Sprint; long guns lower and only the pistol can fire |
| C / Ctrl | Crouch; slide while sprinting |
| Space | Jump; press again in midair to double-jump |
| Left click | Fire |
| Right click (hold) | Aim down sights; scope on the rifle |
| F | Fast close-range finisher, protected during the animation |
| Q | Dash in your input direction, or forward with no input |
| M (hold) | Open the Ashfall Basin field atlas |
| E | Spend five melee kills on a four-second shield you can fire through |
| 1 / 2 / 3 / 4 | Shotgun / full-auto / pistol / rifle |
| Wheel up/down | Cycle weapons |
| Middle mouse (hold) | Open weapon wheel; point or scroll and release to equip |
| R | Reload |
| Tab | Activate or carry a super (switch weapons with scroll or 1–4) |
| G (hold / release) | Preview / throw impact grenade |
| G (double-tap) | Roll grenade across floor |
| Esc | Release the pointer / pause |

## Develop

Open `project.godot` in Godot 4.7.2 with the Compatibility renderer and run the main scene. The Web export uses a single-threaded template for ordinary static hosting, without cross-origin isolation.

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke.gd
godot --headless --path . --script res://tests/movement.gd
godot --headless --path . --script res://tests/foundation.gd
godot --headless --path . --script res://tests/combat_controls.gd
godot --headless --path . --script res://tests/visual_arena.gd
godot --headless --path . --script res://tests/arsenal_models.gd
godot --headless --path . --script res://tests/widescreen.gd
godot --headless --path . --script res://tests/ranges.gd
godot --headless --path . --script res://tests/destruction.gd
godot --headless --path . --script res://tests/grenades.gd
godot --headless --path . --script res://tests/enemy_visibility.gd
godot --headless --path . --script res://tests/enemy_forms.gd
mkdir -p build/web
godot --headless --path . --export-release Web build/web/index.html
python3 -m http.server 8080 --directory build/web
```

Open `http://localhost:8080`. Do not double-click the export HTML, as the runtime fetches its files over HTTP.

The GitHub Actions workflow builds and tests Godot, packages the export with content-addressed asset names, saves a `crackshot-web` artifact, and deploys to GitHub Pages when that source is enabled. Run `python3 web/package_export.py build/web build/publish` for the same cache-safe package locally (use an empty destination).
