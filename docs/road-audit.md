# Basin road ride audit

Run from the game checkout after a Godot import. Each line marked `ROAD` records
one independently mounted directional drive, with distance, maximum route
deviation, grounded time, and the last observed blocking contacts. These are
native drives through normal terrain and gate collision, not browser timing
measurements. The controller cruises at about 121 mph and automatically slows when turning.
Pass `--cruise-mph=160` for a top-speed approach where the lane is straight. Enemy collision
is excluded from this infrastructure run; this does not alter the game.

```sh
godot --headless --path . --fixed-fps 60 -s tests/frontier_bidirectional.gd -- --shards=6 --shard=0
```

Run shards 0–5 once each and aggregate the `BIDIRECTIONAL RESULT` lines. All
shards together cover the generated public inter-site links, all tunnel bores,
both arterial axes in each fortress, and both ways around the Meridian
promenade spindle. The same pavement may appear in the link and bore totals.
Within non-fort settlements, the atlas link can extend beyond the physical
end of the asphalt into a plaza or landmark. The audit runs to the matched
baked strip's actual end; it does not attempt to drive through buildings.

Use `--survey` for a grade-only map inspection. Use `--route=LINK_11_14` for a
full replay of a single link, `--route=BORE_02` for a single bore, and
`--direction=0` or `--direction=1` for one direction. For a local regression
only, append a map-coordinate window:

```sh
godot --headless --path . --fixed-fps 60 -s tests/frontier_bidirectional.gd -- \
  --route=LINK_11_14 --window=557.55,4901.13,57
```

`tests/road_fixed_clearance.gd` checks the measured road obstruction points
and verifies nearby arch and sign collisions still work. A grade-only check or
window replay is not equivalent to a full link in the coverage totals.
