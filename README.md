# Crackshot

An original first-person Godot prototype about carrying one super-weapon window across an entire arsenal. Made for desktop web play with mouse and keyboard.

**[Web build and downloads](https://github.com/Unborne-Fetus/Crackshot/actions/workflows/web.yml)**. The `crackshot-web` artifact can be served locally; public GitHub Pages hosting is optional.

## Field Test 04 (v0.4.0)

Four rebuilt weapon silhouettes and animated reloads, distance-based footfalls, lean controls, and a lower impact grenade arc. The active build version is shown in the top-left HUD. Widescreen and ultrawide viewports expand the range without stretching the image or moving HUD elements away from their corners.

- Walk, sprint, crouch, slide and double-jump with aim independent of locomotion. Crouch while sprinting to slide; clear the low passage before standing.
- Shotgun, full-auto, pistol, and long-range rifle. Reload magazines with unlimited reserve ammo. Press F for a one-hit melee KO from touching distance without unequipping your gun. The pistol super locks onto unobstructed targets in the field of view.
- Activate an on-demand, timed super. A short animation transforms each gun into a distinct alternate model. Swap weapons to use a different enhanced form on the same countdown. There is no shot cap and neither swapping nor pressing the activation key again refreshes the active window. Supers emphasize their weapons' strengths with tradeoffs, rather than replacing normal gunplay.
- Hold G to preview the path, then release to throw an impact grenade. It can break specially marked arena pieces. Destruction is authored and limited, not a whole-map simulation.
- The expanded range has near, middle and distant targets plus a basic robot adversary. The Pause menu can respawn targets and enemies without resetting your loadout or the breach. Models are original procedural Godot 3D geometry, not imported game assets.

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
| F | Touch-range melee KO |
| Q / E (toggle) | Lean left / right; tap the same key to center |
| 1 / 2 / 3 / 4 | Shotgun / full-auto / pistol / rifle |
| Wheel up/down | Cycle weapons |
| Middle mouse (hold) | Open weapon wheel; point or scroll and release to equip |
| R | Reload |
| Tab | Activate or carry a super (switch weapons with scroll or 1–4) |
| G (hold / release) | Preview / throw impact grenade |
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
mkdir -p build/web
godot --headless --path . --export-release Web build/web/index.html
python3 -m http.server 8080 --directory build/web
```

Open `http://localhost:8080`. Do not double-click the export HTML, as the runtime fetches its files over HTTP.

The GitHub Actions workflow builds and tests Godot, packages the export with content-addressed asset names, saves a `crackshot-web` artifact, and deploys to GitHub Pages when that source is enabled. Run `python3 web/package_export.py build/web build/publish` for the same cache-safe package locally (use an empty destination).
