# Crackshot

An original first-person Godot prototype about carrying one super-weapon window across an entire arsenal. Made for desktop web play with mouse and keyboard.

**[Web build and downloads](https://github.com/Unborne-Fetus/Crackshot/actions/workflows/web.yml)**. The `crackshot-web` artifact can be served locally; public GitHub Pages hosting is optional.

## Field Test 01

- Walk, sprint, crouch, slide and jump with aim independent of locomotion. Crouch while sprinting to slide; clear the low passage before standing.
- Shotgun, full-auto, pistol, energy melee and long-range weapon. Reload magazines with unlimited reserve ammo.
- Activate an on-demand, timed super. Swap weapons to use a different enhanced form on the same countdown. There is no shot cap and neither swapping nor pressing the activation key again refreshes the active window. Supers emphasize their weapons' strengths with tradeoffs, rather than replacing normal gunplay.
- Throw a grenade to test area damage and break specially marked arena pieces. Destruction is authored and limited, not a whole-map simulation.
- The range has near, middle and distant targets plus a basic robot adversary. Models are original procedural Godot 3D geometry, not imported game assets.

## Controls

| Input | Action |
| --- | --- |
| WASD or arrow keys | Move |
| Mouse | Look |
| Shift | Sprint |
| C / Ctrl | Crouch; slide while sprinting |
| Space | Jump |
| Left click | Fire or melee |
| 1 / 2 / 3 / 4 / 5 | Shotgun / full-auto / pistol / melee / long-range |
| R | Reload |
| Q | Activate or carry a super (switch weapons with 1–5) |
| G | Grenade |
| Esc | Release the pointer / pause |

## Develop

Open `project.godot` in Godot 4.7.2 with the Compatibility renderer and run the main scene. The Web export uses a single-threaded template for ordinary static hosting, without cross-origin isolation.

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke.gd
godot --headless --path . --script res://tests/movement.gd
mkdir -p build/web
godot --headless --path . --export-release Web build/web/index.html
python3 -m http.server 8080 --directory build/web
```

Open `http://localhost:8080`. Do not double-click the export HTML, as the runtime fetches its files over HTTP.

The GitHub Actions workflow builds and tests Godot, exports the browser version, saves a `crackshot-web` artifact, and deploys to GitHub Pages when that source is enabled.
