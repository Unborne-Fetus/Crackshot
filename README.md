# Crackshot

A single-player first-person quickdraw game built in Godot 4.7.2. Fight five mechanical gunslingers across a frontier town and freight yard, from the first sunset to the last stand.

- **Campaign** starts with Copper. Defeat each rival to unlock the next bounty. Earn one star for winning, another for a 3–0 sweep and another for beating the rival’s target time. Replay unlocked fights on the Bounty Board.
- **Quick Duel** lets you choose any of the five rivals. Choose Classic or one of three challenges. **One Shot** gives you one bullet each round. **Armored** requires headshots. In **Riposte**, dodge the opponent’s shot to unlock your trigger for 420 ms. Win each challenge against each rival to collect all 15 badges.
- **Draw Drill** gives you five draws without return fire. Land all five to record an average.
- **Survival** cycles through the rivals with one life. Each lap gets faster until the minimum reaction window is reached.
- **Crossfire** pits you against two or three rivals at once. The marker tracks the next shooter. Crouch behind a crate or dash when they commit. Chain hits within 720 ms for bonus points. Clear five waves before your third strike.
- **Gallery** gives you 42 seconds to clear five racks of six red plates. Gold centers pay extra. Every four consecutive hits increase the multiplier up to 4×. A miss breaks your chain and hitting blue costs 250 points. Empty cylinders reload automatically in this mode.

Visit the **Gunsmith** to preview six cosmetic finishes for the same pistol. Win a bounty, land five duel headshots, score 4,000 in Gallery, score 1,000 in Crossfire or earn all 15 stars to unlock the five additional finishes.

Career stars, records and preferences save locally on this device. Drill results stay separate from competitive shot accuracy. Options include three difficulty levels, three graphics presets, reduced motion, sensitivity, reticle color and separate volume controls. Choose Lite to reduce shadow and particle costs.

Click or tap to start. In a duel your gun starts holstered and your aim stays below the rival’s boots during **HOLD FIRE**. When **DRAW!** appears, move the mouse up or swipe up on the right, track the opening step and fire. A click on the bell alone puts a round into the dirt. In Classic, one hit wins, an early shot forfeits the round, and a ten-second standoff goes to the Marshal. After the draw you can sidestep a shot, slide, or dash. Watch for the muzzle glint just before the rival shoots. Storm predicts your movement, so change direction late. Hit within 420 ms of dodging a shot for a counter bonus. On Ace, rivals can sidestep before the bell.

Use WASD or arrows to move, Shift to sprint, Ctrl or C to crouch or slide, Q to dash, and Space to jump. Left click fires, right click aims, R reloads, I inspects the pistol, and Esc pauses. Touch players can drag to look and use the on-screen controls.

Run the project normally to open `quickdraw.tscn`. Use the **Quickdraw Web** and **Quickdraw Windows** export presets for standalone builds without the old world. The original scene and full export presets remain for the historical regression suites. [Rye](art/Rye-OFL.txt) and [Barlow Condensed](art/Barlow-OFL.txt) are distributed under the SIL Open Font License.

After importing the project, run the five regression suites with Godot 4.7.2.

```sh
godot --headless --fixed-fps 60 --script tests/quickdraw.gd -- --touch
godot --headless --fixed-fps 60 --script tests/quickdraw_campaign.gd -- --touch
godot --headless --fixed-fps 60 --script tests/quickdraw_arcade.gd -- --touch
godot --headless --fixed-fps 60 --script tests/quickdraw_opening.gd -- --touch
godot --headless --fixed-fps 60 --script tests/quickdraw_save_controls.gd -- --touch
```

**[Web build and downloads](https://github.com/Unborne-Fetus/Crackshot/actions/workflows/web.yml)**. The `crackshot-web` artifact can be served locally; public GitHub Pages hosting is optional.

## Field Test 869 (v0.869.0)

- Added an update button to the Quickdraw title screen; Windows uses the existing updater and Web reloads the latest deployed build.
- Options can wipe the Quickdraw campaign, records and unlocks after confirmation, without touching preferences or legacy saves.

## Field Test 868 (v0.868.0)

- Reworked the opening draw. Start low, lift your aim on the signal and track each rival’s opening move. The first shot is available immediately. Draw Drill builds up from a stationary target to longer sidesteps.
- Added a walk to the mark, weight shifts, hand and hat gestures, draw and recoil poses, moving cloth, armor reactions, victory flourishes and jointed falls. The first-person pistol now clears the belt, rolls into position and settles between shots.
- Added [CC0 material scans and credits](art/quickdraw/SOURCE.md) for wood, rusted steel, linen, leather, rock and desert terrain. Wind moves the grass and carries dust across the street.
- Added a test of immediate and aimed shots against every rival on Rookie, Regular and Ace.

## Field Test 867 (v0.867.0)

- Added One Shot, Armored and Riposte to Quick Duel. Win a match to earn a badge, then take the same challenge to the next rival.
- Added visible chest plating, deflections and a ring around the crosshair that shows how long you have to counter.
- Added a slow-motion close-up for winning shots, headshots and counters in Campaign and Quick Duel. Reduced motion keeps the first-person view.
- Fixed the Gunsmith backdrop and adjusted the touch ammo display on narrow screens.

## Field Test 866 (v0.866.0)

- Added Crossfire and Gallery with physical cover, moving targets, score multipliers, match reports and saved records.
- Added counter shots, headshot bonuses, pre-draw footwork on Ace, reactive rival movement and a dash recovery indicator.
- Added the Gunsmith with six pistol finishes, a 3D preview and career unlocks.
- Updated the marshals’ outfits, lighting, sky, wet ground, impact effects and scenery, including a passing train.
- Reconnected Windows update handling to the Quickdraw launch scene.

## Field Test 865 (v0.865.0)

- Added a five-bounty campaign with saved medals, local records, rank progression, opponent selection, Draw Drill and Survival.
- Rebuilt the street and added a rail yard, five lighting and weather settings, layered ground textures, animated scenery, rival finishes, muzzle warnings and separate music for each opponent.
- Added mouse, keyboard and touch menus, accessibility settings, a field guide and round and match reports.

## Field Test 864 (v0.864.0)

- Replaced the campaign launch with a first-to-three pistol duel. The original six-shot sidearm, first-person movement, aiming, recoil, reloads and touch controls carry over.
- Added randomized draw signals, false starts, dodgeable return fire, fastest-hit timing and instant rematches. Removed weapon swaps, Supers, melee and grenades from play.

## Field Test 863 (v0.863.0)

- Restored the Project Desk upload connection. If the game remembers the retired address, select Start in Continuous Playtest to reconnect. If Project Desk rejects the saved token, get a new one from the pairing page. Previously queued clips stay on this device and can still be exported.

## Field Test 862 (v0.862.0)

- Added an optional High Noon Tricolor treatment under Options → Graphics → Visual Style. Original remains the default. The visual selection saves independently of graphics quality and does not affect gameplay.

## Field Test 861 (v0.861.0)

- The Basin's wilderness now has distinct dirt, turf, gravel, clay and windblown sand, with softer transitions between natural materials.
- Added temporary bootprints in soft ground, more varied underbrush, windblown dune sand, and tumbleweeds. Footprints don't appear on constructed floors or while airborne.
- Kept the rugged cliff and muted clay treatment. The fortress and Meridian experiments are not part of this release.

## Field Test 860 (v0.860.0)

- The held pulse canister sits higher and fits the glove more closely. Throw and roll behavior are unchanged.

## Field Test 859 (v0.859.0)

- The Port Tutorial relay now plays distinct positional tones when you tune it and when it acknowledges your transmission. Repeated or out-of-range inputs stay silent.

## Field Test 858 (v0.858.0)

- The Port shutter motor now comes from the fixed overhead housing. The moving panel still makes its own single click at each stop.

## Field Test 857 (v0.857.0)

- The two Port Training shutters now hum from the fixed overhead motor while they open and close. They stay quiet at rest, out of range, and during pauses. The doors and soundtrack are unchanged.

## Field Test 856 (v0.856.0)

- Port Tutorial signs now match your crouch setting on both touch and keyboard. They distinguish holding the button from toggling crouch with a tap. Movement behavior is unchanged.

## Field Test 855 (v0.855.0)

- Wing sounds now move with the animal for the whole flutter instead of lingering where the wingbeat started. The change applies to Lantern Moths, Tide Mantas, and the small flying wildlife.

## Field Test 854 (v0.854.0)

- Port Tutorial’s ladder now tells keyboard and touch players how to start and finish the climb. The low bar also names the keyboard crouch keys. Neither lesson changes progression.

## Field Test 853 (v0.853.0)

- Both long stone walls of all seven Cinder Crown buildings now stop players at the visible surface. Window bays, entries, roofwork, and the existing route are unchanged.

## Field Test 852 (v0.852.0)

- Nearby Lantern Moths now make a soft directional flutter timed to their wings. The sound follows moving moths and stays quiet when they stop or solid cover blocks them.

## Field Test 851 (v0.851.0)

- Veil Runners now have six swept, raised back scales that follow the skin without changing their running silhouette, movement, or collision.

## Field Test 850 (v0.850.0)

- Cinder Crown switches and stations now give distinct local confirmation sounds from the console you use. Rejected actions and checkpoint reloads stay quiet.

## Field Test 849 (v0.849.0)

- Cinder Crown’s front and rear stone façades, corner blocks, and doorway pillars now stop you at the visible stone, not at the wall behind it. All seven rooms keep their existing entry width, gates, and route.

## Field Test 848 (v0.848.0)

- Port Tutorial now tells you exactly which keys or touchscreen buttons to use at the Atlas, relay, and flashlight practice panels. The navigation plaque points to the local exercises instead of asking for a keycard they do not use.

## Field Test 847 (v0.847.0)

- The Skyway elevator has a quiet directional motor sound from the moving car. It fades in and out during travel, has distinct up/down pitches, and stays quiet while the doors move or the car is stopped by an obstruction.

## Field Test 846 (v0.846.0)

- The Workshop elevator has a quiet directional drive hum from the cabin motor, with slightly different up and down pitches. It follows the covered handoff and goes quiet before the doors open.
- The Time Stop regression now checks both the current layout and the explicit legacy rooftop fixture without reporting a pass after a missing-relay error.

## Field Test 845 (v0.845.0)

- Vesper Jellies now have eight solid, tapered crown fibers instead of open surface strips. The detail shares the existing body draw, without changing the hover motion or collision.

## Field Test 844 (v0.844.0)

- Mire Skippers and Tide Mantas have more pronounced raised skin detail with solid, recessed bases. The pieces share the existing body draw and do not change collision or gait.

## Field Test 843 (v0.843.0)

- Ash Rollers and Sail Crests now have raised, shaded armor crests rooted in their actual shells instead of flat triangular plates. The new shapes use the existing body draw and do not change movement or collision.

## Field Test 842 (v0.842.0)

- Changing the radio during Time Stop no longer cuts away frozen rain or clears the sky before time resumes.
- Expanded the skybridge collision check to walk the full exterior roof in both directions, in addition to the marked spot and enclosed walkway.

## Field Test 841 (v0.841.0)

- The cloud banks above Cinder Crown and the high ridges stop drifting during Time Stop and resume from the same position. Their size, placement, and visibility are unchanged.

## Field Test 840 (v0.840.0)

- Providence 3’s paired sky-salute displays blend in and out of the existing dance without snapping their wrists. The decorative flares ease in and out on the same music cues.

## Field Test 839 (v0.839.0)

- Defeat aftermath is easier to read: ground residue spreads to a wider patch and lasts 65 seconds, nearby fallen wildlife stays visible for 32 seconds after settling, and cooled Remnant shells hold for up to 80 seconds. Effects remain non-solid and capped; range dummies are unchanged.

## Field Test 838 (v0.838.0)

- Cinder Crown takes its silhouette from Mont-Saint-Michel: round gate towers, rock-backed stone tiers, slate roofs, tall narrow windows, and one dominant summit spire. The seven-building route, objectives, checkpoints, and five-percent map footprint stay in place.

## Field Test 837 (v0.837.0)

- Cloud banks are now physical places to pass through near high mountain ridges and the upper Cinder Crown bridges. They are non-solid and separate from the skybox; lowlands and Providence 3 stay clear.

## Field Test 836 (v0.836.0)

- Fixed the packaged Windows regression launcher so the prior-world compatibility checks use their verified test fixtures. Cinder Crown remains the active campaign.

## Field Test 835 (v0.835.0)

- Cinder Crown Fortress is the new main objective. Its grounds cover 5% of each map layout and its seven linked buildings ascend more than 300 m. Follow the Atlas marker, operate the local circuits, and take the Crown. Cleared stations persist in your save.
- Providence 3 remains. The former settlements, citizens, roadside structures, outposts, and waypoint towers no longer spawn in the campaign. Roads, tunnels, and natural landmarks remain. The motorcycle is available from the start.
- The Marshal's locomotion, jumps, landings, ladder reversals, mantle, and swim transitions are smoother, with movement controls and physics unchanged.

## Field Test 834 (v0.834.0)

- Player steps, slides, landings, swims and climbs now emit from their in-world contacts. Motorcycle sound follows the engine, exhaust and front end. The charging-pod TV pans with the cabinet while keeping its quiet proximity mix. The soundtrack, radio, surrounding weather and interface mix are unchanged.

## Field Test 833 (v0.833.0)

- On touch screens, the Port Tutorial Field Lab now uses the names on the actual buttons: Map, Hold Kit, Tools, Optics and Zoom. Practice credit carries over if you switch back to desktop controls.

## Field Test 832 (v0.832.0)

- Solid walls now block nearby grazer hoof sounds. Footsteps are still directional and return when there's a clear path to the animal.

## Field Test 831 (v0.831.0)

- Inactive Remnant shells now linger for up to 45 seconds instead of 22, with a gentler two-second retraction. The ten-shell limit, collision and enemy behavior are unchanged.

## Field Test 830 (v0.830.0)

- Touch players can now hold Kit to practice the gear wheel in the Port Tutorial before earning gear. Outside the tutorial, Kit still follows the normal unlock rules.

## Field Test 829 (v0.829.0)

- The Port Tutorial handling board now tracks Swap, Aim and a successful Load on touch. Desktop milestones remain separate.

## Field Test 828 (v0.828.0)

- Nearby Lumawings and Tide Mantas now have quiet, directional wing sounds timed to their downstrokes. They stay quiet while gliding, stationary, behind solid scenery, or out of range. The soundtrack is unchanged.

## Field Test 827 (v0.827.0)

- On touch controls, the Port Tutorial practice ledge now tells players to push the stick forward and hold Jump. The desktop prompt and movement are unchanged.

## Field Test 826 (v0.826.0)

- Lumawings have eight raised, pigmented scales along their backs in place of the mostly hidden glow dots. The scales follow the body, with no new mesh draws or flight changes.

## Field Test 825 (v0.825.0)

- The Port Tutorial now marks a practice ledge and checks off Top Out only after a successful mantle onto it. The exercise is optional and does not change combat or progression.

## Field Test 824 (v0.824.0)

- Nearby Sail Crests, Shard Tortoises, and Ridge Antlers make quiet footfalls when their feet touch down. Stationary wildlife stays quiet, and their movement and behavior are unchanged.

## Field Test 823 (v0.823.0)

- Blend the Providence 3 lighting where the starboard racetrack supports meet the keel, so a small move near a support no longer flips the scene between indoor and outdoor light.

## Field Test 822 (v0.822.0)

- Hear the outpost lift latch on departure and chime when it docks. Both cues come from the lift, and its steel platforms and cage sound like metal underfoot.

## Field Test 821 (v0.821.0)

- Show actual touch controls on the Port Tutorial wall cards and both sides of the crouch bar. Desktop prompts and tutorial progression are unchanged.

## Field Test 820 (v0.820.0)

- Empty outpost lifts pause during Time Stop and resume from the same position. An occupied lift still carries its passenger safely to the landing.

## Field Test 819 (v0.819.0)

- Spread the Providence 3 utility exhibits across both walls of the panoramic gallery. The binocular stand now faces across the room from the inboard wall, with its lighting, markings, and collision moved together. The cinema and main walkway stay unchanged.

## Field Test 818 (v0.818.0)

- Replace outpost command-tower warps with physical, gated ore-cage rides. Board at the signed approach, ride to a larger roof, and take the same lift back. Existing relay lifts and unlocked Atlas arrival points stay in place.

## Field Test 817 (v0.817.0)

- Make distant Basin trees face the light correctly so their foliage keeps its color instead of turning into dark silhouettes. Nearby trees, tree placement, and night lighting are unchanged.

## Field Test 816 (v0.816.0)

- Make the Ghostlight ore cage roof solid at both landings and during travel. If you fall into the empty lower shaft, it returns you to the open call platform.

## Field Test 815 (v0.815.0)

- Extend Longbreath’s gold section in the first-person model rather than the dark tip. The shot origin, handling, and rest of the model stay unchanged.

## Field Test 814 (v0.814.0)

- Animate the Ghostlight summit Justicar’s open astrolabe with a slow survey dial. Time Stop freezes the decoration; neither Ghostlight encounter changes.

## Field Test 813 (v0.813.0)

- Keep the moving hip seams on Ridge Antler, Sail Crest, Mire Skipper and Crown Mantis tucked into the body through turns and strides. Their gaits and collision are unchanged.

## Field Test 812 (v0.812.0)

- Fix Windows and Web terrain packaging while retaining the new close-up texture on Basin roadside rocks.

## Field Test 811 (v0.811.0)

- Give the Basin’s roadside basalt fins and copper pillows the same close-up grain as the larger rock formations, without moving them or changing their collision.

## Field Test 810 (v0.810.0)

- Hear the two Port Training garage shutters reach their open and closed stops from the doors themselves. Garage movement and the soundtrack are unchanged.

## Field Test 809 (v0.809.0)

- Leave ordinary unpowered Remnant carapaces visible for 22 seconds and ease them out at ground level instead of cutting them away. The scene cap and collision remain unchanged.

## Field Test 808 (v0.808.0)

- Practice finding a waypoint from a touch screen in Port Tutorial. Tap a marker and close the map without traveling or setting a pin.

## Field Test 807 (v0.807.0)

- Practice actual binocular zoom in Port Tutorial. The Field Lab separates raising the binoculars from changing magnification.

## Field Test 806 (v0.806.0)

- Keep hidden Ghostlight floor warnings on the active lane near the arena rail instead of jumping back to an old tile. Visible warnings never move.

## Field Test 805 (v0.805.0)

- Align the Providence 3 gallery floor inlays with the relocated utility stands and the cinema shelf instead of the retired finish displays.

## Field Test 804 (v0.804.0)

- Spread the flashlight, binoculars, and field radio exhibits throughout the Providence 3 gallery. Each gets a fitted display stand and its own light, with the central aisle and cinema unchanged.

## Field Test 803 (v0.803.0)

- Carry the Providence 3 gallery cleanup to Windows, with signage checks covering the remaining exhibits and wayfinding.

## Field Test 802 (v0.802.0)

- Clear the seven finish-sample displays from the Providence 3 panorama gallery. Keep the cinema, field utilities, lighting, and workshop materials.

## Field Test 801 (v0.801.0)

- Practice crouching under the existing low bar in Port Tutorial. Read the cue from either side and earn the new movement-board checkmark without changing the live drill.

## Field Test 800 (v0.800.0)

- Hold the charging pod TV on its current frame during Time Stop and resume from the same spot afterward. Proximity audio and the original video are unchanged.
- Hear a quiet, spatial sound from the table or floor when a workshop specimen lands.

## Field Test 799 (v0.799.0)

- Fit Crown Mantis with a solid, pointed crest that remains visible from the side. The player-facing behavior, animation, and collision are unchanged.

## Field Test 798 (v0.798.0)

- Hear the workshop lift door stops from their actual left and right panels, using the existing effects volume.
- Give Paper Volcano a broad folded-folio shell and Crimson Metronome a tall enamel lyre silhouette. Both use their existing rigs and collision.

## Field Test 797 (v0.797.0)

- Hold Providence 3's decorative sky salutes in place during Time Stop. Normal presentation resumes afterward.
- Add an optional Port Tutorial ladder station. Practice mounting and stepping onto a real landing without changing the campaign.
- Give Drifting Spur an asymmetric copper crosswind silhouette while preserving movement and collision.
- Add a full-gait Silt Strider body join regression to keep its leg roots covered through motion.

## Field Test 796 (v0.796.0)

- Lengthen Longbreath's first-person silhouette with two solid cosmetic side accents. The scope, handling, and shot behavior remain unchanged.
- Keep ordinary cooled Remnant shells visible for 15 seconds instead of 8, with the existing count cap and no collision.

## Field Test 795 (v0.795.0)

- Keep each Ghostlight street guard's fixed spawn and two-point walking route when the area unloads and reloads. Alert and chase behavior are unchanged.
- Keep distant frontier signal lamps and Providence 3's thruster plumes on the paused world clock during Time Stop. Their existing animations resume afterward.
- Add an optional Port Tutorial Atlas exercise that teaches highlighting a waypoint and closing the map safely without travel, pins, or unlocks.
- Give Glass Crescent a faceted crescent of optics and Last Horizon a stepped survey arch, with the original movement and collision.

## Field Test 794 (v0.794.0)

- Close the walkable roof gap next to the Skyway lift without narrowing the moving cabin or either landing.
- Add an optional flashlight calibration station to Port Tutorial. Use the actual tool and aim the beam at the panel to practice.
- Keep the distant Ghostlight summit shell visible while Time Stop is active. Resume its normal lifetime afterward and restore remaining world nodes even if some unloaded.
- Give Ebony Key a tall open keyway silhouette and Prism Furnace a wide ceramic crucible shell, without changing their gear, collision, or behavior.
- Set the hidden Long Wake and Crimson Metronome follow-up floor marks when they appear. Visible warnings stay fixed until impact.

## Field Test 793 (v0.793.0)

- Close the gaps above both Skyway elevator gates with fitted solid transoms. The door openings and moving cabin keep their existing clearance.
- Add an optional local relay practice station in Port Tutorial. It teaches Tune and Send without writing to the campaign or unlocking a real relay.
- Hold surface wear ages during Time Stop, then resume the normal update when the effect ends.
- Let a cooled outdoor Remnant shell linger briefly as a noninteractive visual, with a fixed scene-wide cap and no collision or saved state.
- Give Velvet Spark, the Circuit Sculptor, and the Long Wake distinct ceramic and metal silhouettes. The Long Wake's delayed ring commits to a valid floor position at reveal and never moves after its warning appears.
- Give the Shard Tortoise seated, solid mineral fins rather than flat shell cards, without changing its movement, collision, or silhouette bounds.

## Field Test 792 (v0.792.0)

- Make kinetic shot trails brighter and easier to see without giving them full-length energy beams. Add a brief, feathered smoke wisp; the Gridline energy effect and gameplay are unchanged.
- Add standing-capsule and two-sided collision checks for the marked skybridge roof bay alongside the existing full-span bridge traversal test.

## Field Test 791 (v0.791.0)

- Give the summit Ghostlight Justicar a separate observatory silhouette, with an articulated ivory mask and an open astrolabe frame. The relay guard keeps its existing appearance and both encounters keep their existing mechanics.

## Field Test 790 (v0.790.0)

- Stop distant Atlas pin pulses while Time Stop holds the Basin clock. Verify an active outdoor patrol holds position and pose and resumes normally.
- Add optional Port Tutorial feedback for opening the equipment wheel, aiming, and inspecting. Existing controls, animations, drill enemies, and exits are unchanged.

## Field Test 789 (v0.789.0)

- Give all eleven outpost commanders an outdoor command tower. The existing lifts go to the summit, and the Atlas unlocks each tower after its commander is beaten. Existing wins carry over; active fights cannot be skipped, and cold Continue uses the safe ground checkpoint.

## Field Test 788 (v0.788.0)

- Add optional Port Tutorial practice boards for jumping, dashing, sliding, climbing, the Atlas, both gear and tools menus, and binoculars. The existing drill and exits are unchanged.
- When Ghostlight reveals a delayed flank ring, use the player's current lane instead of the position from an earlier warning. A visible ring stays fixed until it resolves.

## Field Test 787 (v0.787.0)

- Keep both hands in the relay interaction from card swipe to completion, using the right hand for the reader and transmit button and the left hand for the tuning lever. Unlock timing, cancellation and saved progress are unchanged.

## Field Test 786 (v0.786.0)

- Break up the marked east Shieldworks plaza with four terrain-fitted service islands and seating, without narrowing either service alley or the main avenue.

## Field Test 785 (v0.785.0)

- Charge Supers from actual damage dealt to enemies and bosses, without credit for overkill or damage during a Super. Keep passive recharge outside boss fights and preserve partial charge across saves.
- Add six fitted controls panels to the live Port Tutorial, covering movement, combat, navigation, field gear and reporting without altering the course or its exits.

## Field Test 784 (v0.784.0)

- Show the defeated relay guard dropping its keycard before it settles at the same safe pickup spot. Saved and previously dropped cards stay put.
- Remove the marked split-rock pair on the Ghostlight approach without touching its neighboring trail cues.

## Field Test 783 (v0.783.0)

- Remove the repeating cyan road arrows while preserving the roads, shoulders and map guidance.
- Remove the two old Workshop lift signposts from the Providence atrium; keep the actual lift signage and access.
- Blend Providence 3’s marked starboard ramp joint into the charcoal rim while leaving the amber light, roadway and collision unchanged. Verify the shared steel recipe outside the short starboard transition.

## Field Test 780 (v0.780.0)

- Extend the marked section of Providence 3’s port entrance glass to the deck while keeping the adjacent quarters passage open.
- Close the pocket under the Ghostlight Stoop ore cage and recover any player or saved checkpoint still trapped below the platform.

## Field Test 779 (v0.779.0)

- Give the charging pod's CRT cabinet a mottled resin finish. The video, controls, trim, and collision are unchanged.

## Field Test 778 (v0.778.0)

- Crossfade to indoor ambience under Providence 3's closed racetrack dome. The outdoor approach and open roof keep their wind.

## Field Test 777 (v0.777.0)

- Smooth the Mire Skipper's foot placement when an obstacle interrupts a bound, without changing its movement or collision.

## Field Test 776 (v0.776.0)

- Reduce grass placement work around road-heavy terrain as you leave Providence 3. Terrain, foliage positions, and collision are unchanged.

## Field Test 775 (v0.775.0)

- Keep the Workshop display-detail check tied to the same exhibit after an in-game rename. No gameplay or visual changes.

## Field Test 774 (v0.774.0)

- Give the northern Basin's shoreline ice clear tips above cloudy lower layers, without changing the chunks' shape or collision.
- Ease wingbeats through sudden speed changes for passive Basin gliders, without changing where they fly.

## Field Test 773 (v0.773.0)

- Verify title-button sound during activation so the check still works when drawing takes longer than the sound. Includes the title sound and startup improvements from 772.

## Field Test 772 (v0.772.0)

- Give title-screen buttons the same quiet confirmation sound as the pause menu.
- Prepare the player’s mirror reflection with less startup work. The reflected meshes and movement are unchanged.

## Field Test 771 (v0.771.0)

- Let settlement residents acknowledge nearby visitors with a small head turn, then ease back to rest. Their footing and dialogue are unchanged.
- Keep a solo robot encounter from slowing down just because other robots are nearby behind cover and have never joined it.

## Field Test 770 (v0.770.0)

- Assemble Providence 3 in stages while the desktop loading screen is up. The same geometry and collision are ready before play starts, with fewer long freezes during loading.

## Field Test 769 (v0.769.0)

- Fade rain audio across tunnel entrances instead of cutting it off or restarting it. Rain visuals still stop immediately under cover.
- Fit branching raised veins to the LumaWing's actual wing membrane without changing its silhouette, movement, or collision.
- Let training robots plant their raised foot rather than snapping to idle when a wall stops a step.
- Clear both painted Workshop aisles: walking past the utility ladder no longer mounts it, and the wide Wildlife displays no longer snag the walk.

## Field Test 768 (v0.768.0)

- Give Brine Vault, Umber Harvest, Cinder Nest, and Vesper Hive their own locally colored paint while preserving doors, signals, steel, and collision.
- Carry ground creatures’ visible movement through their final settling step without moving their collision bodies.
- Make the motorcycle’s tires turn backward once the bike actually reverses. The forward roll during braking and the speed display are unchanged.
- Return smoothly to the closer Farline carry pose when inspection ends.

## Field Test 767 (v0.767.0)

- Give commanders distinct robot identities, encounter rhythms, and visible openings. Two models can return an occasional, clearly marked attack.
- Keep the title planet’s terrain survey in short slices during desktop startup without changing the rendered planet.
- Restore the right environmental sound after crossing three spaces in quick succession.
- Preserve the suit’s step between walking, sprinting, and crouch-walking instead of restarting the gait.
- Reconnect three more settlement approaches with guarded routes to surveyed terrain, including the Rainwell west switchback.
- Hold the Farline closer to the chest during ordinary carry, with its sight alignment, camera, reload, and size preference unchanged.

## Field Test 766 (v0.766.0)

- Give relay-terminal gestures sole ownership of the visible hands. Restore the held view when the swipe, tune, or transmit finishes or is canceled.
- Blend player traversal poses into one another and carry robots’ movement into close-range finishers without changing gameplay timing or reload.
- Add weighted wildlife movement and fitted Tide Manta scutes without changing contacts or colliders.
- Keep the shape of distant tree canopies closer to the original models and match the charcoal finish across Providence 3’s outer port trim.
- Fix five blocked or steep approach ramps across Coppercross, Lantern Rest, Rainwell, and Stoneweft.

## Field Test 765 (v0.765.0)

- Walk and look around inside the Workshop elevator during its covered ride. Moving guide lights and an up/down display suggest travel while the cabin stays stationary and the doors remain closed for the loading transition.

## Field Test 764 (v0.764.0)

- Split the Windows relay survey across startup frames before building the atlas, while preserving waypoint placement and save loading.
- Join the Providence 3 bow window and sill to the deck without changing the visible trim. Show both destinations when walking through the underground Workshop link.
- Replace three obstructed relay stair approaches with walkable ramps, keeping the existing aprons and ladders.
- Give the six Remnant forms raised lower-mantle detail up close without changing their distant silhouettes or behavior.
- Load the original slide sounds from a small baked bank rather than synthesizing them during the first slide on each material.

## Field Test 763 (v0.763.0)

- Keep Providence 3’s windows see-through from outside without changing the tint, colliders, or dark hull. Give the museum’s three utility displays their own warm fill light.
- Fix a raised seam that blocked the north ramp at Twin Vesicles. The crossing now works on foot in both directions without jumping.
- Give dropped sidearm casings a rounder outline, brighter lip, and visible recessed interior. Reload timing and motion are unchanged.
- Sharpen the pupils on 17 wildlife species and vary the mineral seams on three rock families without changing their shapes or collision.

## Field Test 762 (v0.762.0)

- Remove the short asphalt strip at the bottom of Providence 3’s port ramp. The ramp now meets continuous Basin dirt, and remains passable in both directions.

## Field Test 761 (v0.761.0)

- Keep outdoor haze out of the underground Workshop, including after pausing and resuming. Seat the passage light beneath the ceiling.
- Move the Workshop elevator to the Starboard Deck. The enclosed trip lasts at least three seconds, including loading time.
- Keep training dummies from leaving liquid splashes or pools, without changing damage or ordinary hit feedback.
- Tidy the Western Cinema exhibit: remove the reel, add a bag of coins, lay the display prop on the table, and move its attribution into Credits.

## Field Test 760 (v0.760.0)

- Rename the ship to Providence 3 across signs, maps, and menus. The BLASTA badge and existing save data are unchanged.
- Connect the underground Materials and Models galleries with a covered passage. The Port Deck elevator has one destination, without a floor picker.

## Field Test 759 (v0.759.0)

- Fill the title screen with the four-planet solar system, with a more detailed sun and starfield and a readable menu at narrow and wide sizes.
- Match the three companion planets in the playable sky to the title scene. Remove the standalone visible moon without changing the night lighting.
- Fit a small BLASTA flight-agency insignia to Meridian’s arrival portal.

## Field Test 758 (v0.758.0)

- Move both Workshop rooms underground beneath Meridian, with a covered Port Deck elevator that closes while the destination loads. The cars stay stationary; campaign saves remain outside the Workshop.
- Prepare the Windows field-radio recordings and receiver sound without blocking the game thread when a show starts. Songs and show cues are unchanged.
- Keep harsh searchlight glare off the YMCA globe while retaining its moving gloss, tile seams, and beams on the landscape.

## Field Test 757 (v0.757.0)

- On Windows, show a loading screen while entering a saved world or leaving the opening practice for Meridian. Give nearby terrain and the first world renders time to prepare before handing over control.
- Remove a double-rendered floor seam at both Skybridge landings without changing footing or collision.
- Correct the facing of the Vesper Jelly’s raised crown panels. Shape and model budget are unchanged.
- Add quiet swimming strokes timed to moving hands, with no sound for stationary treading.
- Carry Basin province colors into exposed upland rock faces without changing water or terrain geometry.

## Field Test 756 (v0.756.0)

- Round the exposed steel edges around Meridian’s Skyway lift, including the moving cabin and door trims. Glass, collision, and boarding clearance stay unchanged.

## Field Test 755 (v0.755.0)

- Remove overlapping faces and smooth the lighting across Lumawing wings without changing their outlines, movement, or draw count.

## Field Test 754 (v0.754.0)

- Keep rain streaks, raindrop audio, and new rain exposure outside covered mountain tunnels without clearing the ongoing shower.

## Field Test 753 (v0.753.0)

- Spread distant ground-cover loading over several frames on the compact desktop map. Nearby terrain, collision, and plant placement are unchanged.

## Field Test 752 (v0.752.0)

- Reduce fortress streaming work by generating only reserved guard positions, with the same placements and roster.

## Field Test 751 (v0.751.0)

- Restore outdoor Basin ambience when continuing after leaving the title screen idle.

## Field Test 750 (v0.750.0)

- Stream terrain tiles with less repeated coordinate and color work, preserving the same heights, colors, normals, and collision.

## Field Test 749 (v0.749.0)

- Stream ground cover faster on unobstructed Basin terrain without changing any plants, colors, or collision.

## Field Test 748 (v0.748.0)

- Give the open Basin wind a longer, more varied loop without delaying crossfades or changing the soundtrack.

## Field Test 747 (v0.747.0)

- Round prominent Meridian doorway, railing, and window-trim edges while keeping clearances and collision intact.
- Fit layered cheek scales across Basin wildlife and add shaped forearm plates to near-field Remnants.
- Give six Basin regions more distinct mid- and long-distance terrain color without changing roads, water, or near-field surfaces.
- Avoid repeating the relay road survey on every streamed tile.
- Seat the Farline's visual charge-cell preview on the magazine while inspecting it, without changing reload.

## Field Test 744 (v0.744.0)

- Fix fixture loading so Windows runs the full museum walkthrough; includes both changes prepared for 743.
- Make the Meridian museum display props solid without blocking the aisles.
- Give the Warden a visible animated cosmetic belt. Firing and reload behavior are unchanged.

## Field Test 742 (v0.742.0)

- Verify the retained Western Cinema wayfinding and creator credit without requiring the removed item placards. Includes the changes originally prepared for 741.

- Counter sustained jump circles in commander arenas with a fixed, briefly telegraphed ring. Going inside or outside the ring and using cover still work.
- Default Farline to the 1.75× first-person framing for profiles without a saved Held Art choice. Standard and existing saved choices remain available.
- Add Salkov’s credited, noninteractive 3D film prop beside the reel, gold, and hat. Remove the individual exhibit placards; keep the marquee and creator credit.
- Add collision to the projecting Meridian jukebox and gear display headers without narrowing the aisle.
- Move the Warden’s cosmetic energy ribbon to the visible side of the first-person view.

## Field Test 740 (v0.740.0)

- Restore Back to Hub above the Tutorial return pad. Keep a separate Atrium Exit sign at the walking doorway.

## Field Test 739 (v0.739.0)

- Move the Tutorial’s Back to Hub sign above the actual exit and face it toward players inside the room. The doorway is unchanged.

## Field Test 738 (v0.738.0)

- Reduce the hitch when entering the Workshop’s Models and Materials rooms. The exhibit geometry, walking routes, and collision stay the same.

## Field Test 737 (v0.737.0)

- Reattach the Orchid Siphon's two forward tendrils at the body. Their bends, tips, and motion stay in place.

## Field Test 736 (v0.736.0)

- Make tracks chosen at the jukebox come in promptly. Keep the slower blends between automatically chosen tracks, and preserve playback when the menu pauses the same song.

## Field Test 735 (v0.735.0)

- Muffle outdoor wind inside covered mountain-road tunnels. A quieter tunnel sound remains, and full outdoor ambience returns at the exit.

## Field Test 734 (v0.734.0)

- Let the Rust Dredger tilt its shell with the terrain so the front edge no longer digs into slopes as it walks or charges. Foot placement and movement stay the same.

## Field Test 733 (v0.733.0)

- Give the four Port wayfinding plates collision that matches their visible steel. Labels and pedestrian routes stay in place.
- Keep grounded Cinder Kestrel and Rust Dredger defeat poses from sinking through the floor. Their aerial poses and gameplay collision are unchanged.
- Stop live motorcycle sounds during Pause and report editing without changing the regular engine or dismount sounds.

## Field Test 732 (v0.732.0)

- Match collision to the Workshop's steel return doorway. Both posts and the top beam are solid, while the center walkway stays clear.
- Join the rear shell to the Ash Roller's body without changing its silhouette, movement, or collision.

## Field Test 731 (v0.731.0)

- Split distant, non-colliding ground cover preparation into small steps in the expanded Windows world. The game still finishes plants before they enter view, with identical placements and unchanged footing.
- Label the Skyway lift back to the Atrium from the racetrack. Both labels use existing steel panels, away from the walking path.

## Field Test 730 (v0.730.0)

- Keep Ghostlight's duel active while the player climbs inside the sealed arena. Leaving the actual room still ends the encounter normally.
- Give each of the seven Windows frontier settlements its own muted pavilion colors and nearby surface details. Layout, signage and collision are unchanged.
- Blend slide sounds over pavement-to-clay transitions. A brief ground-contact gap no longer introduces a third sound.

## Field Test 729 (v0.729.0)

- Move the Meridian fireworks sculpture onto the shared Earth and Harley lift. The wider, lower fixture now starts its own light bursts during the show while the existing fireworks and Sky Bloom arcade stay intact.
- Repeatedly hopping in a straight line now places a Lift Field near the next landing. The full warning remains fixed in place so changing direction is still a safe dodge.
- Make footsteps and landings on the Meridian paved approach sound like road grit rather than rubber.
- Give Mire Skippers and Vesper Jellies subtle raised surface details without changing their shapes, collision, or animation timing.
- Check standing-player clearance along the Port ramp, lower bridge and both keels. Sample lift continuity on consecutive physics ticks so the test measures the ride, not renderer load.

## Field Test 728 (v0.728.0)

- Break cold Atlas relief sampling into smaller steps so opening the map is less likely to hitch, with no changes to its terrain colors, roads, or symbols.
- Smooth stationary Basin wildlife motion at refresh rates above the physics tick, without changing movement, collisions, or defeat reactions.
- Verify the physical lettering pass across all 37 named Basin sites and all seven Windows-only settlements, including relay action messages on their real screens.

## Field Test 727 (v0.727.0)

- Match the Meridian motorcycle berth’s collision to its visible steel bevels and raised rubber surface. Its corners no longer catch the player on invisible footing.
- Keep the utility displays solid without blocking the aisle. The Web workshop regression now checks that all three display colliders follow the actual meshes.
- Give Basin formations close-up grain and small relief without changing their silhouettes, collision, or distant color.

## Field Test 726 (v0.726.0)

- Redesign ordinary relay rooftops with three cover layouts, open flanks, and clear walkable routes to the terminal and ladder. Existing relay unlocks and Ghostlight's enclosed fight stay intact.
- Give 18 Basin species their own articulated defeat reactions and grounded settling poses, preserving encounter timing and collision.
- Fit collision to the Meridian charging pod’s padded backrest without narrowing standing access or either side clearance.

## Field Test 725 (v0.725.0)

- Seat the Basin creatures' flank ridges against their shells and keep the Mire Skipper's hips joined through its full gait. Add clearer close-up tissue and shell detail without changing gait or collision.
- Reflow relay instructions into two larger lines that fit their physical screens without moving the underlying interaction.
- Prepare rain audio in advance so the first visible drops do not arrive in silence. Dry weather does not start a rain voice.
- Reuse exact ground-height samples between adjacent terrain tiles and prepare Atlas horizon changes while the travel screen is still covered. Terrain meshes, wetness and collision are unchanged.
- Separate dusty foothill layers with restrained color contrast and refine the shared show platform sculpture. Repeated stationary hopping now triggers a readable Lift Field in virtual boss arenas; ordinary jumps and sideways dodges remain viable.

## Field Test 724 (v0.724.0)

- Move Pause to a right-side rail, leaving more of the world visible, and show the matching keyboard or controller prompt on nearby interactable doors and relay controls.
- Keep the outdoor rain and sky state through Pause; keep selected custom songs at their existing playheads. Level the field-radio masters at playback, bring the ambient score forward, and keep the electric-band version of House of the Rising Sun.
- Cap the charging-pod TV's rear, fit collision to six gallery displays, and add physical relay consoles and status-aware arena fixtures. Accepted relay actions now show card swipes, wrist turns and taps.
- Add brighter short kinetic glints and stylized spray and glossy residue with different colors for robots and Basin species. Defeats now award 10% Super charge for a regular enemy and 25% for a commander.
- Vary the Meridian's cosmetic beat salutes, pair them with a visible motion, detail the spotlight heads, and add repeating holographic fireworks to the high shared show platform.
- Match faraway tree silhouettes to their actual near models, and render larger, loosely spaced ice and rocks in the Basin sky's planetary rings.

## Field Test 723 (v0.723.0)

- Boot the first tutorial through a fast teal terminal with HANNA’s spoken introduction and synchronized green RESOLVED and red ERROR status cues. Skip Intro still takes you into practice, and pausing or reporting preserves the introduction’s place.

## Field Test 722 (v0.722.0)

- Fit the five Meridian gear display lights into recessed mounts without changing the lights or the wall's collision.
- Reuse identical collision shapes when the Basin streams rock formations back in, rather than rebuilding each rock's triangles. Fine terrain reuses one triangle layout, and vegetation uses the tile’s existing height samples rather than making repeated map lookups.
- Keep pinned directions and the corner map clear of the commander status bar, including portrait and compact windows.
- Populate eligible wildlife habitats beyond the old east and north edges of the Windows map. Keep their encounter records when switching layouts.
- Give the two Meridian sentries occasional synchronized, cosmetic sky salutes on strong beats in radio songs.
- Replace flat fin cards on the Ash Roller and Needle Wyrm with solid tapered fins while keeping their animation pivots.
- Let both inert Workshop sentry exhibits turn toward nearby viewers. Plinth collision and gameplay sentries are unchanged.
- Move the Windows Ghostlight outpost closer to the Meridian and halve the route to its south gate. Existing checkpoints inside the old site move to the new approach; the original relay, reward, and saved progress are preserved.
- Load nearby visible fortress defenders before opening a saved fortress view. A guard crossing its pursuit boundary now searches briefly instead of instantly forgetting what it saw.
- Move the Western Cinema display opposite the museum bridge; add a visible marquee and reshape the felt hat while retaining the gold.
- Fit the title and return signs to physical backings in all eleven enclosed command arenas.
- Give the Blistered Sea shore distinct ochre fan deposits and cool basalt cuts without changing terrain, water, or footing.
- Sculpt rounded toes for three grazing species and raise new folds in the close-up Remnant mantle, keeping gait, collision, and distant crowd detail unchanged.
- Give the converted Farline a slimmer outer casing with a veined sugilite finish; keep its existing seat and animation.
- Realign the Breakbeam inspection lens with the camera and make the visual inspection sample smaller. Aim and ammunition are unchanged.
- Widen first-person held art and fitted hands by 25% without changing camera aim, scope, or gameplay. Add [optional larger sidearm and sniper framing](docs/held-art-framing.md).
- Give the Warden reward a decorative raised carry loop and moving holographic power cells; its operation is unchanged.
- Make ordinary environmental audio crossfades steadier and avoid unnecessary computation when preparing radio-safe ambience. The score and ambience recordings are unchanged.

## Field Test 721 (v0.721.0)

- Mount the Materials Workshop return caption on a real backing above the portal without reducing headroom or changing either return instruction.
- Skip irrelevant waypoint foundation checks while placing plants in outer Windows terrain. The exclusion circles, placements, and collision are unchanged.
- Keep distant trees visible while a wider view loads, and remove stale silhouettes when nearby terrain takes over.
- Fit all 24 upper Workshop light strips to the ceiling without changing their lighting or player clearance.

## Field Test 720 (v0.720.0)

- Count available fortress places directly during map loading instead of constructing temporary positions for every floor. The roster and placements are unchanged.
- Play a quiet local Skyway chime when the doors finish opening, not while the lift is moving or blocked.
- Seat the Workshop staging instructions on a fitted plaque instead of floating them over the table.
- Replace triangular color seams on 17 rock formations with continuous mineral layers, without changing the rock geometry.

## Field Test 719 (v0.719.0)

- Reuse collision for the most recent terrain tiles when returning across a streaming boundary. Footing and terrain are unchanged.
- Keep the Skyway elevator's status visible for its rider between docks, without granting another call.
- Draw the five open Meridian entrances accurately on the minimap.
- Add a shorter Windows road to Ghostlight Stoop's south gate. The fortress, starter relay, original route, and unlocks stay in place.

## Field Test 718 (v0.718.0)

- Give five flying Basin wildlife species shaped wing membranes and more distinct pigments.
- Fade floor-slide friction over a fraction of a second; suspended controls still silence it immediately.
- Fit all five virtual-practice captions onto their signs, including both control hints.

## Field Test 717 (v0.717.0)

- Fit the Sentry Foundry caption to the shutter lintel without changing the walking path.
- Attach the four floating arrival-ramp light bends to their guardrails without narrowing the ramps.
- Keep distinct habitat colors in distant Basin tree canopies without adding geometry.
- Exercise fortress crowd loading and reset across real frames, matching the game’s paced streaming.

## Field Test 716 (v0.716.0)

- Give ordinary training units and Remnants distinct positional power-down effects.
- Give ordinary robots a brief visual close-pass reaction while preserving cover and alert rules.
- Double the area affected by a grenade in play, without changing throw distance, the inner hit, or solid cover.
- Fit the front rib banks to the body on Silt Striders, Crown Mantises, and Veil Runners.
- Spread fortress streaming work over three rendered frames to reduce bursts near the Meridian.
- Brake and steer at speed to drift the motorcycle; grip recovers when you let go.
- Show filled and empty charge cells during the Longbreath’s inspection, on the same held prop.

## Field Test 715 (v0.715.0)

- Give ordinary fortress guards the same brief last-seen search window as other guards; keep cover and encounter boundaries intact.
- Restore the layered steel and signal trim look on the Meridian thrusters without changing their mounts or exhaust.
- Add three sparse, fixed-location patrol groups of 15 without replacing smaller patrols.
- Angle the eight armory exhibits and display the two sniper accessories on separate mounts.
- Give the atlas and minimap slate roadbeds with readable mineral shoulders, following the existing surveyed routes.
- Block hidden held-item fire while swimming and discard any queued shot; preserve normal wading and shore controls.
- Fit collision to the exposed lift cabin header without narrowing the doorway.
- Restore an inset Skyway Lift sign above the approach, and verify it against the current shaft.
- Show the held scope lift into view before its mask settles, without changing aim or zoom controls.

## Field Test 714 (v0.714.0)

- Give held gear a cosmetic wet sheen alongside the player suit.
- Smooth the visual handoff into and out of wall climbing.
- Route the shoulders and forearms around the sarape when looking steeply down.

## Field Test 713 (v0.713.0)

- Add a sealed festival sculpture with a visible fireworks origin on Meridian; keep the existing sky show timing.
- Hold the selected loadout until Super expires, then restore all selection paths.
- Correct the training smoke test to exercise the roof and its separate mounted light.

## Field Test 712 (v0.712.0)

- Retain the existing close-range animations pending preview approval.

## Field Test 711 (v0.711.0)

- Animate the four worlds on the title screen with independent 4:00, 5:30, 7:00 and 9:00 orbits. Keep the rings and planets in frame, plus the existing title navigation.

## Field Test 710 (v0.710.0)

- Keep the road texture aligned through the near-to-distant mesh transition without flattening close-up surface relief.

## Field Test 709 (v0.709.0)

- Consolidate the merged report corrections, including Meridian signage, glazing and structural finishes, museum exhibit orientation checks, miniature road materials, and suit weather regression coverage.
- Release verification is required before closing the associated reports.

## Field Test 708 (v0.708.0)

- Keep exterior illumination consistent when descending from the port roof onto the inboard race supports; add coverage of the recorded route and preserve the covered deck profile.

## Field Test 707 (v0.707.0)

- Correct the typed festival-origin lookup for Godot compilation, retaining the unpublished 706 visual and glazing changes.

## Field Test 706 (v0.706.0)

- Add synchronized decorative festival light accents and visible rooftop lantern origins; keep effects aligned with the final station rotation.
- Fit two framed port approach windows to existing structural supports while preserving the central access opening.

## Field Test 705 (v0.705.0)

- Avoid local settlement spotlight updates outside their physical influence during the Meridian music show; keep visible distant beams, exact pause behavior and proximity restoration.

## Field Test 704 (v0.704.0)

- Add four stylized close-range finisher animations with different timing, movement and impact feedback. The eight existing loaded animations, the empty sequence, and the underlying combat rules are unchanged.

## Field Test 703 (v0.703.0)

- Update the packaged museum walkthrough to verify a continuous inner guard and preserve the sealed outer elevator entrance ends; carry forward the unpublished 701–702 repair.

## Field Test 702 (v0.702.0)

- Correct the regression test's duplicate local variable; carry forward the unpublished Field Test 701 inner racetrack guard repair.

## Field Test 701 (v0.701.0)

- Close the inner racetrack guard gap opposite the Meridian elevator while preserving the outer entrance, with two-way collision and a complete visible rail.

## Field Test 700 (v0.700.0)

- Keep the first-person view clear when a nearby understory leaf bends back along the line of sight. Preserve roots, collision, distant foliage, and detached views.
- Ship the four report changes staged in Field Test 699 together; Field Test 699 did not pass Windows publication.

## Field Test 699 (v0.699.0)

- When the revolver is empty, close-range finishers use three empty clicks, a quick inspection, and a final contact beat. The action consumes no ammunition and preserves the equipped slot.
- Add stylized spray and temporary pooling to damageable fauna, Remnants and Commanders, never the player.
- Make flexible Basin foliage bend clear of the first-person view without changing roots or collisions.
- Remove the unsupported museum wayfinding board from the open approach. Both gallery entrances and the surrounding signs stay intact.

## Field Test 698 (v0.698.0)

- Replace the normal close-range finisher rotation with eight sidearm animations. The existing range, cover checks, chain limit, equipped slot, and ammo are unchanged.
- Make the revolver’s incoming reload props visibly distinct from the seated rounds and ejected cases.

## Field Test 697 (v0.697.0)

- Give Breakbeam a heavier slam, the revolver a sharper bang, and Longbreath a stronger crack. Gridline, firing mechanics, and the effects volume setting are unchanged.

## Field Test 696 (v0.696.0)

- Show live FPS and average frame time in the top-left gameplay HUD. The reading uses real elapsed time, so gameplay slow motion does not distort it. The touch minimap sits just below it.

## Field Test 695 (v0.695.0)

- Restore the Web release check for waypoint battles. The test now changes distance when a commander telegraphs a ring attack, then verifies the same armor windows, keycard pickup, and fast-travel unlock. Gameplay is unchanged.

## Field Test 694 (v0.694.0)

- Play the original Meridian Daybreak cue on the title screen and its settings. Leave the title cue behind when deploying rather than layering it over play.
- Fade the score in 0.55 seconds when it yields to play state or radio, with quicker transitions between gameplay moods. Keep natural track overlaps unhurried and leave more room for game sounds.
- Level the 33 recomposed soundtrack cues without changing the arrangements. Correct the Web road-apron test to verify the existing beveled profile and collider; the road itself is unchanged.

## Field Test 693 (v0.693.0)

- Keep distant Basin roads lit according to their authored slope when detail levels swap. Close-up surfaces, textures, curbs and physical geometry stay as they were.
- Moving ordinary guards carry some of their direction into the start of a fall. Nearby fixtures limit the extra motion. Defeat timing and collision are unchanged.

## Field Test 692 (v0.692.0)

- Commander arenas now recognize repeated side-to-side movement at the same distance. Reversals can dodge a projected spot, but a clearly marked band calls for stepping inward or outward. Damage, ward strength and warning time are unchanged.
- Tutorial and foundry guards ease into and out of their existing gestures. Both arms and the held display move with the gesture rather than jumping when it starts or ends. Aim, collision and logic are unchanged.

## Field Test 691 (v0.691.0)

- Give distant Basin terrain a lightweight tree layer that uses the existing species, colors and positions. Automatic and Extended Windows settings show trees around 3.3 km out. The standard view targets about 2 km; Short stays as it was.
- Keep detailed trees and their collision as they were. Distant silhouettes take over only outside the detailed tiles and stream in small batches.

## Field Test 690 (v0.690.0)

- Extend the paired starboard amber floor guides 14 m toward the museum, with matching trim and the existing solid deck.
- Blend Remnant embers from their actual living pose into the authored fade, and clear stale pitch and roll on revival. No movement or combat changes.
- Increase soft-leaf clearance immediately around the player's eye and add a small, temporary cosmetic puncture on supported leaves. Keep roots, trunks and physics untouched. Require the actual renderer to verify body contact, leaf motion, retained puncture and reset before Windows publication.

## Field Test 689 (v0.689.0)

- Give Ghostlight Stoop full-width entry stairs and remove the redundant lower lever prop. The landing still summons the lift and the ride and summit controls remain.
- Mount the Ghostlight relay terminal on the actual rear summit wall and point the navigation guide at it. Keep card pickup, swipe, tuning and transmission intact.
- Round the final Ghostlight pavement tip and bring it nearly flush with the trail while preserving route geometry and terrain collision.
- Extend both starboard bow glazing panels down to the flight deck, preserving their fitted seam and the port route.
- Add a distinct floor-ring warning to sustained-orbit commander fights. Staying at the same distance can put the player inside the marked band; stepping off still leaves each profile winnable without higher health or damage.

## Field Test 688 (v0.688.0)

- Keep the rounded road profile within its original 22 cm shoulder width, including fortress approaches. The low outer step and inset crown remain; the original road, collision and protected junctions are unchanged.

## Field Test 687 (v0.687.0)

- Plant three meadow clusters on the western Meridian approach using existing terrain, slope and pavement clearances. Preserve the eastern beds and physical footpaths.
- Round the raised road shoulders inward and shorten the exposed outside step while keeping the original road grade, collision and draw batches.
- Blend practice-dummy defeats out of the living pose so the visible arms and joints do not jump directly into the fall. Preserve immediate collision removal and existing authored fall variety.

## Field Test 686 (v0.686.0)

- Preserve the selected atlas world coordinate when resizing the window or entering and leaving compact mode. Exercise four map positions across six window shapes and retain the existing layout and pointer round-trip checks.

## Field Test 685 (v0.685.0)

- Add focused native Windows coverage for the twelve elevated roadside lamp and beacon housing colliders at seven real indexed locations. Exercise the same corridor assembly as the streamed world, match exact authored poses even in shared cells, and ray-test the physical top of each box without loading redundant full terrain tiles.

## Field Test 684 (v0.684.0)

- Restore atlas layout compilation by explicitly typing the cursor ratio obtained through the Control reference.

## Field Test 683 (v0.683.0)

- Give full-sized relay beacon heads and service mast lamp housings matching solid boxes without changing visible geometry, marker caps or ground-level road clearance. Check twelve streamed heads at seven fixtures and retain the full road-envelope regression.

## Field Test 682 (v0.682.0)

- Keep the atlas drawable in short or narrow windows with a centered logical canvas. Restore full desktop anchoring, preserve local pointer coordinates, and test compact map coordinate round trips.

## Field Test 681 (v0.681.0)

- Isolate the field utility regression from saved binocular preferences so Web release checks still verify both tools against a clean settings profile.
- Keep the museum bridge and rear gallery seam checks independent; both run without a duplicate fixture variable.

## Field Test 680 (v0.680.0)

- Butt both skybridge museum-neck panes against the perpendicular gallery glass at x=71.89 and the two decorative shoe rails against the thicker base-rail face at x=71.78. Remove crossing glazing while preserving the original roof, doorway, jambs and solid pane thickness. Verify both contact strips and twelve directional collision probes.

## Field Test 679 (v0.679.0)

- Complete attachment regression coverage for the original three wildlife models: witness the twelve existing skinned leg roots of Emberback and Glasshorn, and all four Lumawing thorax pivots. Preserve the authored geometry and use the same real mesh intersection checks as the newer roster.

## Field Test 678 (v0.678.0)

- Preserve complete selected-location details and guidance in the atlas using measured, uniformly fitted text rows instead of clipping longer messages. Cover compact widths and portrait scales.

## Field Test 677 (v0.677.0)

- Improve model museum wayfinding at four gallery junctions. Add contrasting overhead directory backing, fitted entry and atrium-return captions, and longer viewing ranges without new collision. Workshop regression verifies destinations, orientation, spacing, clearance and label fit.

## Field Test 676 (v0.676.0)

- Seat newer terrestrial wildlife leg roots at the local sculpted spine rather than a generic hip offset. Preserve the authored skeleton, inverse-kinematic foot targets, topology and draw budget. Check that each real root vertex is enclosed by torso geometry.

## Field Test 675 (v0.675.0)

- Seat eighteen newer flying-species wing pivots at their local torso loft height, including rear wing pairs, instead of sharing a single generic height. Reuse the spine sampler for the six existing fin roots and check actual outward torso intersections. Preserve wing geometry and animation timing.

## Field Test 674 (v0.674.0)

- Fit atlas friendly-stop and pin labels within measured map bounds, reserving room for their text outlines and keeping labels on the side with more space. Add edge and compact-scale layout checks.

## Field Test 673 (v0.673.0)

- Fit all six Ash Roller and Needle Wyrm fins to the authored torso spine and give their animation pivots a small solid root loft. Preserve the existing articulated silhouettes and movement. Check actual torso intersections on both sides of each pivot and the root mesh volume.

## Field Test 672 (v0.672.0)

- Fit atlas footer labels using measured text widths and gaps, retaining all legend entries when space permits and prioritizing location text in compact layouts. Verify multiple widths and portrait scales.

## Field Test 671 (v0.671.0)

- Add seventeen separate, six-rib wildlife pigment patterns to the real body meshes, using each species' own accent and tissue palette. Preserve topology, limb poses, fitted eyes and collision; audit distinct pattern and actual vertex pigment counts.

## Field Test 670 (v0.670.0)

- Measure atlas heading and region labels against their shared row, reserve a gap, and reclaim unused space when no region is shown. Exercise multiple widths and portrait scales in presentation regression.

## Field Test 669 (v0.669.0)

- Add native frontier regression coverage for all six previously authored outer-map lakes: submerged centers, streamed water surfaces and shared motion material, swimming queries and real lakebed collision. Retain their existing locations and avoid duplicate landscape features.

## Field Test 668 (v0.668.0)

- Add independently filtered long swells in two directions to the middle-distance inland and offshore water. Retain the existing close ripples, shoreline seam, optical transmission, contact ring effects and flat collision-free surface. Add a fixed-camera offshore render regression beyond the fine ripple cutoff.

## Field Test 667 (v0.667.0)

- Reduce unused fragment coverage in expanding decorative celebration billboards using conservative style-specific bounds. The focused renderer verifies all 96 style, phase and distance comparisons within one pixel-channel value of the full quad. Full-game frame-rate gains remain unmeasured.

## Field Test 666 (v0.666.0)

- Measure atlas travel notification text and fit the complete centered card within the available map, restoring the normal loading card at desktop sizes. Add compact and restored map geometry regression coverage.

## Field Test 665 (v0.665.0)

- Allow float32 rounding at the six field-growth envelope boundaries; keep the same authored growth values and physical checks, and diagnose any out-of-range actual transform.

## Field Test 664 (v0.664.0)

- Give all six Basin habitats separate field-cover growth envelopes: broad scrub and prism fans, narrow tall reeds, taller ghost lamps and fuller bladegrass and wine fronds. Preserve seeded placement draws, instance budgets, meshes and collision. Audit actual submitted transforms and growth bounds.

## Field Test 663 (v0.663.0)

- Keep the minimap inside compact viewports in both desktop and touch layouts, preserving its logical map range, circular proportions and normal-size placement. Verify both layouts and restoration in presentation regression.

## Field Test 662 (v0.662.0)

- Author twenty species-specific wildlife idle-break poses instead of deriving every secondary gesture from its primary idle. Preserve locomotion, collision, population, and shared world/Workshop preview binding. Audit every preview pose, locomotion suppression and cycle wrap.

## Field Test 661 (v0.661.0)

- Repair the duplicate rear-bounds local in the lift geometry regression. Keep all fitted glazing collision and alignment assertions.

## Field Test 660 (v0.660.0)

- Remove intersecting glazing at the stationary lift shaft and moving cabin corners. Preserve the floor, door travel, post envelope and matched collision; add exact fitted bounds and twelve shaft collision samples.

## Field Test 659 (v0.659.0)

- Keep the Web fortress regression aligned with the removed outdoor captions. Check all eleven district variants while retaining the real traversal, collision, and outpost sign-fit checks.

## Field Test 658 (v0.658.0)

- Fit both panoramic museum rear glazing corners to the adjoining pane faces without transparent intersections. Retain the corner posts, rear sill and original wall heights; add exact mesh-envelope and twelve collision checks near both bends.

## Field Test 657 (v0.657.0)

- Fit the top status panel to narrow and short viewports, keeping its text and progress display together and restoring desktop geometry. Cover compact and restored layouts in the presentation regression.

## Field Test 656 (v0.656.0)

- Fit the middle port training-room infill exactly to its two adjacent window wings, eliminating two 8 cm coplanar glass overlaps. Verify both seams at three heights on both sides without changing the shared walking route.

## Field Test 655 (v0.655.0)

- Adapt the bow glazing surface-contact regression to the fitted convex collider, sampling its actual interior face and shared miter edge. Preserve the same-pane contact and obstruction assertions.

## Field Test 654 (v0.654.0)

- Fit the lower HUD status card and radio status as one responsive stack, preserving the measured gap and restoring normal desktop geometry. Verify both controls stay inside short and narrow viewports.

## Field Test 653 (v0.653.0)

- Recover interrupted original-score crossfades immediately without discarding the still-audible outgoing recording. Keep stopped voices silent and preserve independent audio envelopes. Focused score integration checks exercise actual playback, radio, charging pod presentation, widescreen and exported recording availability.

## Field Test 652 (v0.652.0)

- Check all four bow furnishing footprints against the constructed, asymmetric glazing envelope and extend the bidirectional glass collision probe to three positions along each pane at three heights.

## Field Test 651 (v0.651.0)

- Preserve both wall mirrors on the fitted starboard glass by passing the nominal glazing envelope to the mounting system. Check the physical glass face and glazing dimensions without assuming a rectangular mesh.

## Field Test 650 (v0.650.0)

- Fit both starboard bow glazing panes to the exact same corner datum as their sill and header, preserving 24cm thickness, collision and original glass finish. Check the four shared vertices and bidirectional physical samples at three heights on each span.

## Field Test 649 (v0.649.0)

- Fit the measured single-line update notification using its actual Control extent and bottom-center pivot; avoid stale wrapped minimum heights and log viewport geometry on regression failure.

## Field Test 648 (v0.648.0)

- Fit the starboard bow sill and return at their shared miter, using identical convex collision and visible cross-sections. Preserve the port opening and verify both solid runs and the exact common corner.

## Field Test 647 (v0.647.0)

- Fit the radio status and Windows update notice in short and narrow viewports using stable logical text widths and bottom pivots. Preserve desktop margins, update the notice on resize, and exercise compact and restored layouts in presentation regression.

## Field Test 646 (v0.646.0)

- Join both bow window headers to their returns with a shared four-vertex miter instead of overlapping rectangular faces. Preserve the original glass, frame material, and collision. Check both shared seams and cap counts.

## Field Test 645 (v0.645.0)

- Separate the surface museum arrival title from the first bank directory. Add seven contrasting non-colliding directory backplates and longer viewing ranges for all fourteen label faces. The focused workshop suite verifies label fit, spacing, orientation, clear aisles and retained specimen contacts.

## Field Test 644 (v0.644.0)

- Keep navigation text on a stable logical canvas in very narrow windows, fitting its measured width and height together. Extend the resize restoration regression with individual panel diagnostics.

## Field Test 643 (v0.643.0)

- Fit the rear museum sill and crown into their side-rail profiles without coplanar overlapping surfaces. Verify both corners, vertical alignment, existing side widths and unchanged rear glazing collision.

## Field Test 642 (v0.642.0)

- Correct compact navigation placement using captured logical extents and rounded scaled offsets. Check transformed bounds rather than unscaled label offsets.

## Field Test 641 (v0.641.0)

- Preserve complete navigation text and reward notices in short windows by fitting the measured vertical stack and logical toast together; retain desktop layout and add compact viewport regressions.

## Field Test 640 (v0.640.0)

- Keep the Web road regression aligned with the removed outdoor sign poles. Verify six real junctions still have their original worksite structures, four solid bollard housings, and clear paved approaches.

## Field Test 639 (v0.639.0)

- Correct the native settlement regression's district node type; retain the real facade-caption and solid-structure assertions.

## Field Test 638 (v0.638.0)

- Fit Credits, Changelog and playtest marker panels even in extremely short windows while restoring their normal sizing. Share the folded-sleeve preview regression with the Windows presentation lane so it is executed on both platforms.

## Field Test 637 (v0.637.0)

- Remove decorative outdoor settlement and fortress facade captions while retaining functional dispatch and lift labels. Audit actual landmark builders and loaded fortress districts; geometry and collision remain unchanged.

## Field Test 636 (v0.636.0)

- Filter subpixel turbulence in the decorative Meridian motorcycle display haze while retaining its mean brightness and shared depth. Native rendering confirms near and distant display visibility.

## Field Test 635 (v0.635.0)

- Remove freestanding outdoor direction plaques and their physical poles at every landmark. Keep atlas routes and functional station labels. Verify the actual natural-landmark and Meridian approach builders do not spawn direction boards or leftover pole collision.

## Field Test 634 (v0.634.0)

- Stabilize the continuous fabric sleeve frame during parallel or degenerate poses. Freeze the same live surface topology, folds and normals for preview exports, with regression checks on extreme bends and shared mesh isolation.

## Field Test 633 (v0.633.0)

- Remove floating natural landmark titles and roadside worksite captions, including their sign-only poles and collision. Preserve actual direction plaques and functional relay signage. Verify all sixteen natural landmarks and four worksite families through their real builders.

## Field Test 632 (v0.632.0)

- Clear a paved edge where the newly solid roadside bollards overlapped it. Keep all four housings physical and leave the road and the surrounding fixtures in place.
- Check the actual paved overlap and verify that the existing junctions retain their original collision and the four fitted housings.

## Field Test 631 (v0.631.0)

- Add a real-renderer rain-hollow comparison on streamed terrain, separating standing film from general dampness and verifying that the mask leaves dry-weather pixels unchanged. Archive three same-camera captures.

## Field Test 630 (v0.630.0)

- Keep lift instructions, citizen dialogue and playtest status feedback within short viewports without discarding text. Preserve normal desktop geometry and extend the shared HUD regression to extreme window heights.

## Field Test 629 (v0.629.0)

- Retain original terrain grades along the Meridian promenade and recorded canopy contact corridor while feathering the surrounding hills over the wider 110m transition. Check the marked foliage pocket and both side slopes in the routing suite.

## Field Test 628 (v0.628.0)

- Correct compact title overflow on extreme landscape windows by fitting a stable logical composition rather than expanding its aspect ratio. Center the fitted layout and retain precise button and text bounds checks.

## Field Test 627 (v0.627.0)

- Keep the title menu and orbital artwork within compact windows by fitting the measured logical composition as a unit. Extend title regression checks to compact portrait and landscape layouts, button bounds, and normal desktop sizing.

## Field Test 626 (v0.626.0)

- Extend Meridian terrain feathering from 35m to 110m while retaining the 190m foundation datum and all surveyed pavement and ramp cuts. Sample the actual terrain on eight spokes in both platform layouts and bound the blend derivative.

## Field Test 625 (v0.625.0)

- Validate every anomaly pillar against independently reconstructed landmark and footing transforms in the headless Windows runner, rather than relying on dummy-renderer instance readback. Check actual vertices with sub-millimetre tolerance and compare renderer poses when available.

## Field Test 624 (v0.624.0)

- Match all seven branching pillar silhouettes at each of the sixteen Basin anomaly landmarks to their actual rendered mesh faces. Use one static shape per landmark, retain the small plinths and decorative photophores, and check every transformed pillar in the native routing regression.

## Field Test 623 (v0.623.0)

- Restore missing wildlife body geometry while preserving the original colors, draw budgets and collision. Verify that all twenty species submit their complete models.
- Update the Web regression checks for the current loadouts, reward IDs, relay-card sequence, rock arch, reload timing, support-arm poses and surveyed outpost geometry. No gameplay or release gate changes.

## Field Test 622 (v0.622.0)

- Fit the charging-pod rest selection and cancel control on narrow or short viewports. Reflow field radio status on resize without dropping text; verify both layouts and desktop restoration in the shared HUD regression.

## Field Test 621 (v0.621.0)

- Give roadside bollard housings matching physical collision across all four worksite families, retaining decorative light caps and shoulder placement. Validate exact mesh/shape alignment through the actual world batching path on both platform layouts.

## Field Test 620 (v0.620.0)

- Keep nine pause, settings, radio and reporting dialogs centered and within the viewport; exercise narrow, short and desktop restoration in the shared HUD regression.

## Field Test 619 (v0.619.0)

- Reduce initial decorative billboard coverage to 18% of the original quad area while retaining the original UV domain. Compatibility renderer comparisons at six phases and two viewing depths passed within one 8-bit channel step. This is not a measured whole-game FPS improvement.

## Field Test 618 (v0.618.0)

- Match the twelve exposed museum roof service rails to their visible physical profiles. Preserve decorative glazing skins and fixture clearances; probe each new rail underside.

## Field Test 617 (v0.617.0)

- Make both ramp collision shells match their full 30cm steel section, retaining the existing pavement collision owner. Share the already verified roof-shell construction and check physical depth on both approaches.

## Field Test 616 (v0.616.0)

- Keep status feedback readable on narrow screens with measured wrapping, responsive sizing and regression coverage.

## Field Test 615 (v0.615.0)

- Match collision to all eight hollow thruster nozzles and eight lower rims without closing the open throats or adding colliders to the luminous exhaust. Verify both sides of each shell and exact collision ownership.

## Field Test 614 (v0.614.0)

- Release stopped soundtrack streams before queued selection changes, preserving audible crossfades while preventing silent voices from holding up the next recording. Extend the focused score regression for interruption, fade envelopes, disable and restart.

## Field Test 613 (v0.613.0)

- Map port-ramp terrain grading and foliage clearance through the actual rotated station transform. Remove the misplaced cut on the opposite side, and assert live world-to-grade coordinates at all 21 lower-ramp and apron samples.

## Field Test 612 (v0.612.0)

- Clear terrain lattice and vegetation footprints from the port descent and apron. Keep a consistent physical landing shelf; probe terrain clearance through the full lower join and identify any remaining side contacts in the traversal test.

## Field Test 611 (v0.611.0)

- Recognize both independently authored arrival ramps as paved support at their actual height; preserve glazing mode above port access and add descent diagnostics without relaxing the traversal assertion.

## Field Test 610 (v0.610.0)

- Avoid repeated radio text layout when the displayed status has not changed. Extend imported garment pose and geometry regression coverage.

## Field Test 609 (v0.609.0)

- Match port access rail finish, physical surface identity and charcoal underside to the starboard ramp. Center the landing traction coordinates without moving the surface or collider. Extend real rider regression coverage to both directions on both independent approaches.

## Field Test 608 (v0.608.0)

- Retain the 28 physical museum window profiles, while restoring single-owner collision on both angled glazed returns. Keep the native museum walkthrough invariant and check that each return has one solid pane and three decorative profiles.

## Field Test 607 (v0.607.0)

- Match the physical collision of all 28 museum window profiles and six angled gallery-return profiles to the existing visible steel framing. Preserve the bridge opening and gallery layout; extend the geometry regression to verify each profile and exposed frame contact.

## Field Test 606 (v0.606.0)

- Retain a focused real-renderer celebration comparison: identical transparent-phase pixels, 1,400 to 1,372 decorative submissions and 4,600 to 4,572 viewport draw calls across 200 sampled frames in the CI fixture. Timing is observational, not a claim of Windows gameplay FPS improvement.

## Field Test 605 (v0.605.0)

- Add independent port-keel access via a second sloping lane, landing, fitted hull opening, deck guards and matching lighting. Feather its small Basin landing into the station datum. Test the new route and original starboard access on both standalone and integrated terrain.

## Field Test 604 (v0.604.0)

- Distinguish all eleven unlock notices with individual geometric emblems, identifiers and accent colors. Verify the card layout and identity in shared presentation regressions.

## Field Test 603 (v0.603.0)

- Let rain collect in shallow terrain hollows and drain off open slopes. Reuse the terrain mesh so the puddles add no collision or separate draws.
- Keep the training-to-Pressure Hall walkthrough clear of both the side glass and the low cover while retaining the full-capsule checks at the opening.

## Field Test 602 (v0.602.0)

- Correct the shared tutorial-to-Pressure Hall traversal regression to use the actual center of the 3.6 m opening; the previous test put the 34 cm radius capsule only 20 cm from the side glass. Check five full-capsule lanes, including two intentionally obstructed edges, and run the full real-player route in the mandatory Windows Meridian lane as well as Web.

## Field Test 601 (v0.601.0)

- Cache settled decorative celebration positions within each animation cycle and consolidate light transforms. Focused regression confirms the original trajectory, beam anchor and orientation, visibility and restart behavior. Actual frame-rate impact remains unmeasured.

## Field Test 600 (v0.600.0)

- Fit the playtest description dialog within narrow and short viewports while preserving its existing controls and validation.

## Field Test 599 (v0.599.0)

- Keep full frontier dialogue visible with measured wrapping and responsive placement. Cover narrow and wide screen layouts in shared regressions.

## Field Test 598 (v0.598.0)

- Merge fifteen opaque training-room structural panels into four room-local surfaces, retaining the original collision and separate transparent panes. Report mounted moving garage surfaces separately from the historical fixed-room budget, which retains its original limit and now includes the connector.

## Field Test 597 (v0.597.0)

- Keep complete radio status text, interaction prompts and destination names visible with responsive wrapping and measured layout. Verify narrow and wide HUD layouts.

## Field Test 596 (v0.596.0)

- Merge fixed training-gallery glazing frames into four room-local steel surfaces, preserving their exact geometry, collision, materials and individual fixture descriptors. Check the original Web draw budget against actual visible surfaces including the connector, without raising its limit.

## Field Test 595 (v0.595.0)

- Keep the Ghostlight ore cage visible at its parked floor across streaming. Fit an open boarding pocket and flush summit threshold, animate the two safety walls, and add a working ride lever within the cage. Verify grounded travel in both directions and separately test the cage arriving empty.
- Fold the held equipment across the player's chest near a solid surface instead of immediately shrinking it. Preserve hand contact, collision clearance, input, targeting, ammo and the unobstructed pose.
- Let the earned minigun leave the same cosmetic marks on static scenery as other kinetic weapons. Gridline energy, explosive effects and enemies remain separate.

## Field Test 594 (v0.594.0)

- Fit ten training-gallery window posts between their existing rails and lintels; seat four previously floating ceiling lenses against their actual roofs. Preserve glass collision and light positions, and regress all fourteen joins.

## Field Test 593 (v0.593.0)

- Reduce redundant celebration rendering by retaining settled billboard positions and hiding only the fully transparent animation tail. Independent regression covers four animation patterns, both fixture groups, exact phase visibility and restart. Frame-rate impact is not yet measured.

## Field Test 592 (v0.592.0)

- Run ladder pitch and suit rain-finish regressions in Windows and focused presentation fixtures. Verify wet material isolation and restoration of the dry finish.

## Field Test 591 (v0.591.0)

- Fit both Glasshorn crystal prongs and both secondary horns to the actual muzzle mesh, embedding their capped roots while retaining the original ornament tips and geometry budget. Extend the mandatory fauna roster regression to check all four physical facial seats.

## Field Test 590 (v0.590.0)

- Preserve ladder hand presentation at steep downward camera angles using horizontal facing checks. Verify planted hand continuity and away-facing culling.

## Field Test 589 (v0.589.0)

- Replace generic miniature fortress symbols with the existing indexed exterior architecture, retaining real horizontal positions, footprints, orientations and individual finish colors. Reuse a single display batch with relief-relative heights and no duplicate streamed scenes. Check every submitted miniature pose on both survey extents.

## Field Test 588 (v0.588.0)

- Retain nearby and centered museum specimens at full detail through vertical camera pitch and small mouse movements, while deliberate turns still update the selection. Preserve original material pigments in baked displays and discard invisible celebration fragments. Verify all 128 gallery models, field-textured flora, the detail cap and both miniature map extents in an independent workshop test workflow.

## Field Test 587 (v0.587.0)

- Guard expired cosmetic cache entries before typed access, and verify their cleanup when scenery is deleted. Extend imported torso and slide presentation regression coverage.

## Field Test 586 (v0.586.0)

- Fit all eight bow glazing mullions to the exact sill and header opening; retain the two bisected corner profiles, solid glass and existing port walk-through. Verify every profile's endpoints and preserve the concurrent cloud detail changes.

## Field Test 585 (v0.585.0)

- Require the full twenty-species fauna roster regression in the Windows release gate, including the new fitted eye and ornament attachment checks, mesh budgets, species profiles and living articulation.

## Field Test 584 (v0.584.0)

- Require a reachable security card after each summit victory, then swipe, tune and transmit at the relay. Older pending and unlocked saves remain usable.
- Make unexplored Atlas areas genuinely opaque and add slow Super recharge while actively traveling out of combat.
- Replace bright projectile impact balls with short chips, add static-surface marks and faint motion trails, and let soft foliage recoil along the visible shot path. Hard scenery and rigid tree trunks keep their own collision.
- Strengthen nearby foliage bending, eject the Breakbeam's visible shells and preserve seated rounds when interrupting its reload.
- Fade music out while looking straight at the audible charging-pod CRT, and add the full 4:24 electric guitar, brass and drums recording of House of the Rising Sun to the Crew Quarters jukebox.

## Field Test 583 (v0.583.0)

- Give reward announcements individual identifiers and accent colors, fit complete descriptions, show remaining display time, and cache text layout. Verify reward notices across multiple viewport sizes.

## Field Test 582 (v0.582.0)

- Introduce eighteen species-specific mature understory growth profiles. Forty percent of eligible dry remote understory plants grow 27–49% taller and 10–19% wider; keep shoreline, roadsides and station planting unchanged, without adding instances or consuming new random draws. Extend the flora regression across every mature profile.

## Field Test 581 (v0.581.0)

- Seat all six museum crossbeams against the real roof underside without reducing clearance. Fit twenty-eight gallery window profiles between their rails and bisect the two rear corners to stay inside the shared frame envelope. Verify the former beam gap's collision and every mullion height.

## Field Test 580 (v0.580.0)

- Fit long navigation and workshop instructions to portrait and landscape HUD widths without dropping prompt text. Share layout regressions between the Windows HUD and widescreen checks.

## Field Test 579 (v0.579.0)

- Select original, cached sliding friction sounds from the material beneath the player, with distinct acoustic families and a generic fallback. Keep movement and speed-dependent audio unchanged; verify actual floor contact, waveform distinctions, and cache bounds.

## Field Test 578 (v0.578.0)

- Rebuild the port glazing mullion rhythm as a single fitted perimeter: exact sill-to-brow height, one bisected post per corner, no duplicate trim at the stern join, and matching gallery finish. Validate every visible post and all three miter angles.

## Field Test 577 (v0.577.0)

- Give the long inboard port roof a visible structural load path using thirteen fitted posts and two longitudinal roof ties. Keep the central skybridge and lift access clear and verify deck, roof, collision and pedestrian clearance. Preserve the concurrent reward notice and traversal UI improvements.

## Field Test 576 (v0.576.0)

- Queue simultaneous reward announcements, clear stale notifications on campaign reset, and share reward and traversal UI regression checks with the Windows HUD suite.

## Field Test 575 (v0.575.0)

- Extend the sculpted-face eye fitting to the original Glasshorn and Lumawing, including Lumawing's two antenna roots. Keep Emberback's distinct heat-sensing vent design. Carry forward the concurrent museum flora texture restoration.

## Field Test 574 (v0.574.0)

- Fit eighteen facial appendage roots across nine Basin creatures to their actual sculpted faces. Preserve the original horns, bill, beak, mandibles and antenna silhouettes and verify the embedded root vertices and skin intersections without adding draw calls.

## Field Test 573 (v0.573.0)

- Keep equipment selection UI closed during traversal, restore the Super charge meter on completed rest, and show individual unlock notices without obscuring navigation or reporting prompts. Add regression coverage for these changes.

## Field Test 572 (v0.572.0)

- Fit the eyes of the seventeen newer Basin creatures to their real sculpted head or torso surfaces, retaining individual iris colors and dark orbital rims and pupils. Check both eyes on every species against its actual face triangles without adding mesh instances. Carry forward Field Test 571's celebration rendering optimization.

## Field Test 571 (v0.571.0)

- Reduce celebration billboard fragment work by calculating the shared animation timing at vertices while retaining the four original patterns, colors and fades.

## Field Test 570 (v0.570.0)

- Carry forward the training-gallery glazing, framing and seam improvements, correcting the geometry regression's local variable naming collision.

## Field Test 569 (v0.569.0)

- Fit matching frames to the three port training room windows and their connecting gallery. Weld the adjoining roof and glazing spans without coplanar overlap, and keep the shared material recipe consistent in preview and gameplay. Verify the actual collision seams and retained walking route.

## Field Test 568 (v0.568.0)

- Fit a continuous load-bearing roof frame along the Meridian skybridge: two longitudinal ties and thirteen ribs follow the existing window supports and maintain the full pedestrian passage. Check the fitted seams and physical collision.
- Carry forward the concurrent distant motorcycle and glazing material filtering adjustments and decorative globe shader optimization.

## Field Test 567 (v0.567.0)

- Distribute eight distinct mountain summits and six bounded lakes across the Windows outer frontier. Keep the original Basin layout and use the shared terrain survey for the in-game miniature and title globe.

## Field Test 566 (v0.566.0)

- Recompose all 33 original Western score cues with written melodies, diatonic harmony, varied acoustic accompaniment and a reproducible sampled-instrument renderer. Verify the complete score during Windows and web packaging, restore the omitted ambient cue without changing saved jukebox IDs, and retain outgoing audio across interrupted crossfades. The separate manual jukebox addition and existing audio routing remain intact.

## Field Test 565 (v0.565.0)

- Includes the Field Test 564 report fixes. The packed party check now verifies the actual Earth shader binding, alongside the rendered globe gradient checks.

## Field Test 564 (v0.564.0)

- Soften the three brightest original score tracks without changing the Music slider, crossfades, or recordings.
- Add an original instrumental of the traditional House of the Rising Sun to the Meridian jukebox, available offline and only when selected.
- Blend the Earth globe coast and edge colors into a softer gradient without changing the show timing.
- Keep blocked Remnants from spinning. Solo and duo guards can reposition between attacks without adding hits or skipping warnings.
- Give weapon reports a little more presence and four distinct takes per role, without adding voices.
- Animate lower-shell recoil and cloth settling on all nine Remnant defeats in full and crowd rigs.
- Make Glintweaver feet follow the actual travel direction during side steps and give stops a clear weight shift.
- Update the widescreen check to verify the clear HUD and the relocated Pause status and build labels.

## Field Test 563 (v0.563.0)

- Separate open-world commander warnings and impacts without changing their damage shapes.
- Give Cinder Kestrels a visible attack windup and recovery, and Rust Dredgers a distinct charging gait. Give both species their own defeat animations.
- Give ordinary Remnants directional mantle and ember follow-through in both close and crowd rigs.
- Let an armored enemy or fortress sentry survive a body hit while preserving its sidearm weak point and separate commander damage rules.
- Make the charging-pod TV fade the music further when you look directly at the screen without changing the Music slider or soundtrack.
- Seat floating bow and gallery lights against their supports, close display gaps, and keep the Meridian's existing walking routes.
- Clear a wider circle of Atlas fog when a relay tower is linked or an outpost is secured, including saved unlocks.
- Add Sky Bloom on the open port deck: aim for a virtual spark display or take a short arcade hop back onto the same deck.

## Field Test 562 (v0.562.0)

- Rolls forward the 561 report batch. Verify every Windows-only tower's new terminal unlock in native release checks.
- Give the Ghostlight Justicar a distinct armored silhouette. At mid-fight, two foundry shutters can rise into cover without obstructing the center or moving through an actor.
- Keep ordinary Remnant defeat motion continuous and retain its visible ash through the original fade.

## Field Test 561 (v0.561.0)

- Make title-screen reports upload to the paired inbox with one optional screenshot of the game window. Retry previously rejected title reports without losing their descriptions.
- Include all fixes staged in 560. Keep Atrium mirrors accurate while still retracting held models near outdoor scenery, and enable the new promenade material in Compatibility.
- Reveal the Atlas by exploring, with small starting halos around friendly settlements. Use physical trail cairns instead of roadside text, and give distant enemy forts a recognizable silhouette.
- Require an animated relay terminal handshake after defeating a tower commander. Keep old unlocks, clear the Ghostlight summit sign, and give hostile relays and wards their own architectural details and markings.
- Give bosses readable separate warnings, visible effects at impact, and a dodgeable response to predictable circling. Keep the original damage levels. Shorten idle gaps in small Basin skirmishes without changing group fights.
- Move status text to Pause and raise the minimap. Tuck a Cinder Kestrel's wing at close obstacles, and apply the existing one-hit sidearm role to actively attacking non-boss wildlife without changing neutral wildlife health.

## Field Test 560 (v0.560.0)

- Start new campaigns with a short VR movement and jump course, then walk out of the charging pod. Existing saves skip it.
- Give Ghostlight Relay a distinct industrial ore hoist, remove the marked sign, lamp, and blue tile, and keep the summit closed during the active encounter. Victory, death, or reset restores access.
- Fit the shotgun's visible support hand to its existing moving grip. Show the firing finger responding to a shot and retract the held model and hands together near scenery.
- Give Glintweavers separate walk and run cycles and a readable attack lead-in. Improve ordinary Remnant movement around obstacles and raise Ribbonwoods in the marked grove.
- Taper the Ghostlight road into a footpath and improve the Meridian promenade's close-up aggregate texture.
- Use Breakbeam, Gridline, Longbreath and M-10.1011.11 as the visible designations. Refine the existing action sound effects without changing music.

## Field Test 559 (v0.559.0)

- Correct the presentation regression for two new arrival-ramp connecting rails. Verify both original rails and both joins retain the intended wear-aware material.

## Field Test 558 (v0.558.0)

- Carry forward the 557 report fixes with the updated bark atlas checked at its actual resolution, and preserve the foliage motion culling margin.

## Field Test 557 (v0.557.0)

- Blend lighting across the Meridian north ramp without sudden reflection or glazing switches, and connect the visible bow rails to the ramp.
- Extend the marked pane, move displays inward, support the armory, and restore the missing hull silhouette on the credited Apollo–Soyuz display.
- Let nearby foliage bend aside without blocking traversal, and replace repetitive bark patterns with irregular, scale-aware grain.
- Open a walkable exit from the reported ravine and add two optional roadside cues toward Ghostlight Relay.
- Give Breakbeam a sharper initial shot sound without changing the soundtrack, volume settings, or gameplay.

## Field Test 556 (v0.556.0)

- Carry forward the ten playtest fixes from the 555 candidate while standardizing glazing frames on the existing museum support steel.

## Field Test 555 (v0.555.0)

- Replace the title illustration with an in-engine four-planet system and fix overlapping title text without changing Report Issue or navigation.
- Bring the Meridian promenade and boulevard to the same visual height at the join. Give the approach charcoal aggregate without the bright cyan guides.
- Reserve full-length energy beams for Gridline, including in Super mode, and replace opaque round shot flashes with brief local feedback.
- Fit Meridian searchlights to visible two-axis joints and make the slide pose extend one leg while the other stays tucked.
- Show the equipped Gridline exterior in both armory rows, and match the tint and trim across Meridian’s fixed glazing.

## Field Test 554 (v0.554.0)

- File a written report from the title screen without starting a game. Send it to your paired Windows inbox or export it locally, without recording gameplay.

## Field Test 553 (v0.553.0)

- Separate the Target Practice garage upper trim from its coincident structural lintel cap by 2cm on both faces. Preserve the entry height and check collision across three lanes.

## Field Test 552 (v0.552.0)

- Give the title its own Ashfall artwork, layout and navigation. Keep Pause separate, and preserve saving, Continue, updates and real options.
- Animate the sidearm out of and back to the right-hip holster, without changing input or equip cooldown. Show held models in Meridian mirrors.
- Give the charging-pod TV a curved cabinet and local collision with clear pod entry. Pause the reel with the game; add a small focus boost and lower nearby music only while the TV is audible.
- Use the supplied Apollo–Soyuz model and preserve its horizontal display and exact creator credit. Add exposed alpine mineral and lichen detail to the surveyed barren peak.
- Give the flight-deck searchlights visible lenses and fitted housings without changing their movement or lighting. Improve ordinary enemy presentation and frontier encounter pressure while preserving attack cadence and commander behavior.

## Field Test 551 (v0.551.0)

- Reduce redundant celebration light and transform updates, simplify decorative particle shader arithmetic, and add a rendered launch symmetry regression. Preserve the existing party effects and distance tests.

## Field Test 550 (v0.550.0)

- Replace white full-length standard shot streaks with brief existing shot feedback. Give the six-shot sidearm a 1.5-second reload and a one-hit ordinary-enemy role without changing commander damage.
- Shape tapered crowns and pointed branches, distinguish bark and ground-cover variants, and keep existing foliage placement and collision.
- Replace highway paint with inset mineral guides and weather the slopes with exposed tilted rock bands. Smooth Emberback recovery and remake the Cinder Kestrel's wings and tail without adding surfaces.

## Field Test 549 (v0.549.0)

- Guide the first Meridian outing to the actual Ghostlight Stoop Relay, not the relocated fortress. Remove the marked redundant exterior sign without removing nearby boards.
- Keep the arrival ramp shoulder solid from above but clear beneath it, freeing the recorded Basin walking point. Add a low survey wreck and persistent scout encounter on the marked sparse forest leg.
- Give waypoint towers continuous detailed shells; remove intermediate platforms and ladder-side cubes. Climb directly into the summit arena, keep existing relay unlocks, and safely recover older saves on removed platforms.
- Give the Ghostlight relay guard readable non-text shield panels, a distinct split halo, and alternating floor-sweep and shard patterns.

## Field Test 548 (v0.548.0)

- Connect the cleaning spray reservoir, neck collar, pump head, nozzle outlet and animated trigger with fitted inserts, support cheeks and a moving hinge pin. Keep the existing material batches, grip, mist origin and contact behavior. Add baked geometry and trigger-pivot regression checks.

## Field Test 547 (v0.547.0)

- Add an original tabletop Apollo–Soyuz docking tribute to the Meridian jukebox, with distinct command, service, orbital and descent modules, docking adapter, solar wings, display stand and plaque. Batch the decorative geometry into four material surfaces without changing collision or radio interaction.

## Field Test 546 (v0.546.0)

- Equip the Bold Seal holster on the right hip of the on-foot player, seated rider and full model preview. Show the existing sidearm handle when stowed and add a cosmetic draw sweep when selected, without changing equip time, ammo or combat behavior.

## Field Test 545 (v0.545.0)

- Restore the verified bow window and pillar-return geometry after the proposed miter conversion exposed incompatible assumptions in existing regression systems. The verified continuous port glazing and trim from Field Test 544 remain in place. Defer the bow geometry redesign until its compatibility can be established.

## Field Test 544 (v0.544.0)

- Fit the four port glazing segments, four upper brows and four lower sills to a continuous mitered perimeter. Remove overlapping box ends while retaining the original deck and roof datums, window material, mullion spacing and solid convex collision. Verify matching cross-section corners at all nine joined profiles.

## Field Test 543 (v0.543.0)

- Widen the four external racetrack supports from 1.55 to 2.35 meters along the fore/aft axis. Preserve their existing slope, transverse thickness and glass clearance, and verify matching visible and collision dimensions in the museum walkthrough.

## Field Test 542 (v0.542.0)

- Align the central museum-to-atrium canopy and its two tapered returns on a shared slope, thickness, and common end profiles. Eliminate the overlapping center edges and inconsistent roof finish while preserving the outer glazing and established cover. Add seam vertex, surface-height, material and collision tests.

## Field Test 541 (v0.541.0)

- Align the skybridge's port and museum roof joins to the exact main roof end planes, and fit the port return walls and lower glazing trim flush with the continuous panes. Preserve the original roof exterior extents, headroom and walking width. Add seam and support probes.

## Field Test 540 (v0.540.0)

- Give distant Kickstart display panels, cradle, exhaust and sky beams a shared depth projection to retain true relative occlusion. Keep the original near-view projection and clear the shared mode when the show retracts. Add a real-renderer rear-light occlusion witness.

## Field Test 539 (v0.539.0)

- Fit amber racetrack light strips to the actual polygonal guard caps, clear of the outer retractable glazing foot. Preserve the original marker count, entry opening and collision surfaces. Add precise height, chord footprint and clearance regressions.

## Field Test 538 (v0.538.0)

- Refine distant Meridian show lighting: preserve the true long axis of each hull and exhaust accent, shrink only its cross-section under magnified optics, retain minimum angular readability, and reduce excessive additive glow. Add a real-renderer comparison of the corrected hull strip.

## Field Test 537 (v0.537.0)

- Remove the yellow Workshop map pin's visible block while retaining the surveyed coordinate. Mirror actual Earth and motorcycle folding, raising and rotation state, and add tiny synchronized spotlight cones with no additional dynamic lights or collision. Add both survey extent regressions.

## Field Test 536 (v0.536.0)

- Restore the charging pod TV’s original audio at low volume. It fades out by six meters and follows the Effects volume control. The black-and-white picture and jukebox audio are unchanged.

## Field Test 535 (v0.535.0)

- Fit framed side panes and a glazed transom into the oversized Tutorial entrance, preserving an always-open central pedestrian passage without restoring the shutter. Close the three training lintel-to-roof slots and verify glass collision, doorway clearance, framing and the independent existing entrances.

## Field Test 534 (v0.534.0)

- Move the starboard searchlight beside the widening gallery return clear of the diagonal glass. Preserve its swept housing, mount, and beam alignment, and test the full swept clearance and deck footprint.

## Field Test 533 (v0.533.0)

- Separate the elevator floor finish from the stationary deck planes at both docking levels to avoid coplanar flickering. Keep physical support at the original datum and move the luminous floor trim with the finish. Add floor clearance and trim alignment regressions.

## Field Test 532 (v0.532.0)

- Mount a small black-and-white television outside the Meridian charging pod. The western reel loops silently and pauses when the player moves away. The pod remains fully accessible.

## Field Test 531 (v0.531.0)

- Allow bounded, camera-relative walking inside the travelling Skyway elevator, preserving normal look input and returning ordinary locomotion at arrival. Keep the passenger clear of cabin walls and doors, suspend directional movement for modal UI, and test the real player controller during a lift trip.

## Field Test 530 (v0.530.0)

- Fit the upper elevator landing floor and both guardrails to the exact polygonal racetrack edge. Remove coplanar floor overlap and rail protrusions, preserve the approach and thickness, and match guard heights. Add seam and collision regression probes.

## Field Test 529 (v0.529.0)

- Update the Workshop survey's Meridian miniature to reflect the current twin-keel design, connected skybridge, port lift and raised circular racetrack. Preserve the surveyed map location, music show anchor and single instanced draw batch; test both map borders and the new silhouette.

## Field Test 528 (v0.528.0)

- Add rotating miniature Kickstart motorcycle and YMCA Earth displays above the surveyed Meridian pin on both workshop terrain maps. Lazily reuse the existing authored model and globe finish, freeze rotation with gameplay suspension, hide on ordinary songs, and avoid physical or giant-world display effects. Add table-state regressions.

## Field Test 527 (v0.527.0)

- Light Workshop weapon displays with one shared, soft setup instead of a shotgun-only spotlight. Near models and distant previews share the lighting, with no change to held finishes.
- Keep the original Gridline body out of the held view so only the approved model appears in standard and Super forms. The coolant animation still runs.

## Field Test 526 (v0.526.0)

- Replace overlapping rectangular keel-edge rails and light strips with continuous mitered geometry. All sixteen corners share the same welded profiles, preserving the three transit openings, original rail height and matching collision. Add closed-mesh, clearance and corner-contact regressions.

## Field Test 525 (v0.525.0)

- Expose all 32 original score tracks individually in the physical Meridian jukebox and portable picker, preserving the seven ambience presets and automatic soundtrack mode. Manual original-score selection crossfades, holds through mood changes, and releases when another station is chosen. Add catalogue and transport regressions.

## Field Test 524 (v0.524.0)

- Stabilize distant YMCA globe geography against ambient tint and specular changes. Fade the physically lit tile surface into the existing geographic landmark emission, keeping the close-detail finish and projection intact. Add contrasting ambient render comparisons.

## Field Test 523 (v0.523.0)

- Stabilize the distant Kickstart display finish against unrelated ambient color and specular changes, retaining authored paint, directional surface relief, nearby materials and the existing projection. Add a real-rendered warm/cool ambient comparison at magnified distance.

## Field Test 522 (v0.522.0)

- Close the three narrow roof strips outside the port lift enclosure. Align the shaft aperture and roof classification with the actual glass dimensions, retaining the inboard opening and full cabin clearance. Add bidirectional roof-collar and cabin-envelope regression probes.

## Field Test 521 (v0.521.0)

- Close the port roof into a 24 cm section with matched underside and perimeter/shaft fascia, preserving the top datum and lift aperture. Add collision-thickness and workshop observer visibility regression checks.

## Field Test 520 (v0.520.0)

- Allow workshop model placement on a clear floor or raised surface under the reticle, up to 3.8 m away, with the existing overlap and settling checks. Preserve the fixed nearby-floor fallback, automatic staging table, loan cap and return-to-plinth behavior. Add an elevated-surface regression outside the automatic table radius.

## Field Test 519 (v0.519.0)

- Scale the distant performance hull trim readability boost by camera projection, so narrow binocular views retain the original strip thickness instead of magnifying an already enlarged optical proxy. Add real-rendered wide and magnified comparisons.

## Field Test 518 (v0.518.0)

- Replace the overlapping bow and portal window corner posts with a single shared bisected profile at each glass bend. Extend the separate mullions to the full pane height, preserve the existing glazing collision and clear port passage, and verify placement, orientation and profile count.

## Field Test 517 (v0.517.0)

- Keep transparent window rendering for observers on the museum roof, elevated gallery edges, pitched canopy, bow roof and extended bridge-neck roofs. Preserve the original outdoor lighting and remote opaque glass mode. Add roof/edge observer regression coverage.

## Field Test 516 (v0.516.0)

- Seal all six lower skybridge glazing and neck-wall edges to the deck, overlap the opaque port neck at its join, and align the two transparent spans on each side without coplanar overlap. Match the shoe rails and add bidirectional seam and entrance clearance checks.

## Field Test 515 (v0.515.0)

- Extend all three museum gallery panes and the bridge transom into the underside of the roof, and the rear pane down behind its existing sill. Seal the five former collision gaps without adding redundant bodies or narrowing the bridge entrance. Add bidirectional seam probes.

## Field Test 514 (v0.514.0)

- Close the roof and deck seams on the straight port training elevation and its three chamfered glazing returns. Align all four brow and sill pairs with the roof/deck datums and add matched trim collision; verify eight two-sided seam probes without changing entrance widths.

## Field Test 513 (v0.513.0)

- Skip tile hashes, rainbow palette and seam shading on the fully distant performance globe while preserving the same geographic silhouette, color and roughness. Extend rendered regression coverage for far-detail invariance. GPU frame-time gains remain unmeasured.

## Field Test 512 (v0.512.0)

- Gate local-only performance lights beyond the scene clipping distance with an 800 m allowance. Avoid submitting invisible near-range distant hull trim, restore nearby lighting on approach, and preserve the globe, beams and optical effects. Add near/far/return regression coverage. GPU frame-rate improvement is not yet measured.

## Field Test 511 (v0.511.0)

- Slow performance dome and hatch travel to 2.4 seconds, and extend the packed lift and unfolding sequence to 9.8 seconds. Keep the original retraction duration, collision gating and payload-swap order; verify measured opening progress and clearance throughout both shows.

## Field Test 510 (v0.510.0)

- Choose mirror capture resolution and update frequency by the distance to the actual bounded reflective pane rather than its center. Preserve the shared viewport and detail hysteresis, with regression coverage for edge approaches and observers beyond the glass boundary.

## Field Test 509 (v0.509.0)

- Replace the paper-thin arrival roof and both museum/atrium canopy returns with closed 24cm metal sections, retaining the top datum and solid matching underside and fascia. Verify both-sided roof collision and all three closed sections in the geometry regression.

## Field Test 508 (v0.508.0)

- Rotate the assembled Kickstart display around its stationary cradle, preserve its established 640 m size, and return to the original hatch orientation during stowing. Stabilize distant chopper materials by physical camera range, and add paused, stowed and magnified render checks.

## Field Test 507 (v0.507.0)

- Make the performance globe's geographic detail transition aware of its world-space radius. At landmark range, fade tile albedo, metallic reflections and roughness as well as emission to suppress moving seam shimmer. Add actual-render checks at 2 km and 44 km.

## Field Test 506 (v0.506.0)

- Reduce outdoor weather amplitude from .36 to .22 without reducing the Meridian engine bed. Increase manually selected original score by 4 dB and automatic original score by 2 dB. Preserve Music/SFX routing and existing crossfades, and verify playback gains.

## Field Test 505 (v0.505.0)

- Give both racetrack guards closed 32 cm shells, solid upper caps and closed ends without blocking the entrance throat. Fit elevator wayfinding beyond the overlapping tower band and preserve normal depth testing. Add native geometry regression checks.

## Field Test 504 (v0.504.0)

- Keep the mounted rider camera seated on the collar through fast banks and slopes, with an obstruction-safe upper-body follow pose.
- Keep held models in front of the Atrium mirror, without changing aiming or degrading the world reflection.
- Add detailed museum radio and flashlight displays; use the museum binocular model when held.
- Animate the Skyway glass doors with safe boarding and unload timing.
- Give canopy leaves solid branch-mounted geometry and separately filtered leaf details.
- Remove the marked starboard bench, Basin survey table, and single floating light at the Skyway entrance.

## Field Test 503 (v0.503.0)

- Explicitly initialize the glass and opaque steel opening uniforms before the first update. Guard the geometry regression against missing shader parameters so failures are reported without aborting the test runner.

## Field Test 502 (v0.502.0)

- Add a bounded low-register motorcycle show resonance using the original cached engine loop. Crossfade with the existing show mix, route through SFX, and stop independently on ordinary music, dismount or audio suspension. Add playback, fade, cache reuse and lifecycle tests.

## Field Test 501 (v0.501.0)

- Render physical dome steel as opaque depth-writing geometry rather than routing solid framing through translucent glass blending. Keep identical vertex deformation, portal clearance and collision; test matching parameters and retraction.

## Field Test 500 (v0.500.0)

- Avoid duplicate globe center transform writes, unchanged pedestal visibility and collision updates, and redundant settled transforms. Add 120-sample headless YMCA CPU submission timing (mean, median and p95), with a stable-center and foundation regression; no claim of GPU FPS.

## Field Test 499 (v0.499.0)

- Cache stationary fixture phases and base energies, avoid unchanged material/visibility writes, and avoid paused beam transform updates. Preserve the live palette and pulse. Add cached-phase/pause regressions and explicitly gate Windows on the HUD minimap suite.

## Field Test 498 (v0.498.0)

- Extend the bounded show heartbeat to emissive route guides, windows, room lenses, atrium signals, canopy diffusers, quarters displays and the cabin floor strip. Restore ordinary day/night material gains after shows; add synchronized emissive pulse checks.

## Field Test 497 (v0.497.0)

- Add animated Earth and motorcycle badges above Meridian on both Atlas and local minimap. Derive the badge from the active display payload, share drawing code, refresh the Atlas only while visible and active, and restore the ordinary station marker after the show. Add show-state checks.

## Field Test 496 (v0.496.0)

- Refine the museum utility exhibits with a sculpted flashlight lens, bezel, tail cap, grip rings and switch, plus a radio speaker grille, separate dials, guards, antenna socket and carry handle. Add geometry regressions.

## Field Test 495 (v0.495.0)

- Restore release validation for the ten report fixes introduced in Field Test 490. Correct the Farline capacity and sidearm animation assertions and recognize the Time Stop success marker.

## Field Test 494 (v0.494.0)

- Show the actual Meridian twin-keel footprint, lower bridge, arrival ramp and both race-track boundaries in the local HUD map. Reuse authored geometry constants and world transforms, cache the linework, clip to the circular HUD and retain the fallback symbol if geometry is unavailable. Add map-scale and clipping regressions.

## Field Test 493 (v0.493.0)

- Keep the decorative motorcycle exhaust aligned with the body and cradle at distance by sharing the same projection anchor, extent, view-range remapping and culling allowance. Add a distant rendered exhaust comparison and source checks for shared projection inputs.

## Field Test 492 (v0.492.0)

- Enhance the existing unfolding Earth globe with original procedural mountain ridges, arid regions, coastal shelves, terrain texture, cloud wisps and surface roughness variation. Retain the original fold mesh and distant landmark shading; fade extra surface work out at distance. Add a real-rendered surface-detail comparison.

## Field Test 491 (v0.491.0)

- Replace flat-looking dome trim with physically deep .54m steel framing around .18m glazing, continuous ring ribs and portal framing. Merge matching collision into the existing shell and retract all steel with its glazing. Add depth, collision and visibility regression witnesses.

## Field Test 490 (v0.490.0)

- Add the marked center-bay side garage. Remove the two low corridor dividers while retaining the overhead closures.
- Clear the four raised track infield blocks. In the tutorial, replace stationary plates with two solid obstacles and spread the five live mannequins out.
- Give all Tutorial and Foundry mannequins the same display prop, and fit their rendered support gloves to it through movement.
- Remove the steady blue dot from both Meridian ramp sentries and let them sweep the area at idle.
- Land unlocked waypoint travel on the summit deck and make the Farline carry 12 rounds by default.

## Field Test 489 (v0.489.0)

- Verify exhaust payloads from the CPU data actually submitted to the renderer instead of reading the headless renderer's MultiMesh data. Retain the rendered exhaust witness.
- Add a gentle continuous double heartbeat pulse to Kickstart show fixtures, beams, perimeter accents and lights, with a bounded brightness range and crossfade into ordinary lighting. Add a bounded pulse regression.

## Field Test 488 (v0.488.0)

- Crossfade Kickstart red and YMCA rainbow lighting over 1.2 seconds throughout the station and player headlight, including the engine mix. Keep the physical hatch sequencing unchanged.
- Add stylized bright exhaust cores which cool into the existing smoke batch; no additional particle nodes or collision. Add regression checks for intermediate palette mix and hot/cool exhaust samples.

## Field Test 487 (v0.487.0)

- Kickstart clears rain and stale overcast, tints the motorcycle headlamp red, and blends in a deeper, louder engine mix with +4 dB idle / +6 dB drive headroom adjustment. Normal and YMCA mixes restore when switching shows.
- Increase smoked dome exterior opacity from .58 to .66 and interior opacity from .16 to .22, retaining separate translucent faces. Add regression checks for the show-specific state and tint.

## Field Test 486 (v0.486.0)

- Give Meridian's panoramic museum articulated steel roof crossbeams, knee braces, longitudinal stringers, integrated ceiling diffusers and service rails. Keep the original gallery envelope and aisle clear.
- Add a dedicated fitted field-equipment exhibit with labeled flashlight, binoculars and radio models, backboard, shelf collision and integrated lighting. Preserve the original material displays. Add structural, exhibit and pedestrian-clearance regression checks.

## Field Test 485 (v0.485.0)

- Add desktop close-up mirror captures (1920x960 balanced, 2560x1280 high) with 4m entry/5.5m exit hysteresis; retain existing distant and web budgets, one shared viewport, explicit linear filtering, and depth-relative reflection range. Forward selected mirror quality to the parked motorcycle display. Add near/far capture policy regressions.

## Field Test 484 (v0.484.0)

- Update the actual racetrack gameplay regression to expect the new elevator obstruction prompt while retaining its grounded-player, health, swept-descent and escape checks.

## Field Test 483 (v0.483.0)

- Update elevator regression witnesses to require the new physical elevator sign and accept either closed cabin door or landing guard as the first ray hit, while independently requiring the landing guard collision and both cabin doors.

## Field Test 482 (v0.482.0)

- Enclose the Skyway moving elevator cabin with a roof, rear wall, glass sides, solid doors, framing and ceiling lights. Cabin doors close during transit and retract at either landing, with matching collision on the original moving body. Preserve the shaft gates and rider transport. Add cabin collision and arrival regressions.

## Field Test 481 (v0.481.0)

- Remember the selected utility across restarts using validated control preferences. Preserve the selection when resetting audio or adjusting other options.
- Reduce the outdoor wind/water-like ambience component from .66 to .36, raise the original manually selected background score by 4 dB and the automatic score by 2 dB. Preserve independent volume controls and quiet radio variants. Add the ambience warmup regression to Windows source gates.

## Field Test 480 (v0.480.0)

- Separate station show lighting from the YMCA-only settlement effects; extend Kickstart red to Arena interior fixtures and route-guide lighting with normal day/night restoration. Avoid repeatedly updating stationary hatch collisions, hidden globe reflections, unchanged unfolding uniforms and paused exhaust transforms.

## Field Test 479 (v0.479.0)

- Fix GDScript unary-operator precedence in the cradle-anchored vibration transform so the full Windows import and release suite can compile. Preserve exact cradle contact.

## Field Test 478 (v0.478.0)

- Double the decorative chopper to 640 m while compressing its packed panels into the original well. Anchor vibration at the cradle, bridge the mast with a fixed mount, and size the long-range proxy to the actual enlarged geometry. Add near/far rendering and contact tests.
- Use neutral black smoked dome glazing, stronger exterior tint and opaque steel-colored glazing ribs.

## Field Test 477 (v0.477.0)

- Add two direct show buttons in the radio picker, keep the dome open when swapping fully parked show payloads, and lock Kickstart to the night clock. Meridian show fixtures and spotlights now use red lighting for Kickstart; the chopper wheels turn in the forward-facing direction.

## Field Test 476 (v0.476.0)

- Promote the existing Kickstart gameplay regression to the embedded Windows release gate. Add explicit Thunderstruck rain/transport and real-renderer lightning comparisons so the song effects must remain functional in every new release.

## Field Test 475 (v0.475.0)

- Correct the dome thickness regression witness: the entrance interrupts the negative-X edge, so measure the matching complete positive-X edges. Add a real-renderer check of the two tinted faces against a bright background.

## Field Test 474 (v0.474.0)

- Rework the racetrack dome into an 18 cm double-skin shell with framed exposed edges, lighter outside tint, subtle inside tint and a taller central entrance aligned with the existing lift approach. Both skins and their edges retract together; closed collision follows the authored geometry.

## Field Test 473 (v0.473.0)

- Tap J to skip, double-tap to restart the current song, or hold to choose a track. Cancel deferred skips on modal transitions.
- Fade the receiver recording and crackle on game-over before releasing their resources.
- Slow the racetrack dome and hatch movement to 1.5 seconds in both directions; retain full opening for YMCA and Kickstart only and verify payload clearance.

## Field Test 472 (v0.472.0)

- Reduce YMCA globe vertex work after unfolding and reuse shared coastline/tile calculations. Skip invisible firework shading and compute the default burst trails only when needed. Add rendered equivalence and spent-volley checks; frame-rate improvement is not yet benchmarked.

## Field Test 471 (v0.471.0)

- Kickstart My Heart raises a 320-meter chopper from Meridian's existing hatch and telescopic mast. Its 32 reusable show panels fold out, both wheels spin, and the suspended frame idles with twin exhaust plumes. YMCA still deploys its own globe.

## Field Test 470 (v0.470.0)

- Match the fixed garage header to the clean shutter steel and seal the narrow upper lintel-to-roof seam with a fitted solid closure. Preserve the existing shutter movement and add material and geometry regressions.

## Field Test 469 (v0.469.0)

- Add a retractable one-way tinted glass racetrack dome with a clear port entry, solid closed shell, and a full opening synchronized with the globe hatch. Cover normal, moving, fully open and restored states in regressions.

## Field Test 468 (v0.468.0)

- Skip repeated inactive and unchanged paused settlement party updates; update burst style and scale only at volley boundaries, and gain and far-clip uniforms only on changes. Preserve pause, fade, restart and distant visibility with regression coverage.

## Field Test 467 (v0.467.0)

- Halve the folding Earth diameter from 1280 to 640 meters, preserving the fitted collider, storage and dock clearance. Cache fixed light fixture phases and perimeter membership once per activation; skip unchanged pole transforms. Update the actual geometry and optical tests.

## Field Test 466 (v0.466.0)

- Move the seven fitted material display shelves, supports and specimens two meters inward together. Preserve the central museum aisle and a window-side service strip, with collision and exhibit-alignment regressions.

## Field Test 465 (v0.465.0)

- Construct the globe convex shape from unique authored mesh vertices instead of the mesh hull-cleaning helper; retain the bounds assertion and log the measured extents for diagnosis.

## Field Test 464 (v0.464.0)

- Fit a single convex globe collider to the actual closed faceted mesh, including its dock inset and rotation. Keep collision disabled during unfolding and stowage; add shape-envelope and transform regressions.

## Field Test 463 (v0.463.0)

- Preserve screen-space thickness of distant cosmetic hull accents; sample the packed globe silhouette at full pixel resolution and measure trim against a fresh blank control. Keep the existing visibility and folding assertions.

## Field Test 462 (v0.462.0)

- Expand the YMCA Earth globe to 1,280 meters across with the same 362 folding panels and twenty-stage pole.
- Keep the globe, searchlights, fireworks and hull accents visible from five miles and beyond, and relocate the ridge blocking the Meridian's northeast approach.

## Field Test 461 (v0.461.0)

- Fix explicit Vector3 typing in the raised racetrack guard regression after Windows CI exposed a test parse error. Preserve the barrier geometry and all assertions.

## Field Test 460 (v0.460.0)

- Raise the inner racetrack guard from 0.52 m to 1.13 m to match the outer barrier. Keep both render faces and collision aligned, preserve the lift entry, and test the raised guard from both sides.

## Field Test 459 (v0.459.0)

- Replace the opaque port room connector with aligned glazing, match the former middle entry pane thickness, and frame the joined frontage without duplicate collision. Add continuous frontage and material regression checks.

## Field Test 458 (v0.458.0)

- Lift the 320-meter Earth globe on a twenty-stage telescopic pole. The sleeves extend sequentially, overlap at their collars, and retract before the infield hatch closes.

## Field Test 457 (v0.457.0)

- Connect the port arrival pillar and diagonal window with a framed upper transom while preserving the walk-through below. Add matching collision and clearance regressions.

## Field Test 456 (v0.456.0)

- Deploy a 320-meter Earth globe during YMCA, twenty times the original diameter. The 362 packed plates tessellate into full-size sections once they clear the ship.
- Raise the globe's underside roughly 104 meters above the track and aim its rainbow beams back toward the deck. Preserve the original hatch and the existing fireworks.

## Field Test 455 (v0.455.0)

- Deploy a 56-meter Earth globe from the Meridian infield during YMCA. The 362 rigid plates (12 pentagons and 350 hexagons) rise in a packed stack, unfold into a shell overhead, then return through the original hatch.
- Extend the pedestal about 25 meters above track level, keeping the racing lanes clear underneath. The fireworks are unchanged.

## Field Test 454 (v0.454.0)

- Add the YMCA arcade bike charge bonus and smoothly changing rainbow headlight, retaining the regular charge state and restoring the warm headlight on exit. Add radio integration regressions.

## Field Test 453 (v0.453.0)

- Give all eleven Meridian searchlight mounts and optical heads fitted collision. Head collision follows the existing animated pose and persists when the song stops; the visible beams remain cosmetic. Add regression checks.

## Field Test 452 (v0.452.0)

- Extend indoor classification beneath the covered port stern and preserve transparent glass when standing on the port roof. Share the roof height and footprint, excluding the lift opening; keep rooftop lighting outdoors. Add boundary and glazing regression checks.

## Field Test 451 (v0.451.0)

- Continue port training glazing along three covered exterior chamfers, with matching solid panes, brow, sill and mullions. Keep the bow entry and inboard access open. Add two-way ray and framing regressions.

## Field Test 450 (v0.450.0)

- YMCA fireworks now launch much higher and burst substantially larger. Settlements rotate four shapes: chrysanthemum, willow, double halo and palm, with the same styles also used on the Meridian.
- Keep distant fireworks visible beyond the normal camera cutoff without drawing more terrain. The Earth globe is unchanged.

## Field Test 449 (v0.449.0)

- Extend port training glazing and framing to both straight roof endpoints. Give the eight thruster housings and eight core plates matching static collision, while keeping luminous exhaust cosmetic. Add physical geometry regressions.

## Field Test 448 (v0.448.0)

- Add matching stationary collision to the YMCA globe well support, active only when visible. Frame the bow and museum end windows without changing clear-glass tint or adding duplicate collision. Add geometry and deployment regressions.

## Field Test 447 (v0.447.0)

- Align the friendly-settlement YMCA spotlights with their animated rainbow cones; add regression checks for orientation, origin, pause and song exit.

## Field Test 446 (v0.446.0)

- Restore the North Ramp sentries' gunmetal colorway, lengthen the arms, fit ball joints at shoulder, elbow, and wrist, and …26036 tokens truncated… regression checks. Runtime verification pending.

## Field Test 201 (v0.201.0)

- Expand true geometric relief to ten more Museum faces: layered rock, quartz-veined stone, verdigris copper, patinated bronze and hammered nickel, on both floor and wall. Distinct course spacing, beveled forms and finish pigment variations retain the shared mesh and the original flat contact planes. Keep the existing geometry ceiling; add catalog/face coverage regressions. Runtime confirmation pending.

## Field Test 200 (v0.200.0)

- Extend measured physical sign fitting to training instruction boards, return connectors, pressure hall captions, Atrium portals, upper-floor directions, and Museum entrance/map headings. Fade distances now use the rendered width rather than character-count estimates. Preserve existing navigation and room geometry. Added bounds regressions; runtime pending.

## Field Test 199 (v0.199.0)

- Repair the web wildlife regression by extending the lower contour of Emberback's abdominal relief while retaining the embedded top edges and existing triangle count. Keep the original ventral-geometry assertion unchanged.
- Add directional terrain shading, separate ocean highlights, raised cloud shadows and stronger curvature-dependent illumination to the green planet. Keep disk position and radius, detail-distance fade, and cubemap scheduling. Runtime and marked optics screenshot validation pending.

## Field Test 198 (v0.198.0)

- Shape the live yellow microfiber cloth like the supplied hand-held reference: gathered upper fabric, a longer flared hanging skirt, asymmetric fold ridges and a textured weave. The held centre stays anchored; the hanging axis follows gravity and blends back toward a flatter sheet for horizontal wiping. Preserve the standalone Museum towel dimensions and existing contact controls.
- Increase cloth mesh subdivisions and culling bounds; reconstruct deformed normals for fold shading. Extend orientation and contact regression coverage. In-game visual comparison pending.

## Field Test 197 (v0.197.0)

- Rebuild the twelve original plant exhibit proxies from current authored canopy and understory geometry, including Ribbonwood Groves. Retain existing cache, scale policy, original triangle budget and old-mesh fallback. Synchronize refreshed in-memory library meshes with the displayed models.
- Close the 60 mm gap between vertically stacked Atrium window rails by extending both opaque rails to overlap by 30 mm. Preserve the glass and passage layout. Add seam ray checks on both sides and plant proxy/cache regression checks. Screenshot and runtime confirmation pending.

## Field Test 196 (v0.196.0)

- Increase the Basin table survey to 73 by 73 samples (5,329 vertices), narrow the route inlay, and add compass labels. Red map symbols identify outposts whose commanders are already defeated in the current campaign, without modifying campaign state.
- Add two-way material-bank directory signs and cross-room aisle inlays. Improve specimen labels with larger readable glyphs, thinner outlines and greater display range. Preserve sample contact IDs and walkable lanes.
- Add eight geometric relief faces for cast concrete, aluminum, Meridian enamel and oxide, bringing the total to 55. Keep the shared material and flat contact planes. Extend existing Museum and workshop regressions; CI and visual performance pending.

## Field Test 195 (v0.195.0)

- Replace supplemental folded grass cards with closed thin leaf meshes across all six biomes. Keep placement seeds, six mesh variants, collision policy, and 630-clump cap; bound geometry to 24 triangles per clump.
- Fit eleven frontier sign placements and district frontage signs to explicit areas using the existing font-aware helper, including bay headers, market stalls and route labels. Preserve all wording and placement. Extend flora and district geometry checks. In-game appearance and performance remain pending.

## Field Test 194 (v0.194.0)

- Refresh the static Museum wildlife previews for all twenty species from current authored geometry and colors. Reuse the bounded preview cache and retain an old-mesh fallback if rebuilding fails. No changes to wildlife movement or collision.
- Display complete queued report descriptions, including 1,000-word notes, instead of clipping at 420 characters. Keep report files, ownership checks, and upload behavior unchanged.
- Add regressions for current wildlife geometry, cached preview reuse and full queued notes. CI and Museum startup performance pending.

## Field Test 193 (v0.193.0)

- Expand the green world's optical detail with fractured coastlines, shallow seas, forest moisture, mountain ridges, ice caps, layered cloud banks and cloud shadows. Refine ringed giant jets and cyclones, fine ice lanes and small satellite craters. Fade subpixel detail and preserve the fixed sky positions and existing atlas budget.
- Show the authored Marshal chest contact segment in the lower-body first-person rig, fitting its actual mesh bounds to the existing torso pose. Retain a procedural garment fallback and hide the chest in alternate action poses.
- Add a bounded, headless padded neckline insert to connect the seated rider's collar to the rendered eye-relative neck point when banking. No camera, steering, weapon or collision changes. Extend sky/body/bike regression coverage.

## Field Test 192 (v0.192.0)

- Add distinct short original pause and resume receiver cues to the manual radio toggle. Preserve the recording, playhead, shuffle, mixer path and silent game suspension. Lazily create cue resources and stop any cue on suspension or station clear.
- Increase cloth drape, anchor its hand footprint and expand the supported area under pressure. Preserve contact-plane clamping and tangential sag. This remains a contact-aware visual deformation, not a full cloth simulator.
- Synchronize camera interpolation samples when relocating the Atlas beacon fixture, retaining the near/far distance assertions.

## Field Test 191 (v0.191.0)

- Increase Model Museum camera clipping to 1,000 m; retain 400 m same-floor detail range, 40 live specimens and progressive loading.
- Add twelve true relief faces for rain-darkened boards, orchid-vein slate, rose-ash terrazite, galvanized panels, precision-milled steel and brushed Meridian steel. Distinct seams, bevels and a shared metallic finish class retain existing flat collision and material IDs. The workshop now contains 47 relief faces.
- Reduce the outdoor weather component without attenuating machinery, small environmental cues or quiet radio beds; raise the original score by 3 dB. The perceived audio balance still needs a playtest.
- Update camera, mesh-budget/contact and audio-mix regressions. CI pending.

## Field Test 190 (v0.190.0)

- Refine wildlife attachment geometry: embed ventral plates and leg roots, bring wing pivots into the thorax, and reposition eye details onto actual head or body cross-sections. Retain the original triangle and draw counts, skeletons and physical dimensions. Refresh the three original wildlife museum previews; newer distant library geometry still needs a rebuild.
- Add detailed instrument beds, keys, status lenses and a scale to the existing survey table, with no added collision footprint. Identify training-room HUD locations as Meridian subareas without changing practice-room state or progression.

## Field Test 189 (v0.189.0)

- Add a broad moving swell to the continuous water field and soften short-wave highlights. Expand and round contact ripple envelopes, soften onset and decay, and update the active clock at 60 Hz. The waterline is unchanged.
- Align motorcycle artwork horizontally to the rendered camera, retaining the sampled terrain height, and smooth cosmetic banking. Steering input, movement and collision are unchanged. Add wake-clock and rider-root regressions.

## Field Test 188 (v0.188.0)

- Raise Model Museum detail budget to 40 and same-floor candidate range to 400 m. Facing prioritizes rather than excludes candidates; preserve near-shell priority, carried-specimen reservation and one-model-per-update streaming. Museum camera clip 450 m; Material Workshop and campaign camera unchanged.
- Extend regressions for a full 40-model roster and camera coverage. CI and performance verification pending.

## Field Test 187 (v0.187.0)

- Add a green terrestrial planet to a separate fixed sky sector, with varied land/ocean fields, a curved light terminator, atmospheric rim and cloud occlusion. Existing planets and radiance updates are unchanged.
- Add a lazy-built, camera-local swimming stroke presentation with alternating articulated sleeves and padded gloves. The visual remains separate from movement physics, hides on leaving water and requires no collision or per-frame geometry generation. Extend sky and swimming regression tests.

## Field Test 186 (v0.186.0)

- Extend eastern and southern terrain rims with visual-only cliff aprons welded to the final detail row or column. Preserve the original physical boundaries, western ocean and northern apron. Add two edge geometry regressions.

## Field Test 185 (v0.185.0)

- Increase supplemental ground-cover cap from 420 to 630, narrow placement spacing, and add a separately seeded supplemental canopy pass capped at 48 total solid plants per tile. Preserve original collision placements, road exclusions and graphics quality reductions. Actual density depends on eligible terrain.
- Extend forward Museum detail selection to 170 m (ten times the original 17 m). Reserve one non-immediate slot for a deliberately centered distant specimen. Retain eight live models and one new model per update.
- Give local and paired report descriptions shared word/UTF-8 byte validation, preserve invalid drafts for editing, and show live counts. Paired limits continue to refresh from the inbox. Previously queued payloads remain unchanged.
- Extend flora, model selection and report-editor regressions. CI and in-game verification pending.

## Field Test 184 (v0.184.0)

- Verify immediate controller exit and the independently timed compacting visual in the racetrack integration regression.
- Evaluate the player render camera before parent bike presentation, add a padded collar and limit exaggerated high-speed torso tuck. Keep the original camera and riding controller.
- Revise the original western score's picked-string partials, wooden resonance, sparse brush/tap percussion and breathy second-phrase whistle. Still procedural, not recorded instruments. Prevent a pending ambient bake from starting a weather voice in score-only mode.

## Field Test 183 (v0.183.0)

- Sculpt the Emberback's ventral abdomen with layered rib plates and smaller bilateral shell accents. Keep the existing skeletal gait, single body surface and physical dimensions; regenerate its distant museum representation.
- Normalize the museum crash dummy to the standing player reference and rebuild its baked representation. Label the intentional display scale; leave campaign actors unchanged.
- Add a stylized compact-to-full-size motorcycle deployment effect to the existing short visual mount transition and reverse it on exit. No controller changes or separate thrown deployable prop. Extend regression checks for all three improvements.

## Field Test 182 (v0.182.0)

- Add ten physical relief faces for cinder block, streaked slabs, terrazzo, chipped enamel, knotty timber and charred timber. Thirty-five relief faces share one indexed mesh, with a distinct enamel material class and unchanged physical contact planes.
- Increase forward museum inspection range from 26 to 39 metres with a tighter distant focus requirement, preserving the eight-detail budget. Fit remaining section headings.
- Preserve visible beacon width at long range and show a distant-pin indicator beyond the camera clip. The real beacon remains anchored and occluded by terrain; no global render-distance override.

## Field Test 181 (v0.181.0)

- Restore Web regression compilation by using the typed physical sign helper directly. Explicitly cast palette-rebake source to ArrayMesh.
- Repair same-zone jukebox selection after score-only mode; avoid preparing an unused weather bed for score-only listening. Reduce low-frequency exterior wind and gust layers without changing music volume or quiet radio clips.
- Validate clear staging volume and unobstructed placement path, reject vertical placement, show an informative unavailable-placement hint, and size held miniatures from actual displayed dimensions. Fit staging plaque lettering.
- Respect disabled mirror preference directly in parked-exhibit rendering. Extend audio and carry tests.

## Field Test 180 (v0.180.0)

- Synchronize charging-pod glass and indicator lighting, elevator side and landing signals, and ramp-foot guides to the Atrium day/night cycle. Preserve neutral white reward display lighting.
- Add short cosmetic motorcycle entry/exit transitions without delaying or modifying the controller. Apply a procedural woven carbon finish to wheel flanges and preserve zinc-colored brake/spoke hardware.
- Fit material bank number signs, add family plaques, and prevent the physical jukebox opening through the lift or report editor. Extend fixture, wheel finish and transition regressions.

## Field Test 179 (v0.179.0)

- Refresh outdated Commander, Remnant, and motorcycle museum meshes together with their authored bounds instead of stretching live assets to match old library geometry. Keep the current streaming cap and cache rebuilt previews.
- Fit current Bronze Marshal upper-arm and forearm contact armor to the cleaning tools; preserve procedural fallback and tool contact.
- Smooth motorcycle road tires and increase roundness, with neutral zinc-colored spokes and dark wheel rims. Collision and riding mechanics unchanged.
- Fit model-gallery captions and wing titles, and two additional Atrium signs. Shorten window strip ends and ramp lamp segments to separate adjacent visual pieces. Jukebox selection resets on redeployment after death; dismiss any stale jukebox panel on start.
- Extend diagnostic details and retain bounded material batching. CI and visual confirmation pending.

## Field Test 178 (v0.178.0)

- Fit physical plaque lettering using measured font width, line height and outline rather than character count. Apply to elevator rear plaque and station signs, charging pod, jukebox, north ramp and all 80 material-name/family pairs. Long text shrinks only as necessary within its reserved panel space.
- Add a rear plaque dimensional regression. Other world signage remains subject to a wider audit.

## Field Test 177 (v0.177.0)

- Place a physical jukebox cabinet in the Meridian Atrium. Approach its front and use X/Use to select among all 22 bundled recordings, six original ambience beds, and the original western score. Remove the Options jukebox. Return restores gameplay and the selected audio mode; choose automatic ambience to reset.
- Remove the moving elevator's overhead lights, add floor-level illuminated strips, and brighten the floor's day/night color transition. Retain its neutral roof and original collision seal.

## Field Test 176 (v0.176.0)

- Author 17 individual visual locomotion profiles: species-specific stride reach, foot lift, support duration, limb cadence, roll, body bob and trailing limb phase. Distinguish heavy ground animals, nimble species, rolling fauna, hovering creatures and gliders without altering navigation, movement speed, population or collision.
- Extend the roster regression to check profile uniqueness, parameter bounds and finite animated poses.

## Field Test 175 (v0.175.0)

- Preserve pending Windows release candidates in the GitHub Actions concurrency queue instead of replacing an older pending run when a newer patch arrives. Keep serialized release publication, existing checksum and regression gates, and monotonic latest-release protection. Continue making larger patches instead of filling the queue with unnecessary commits.

## Field Test 174 (v0.174.0)

- Add white emissive strips around both rows of the Atrium displays and replace the projecting middle shelf with a narrow flush light. Retain the existing collision envelope and mounted objects.
- Show translucent gray outlines for locked reward cartridges; match their orientation and original module widths, hide each outline on unlock, and restore it when flags are cleared. No additional pickups or collision.
- Keep lighting in the existing static furniture mesh, and extend independent visibility, opacity, batching and reset regressions.

## Field Test 173 (v0.173.0)

- Fix the racetrack test's duplicate local variable and name both sides of every moving door seam and edge explicitly. Validate correct trim placement without changing the collision seal or lift travel.

## Field Test 172 (v0.172.0)

- Give parked Atrium and detailed Model Workshop motorcycle exhibits a live rear-view feed, shared by both mirrors and refreshed only within inspection distance. Respect the mirror graphics switch, suppress recursive glass capture and use the scaled chassis pose. No independent simulation, sound, or second viewport on displays.
- Add regression coverage for near activation, far/disabled suspension, scale-aware camera placement and shared viewport budget.

## Field Test 171 (v0.171.0)

- Double the original outdoor score length with a contrasting second phrase, brighter decaying string harmonics, offbeat accompaniment and restrained percussion. Prewarm silently in bounded slices; preserve radio ducking.
- Add distinct interior chimes, deck air gusts and Basin wildlife-like calls; quiet radio variants retain their existing sound palette.
- Freeze ambience mix and synthesis during report editing, resume the retained stream, and refine the charging pod with inset indicators, backrest seams, canopy lights and a nameplate.
- Extend the audio lifecycle and composition checks; retain the original pod collision and furniture batch budget.

## Field Test 170 (v0.170.0)

- Make terrain texture comparisons deterministic by freezing the shared sky and vegetation motion clock during the A/B test.
- Verify the museum shell behind newly collidable exhibits without changing runtime collisions or dropping the wall assertion.

## Field Test 169 (v0.169.0)

- Expand true geometry relief from seventeen to twenty-five floor/wall faces: oblique parquet, painted and oiled timber, slate, terracotta and photovoltaic panels. Preserve all original material IDs and flat physical contacts.
- Mark both continuous material-gallery bypass aisles and add bank identification in both directions, with side-facing material-family signage.
- Extend per-face bevel, index budget, and uninterrupted aisle regressions.

## Field Test 168 (v0.168.0)

- Choose an installed radio track directly from the Options jukebox, including an Off selection. Paused menus queue the choice silently until gameplay resumes; existing shuffle and single-stream playback remain intact.
- Recolor distant wildlife exhibits using the new species palette anchors without changing their baked geometry or adding scene passes.
- Add direct selection, invalid-choice, silent pause, Off, and unchanged-preview geometry regressions.

## Field Test 167 (v0.167.0)

- Increase lightweight ground cover density and variation, double its per-tile cap, and vary plant coloration while preserving the existing solid canopy layout and quality controls.
- Give seventeen newer wildlife species distinct body, tissue and accent palettes, plus slower, independently phased idle breaks across the twenty-species roster.
- Extend vegetation and wildlife regression coverage. Distant pre-baked wildlife displays retain their original colors until the next asset bake.

## Field Test 166 (v0.166.0)

- Make navigation beams five times taller within the existing camera distance budget.
- Extend the dashboard readout and needle to display actual boosted game speed; wheel visuals follow measured speed without changing vehicle physics.
- Add visible contrasting door seams to both faces of the moving elevator leaves.
- Suspend radio and background playback during report descriptions without discarding their streams; make outdoor ambience quieter and the original background score more prominent.
- Extend navigation, dashboard, elevator, audio and report-pause regressions.

## Field Test 165 (v0.165.0)

- Add actual district perimeters, higher-contrast roads, distinct site symbols, distance rings, cardinal directions, scale bar and edge arrows to the minimap; preserve north-up navigation and cached road data.
- Raise both Museum ceilings by 0.8 m, retain matching ladder/deck height, remove the projecting plinth light strips, and extend forward-focused detail loading to 26 m while preserving the eight-model limit.
- Extend map, gallery and infrastructure regressions.

## Field Test 164 (v0.164.0)

- Refresh the enlarged cloth's distant museum preview from its current geometry and check matching exhibit dimensions across detail levels.

## Field Test 163 (v0.163.0)

- Give fixed museum displays collision envelopes that persist across detail streaming, disappear when carried, and return with the exhibit.
- Enlarge the cloth to triple its width and depth. Loose edges respond to local gravity while surface contact limits penetration. Add collision lifecycle, size and sag regressions.

## Field Test 161 (v0.161.0)

- Expand the Workshop collection and improve inspection, display scaling, material relief, and binocular presentation.
- Correct the gallery motorcycle fit regression; add the elevator floor day/night finish and support detailed playtest notes during elevator travel.
- Preserve running Windows release builds when subsequent commits arrive; publish only a new, verified, monotonically increasing version. All existing packaging, smoke, shader, and checksum gates remain in place.

## Field Test 160 (v0.160.0)

- Recovered report batch: choosing a different utility in the radio's own wheel stops the station; independent gear and weapon wheels retain playback.
- Select the Hub Polisher automatically when entering Meridian's atrium/ramp and restore the previous gear when leaving, preserving the saved outdoor choice during the visit.
- Continue polishing while held after completion, save the completed pass once, and ease tools in and out.
- Clarify the existing one-click Windows install-and-reopen workflow and save the campaign/seal pending playtest recording before user-requested relaunch.
- Investigated HTTP 400 failures: all five rejected reports in the supplied recovery archive have 161–223-character descriptions; 29 accepted samples have 4–146 characters. Apply a provisional 160-character limit to new paired notes, retain 480 for local-only notes, and identify older long-note rejections without rewriting or deleting files. Server limit not yet confirmed.

## Field Test 159 (v0.159.0)

- Live-refresh the queue list as clips are delivered; display individual HTTP, transport, local file and verified receipt status.
- Retry local removal of a confirmed but locked file without another upload, strictly checking its original digest.
- Add an explicit local ZIP export of all remaining queued report bytes, including older pairings, without automatically redirecting, deleting or exposing pairing credentials. The archive includes a checksum manifest and can be shared manually for recovery.
- Add regression checks for per-clip status and byte-exact recovery archive preservation.

## Field Test 158 (v0.158.0)

- Added Drain Backlog mode in View Queued Clips: pause new recording, keep the existing pairing active, deliver pending files through the verified receipt path, and explicitly resume recording.
- Individually defer unconfirmed or locally locked clips so other queued clips can advance. Continue uploads while menus are paused, allow a longer request timeout, and respect numeric server Retry-After cooldowns.
- Show live queue delivery details including confirmed count and last HTTP/transport result, without exposing credentials.
- Added isolated regression coverage for backlog drain, per-file missing receipts, rate-limit cooldown and safe resume. No existing clips are cleared or transferred across pairings.

## Field Test 157 (v0.157.0)

- Added a standalone microfiber cleaning towel to the Model Workshop, bringing the gallery to 92 exhibits. The live polisher shares the same folded, stitched geometry.
- Added damped visual cloth deformation in response to tangential contact motion and pressure, and directional brush bristle flex. Joined the grip to the motor housing with a continuous saddle.
- Softened desktop motorcycle mirror reflection edges with a symmetric two-axis pixel-footprint filter, without additional rear-camera scene passes.
- First-person Marshal locomotion advances with controller elapsed time, with walking, sprinting and crouch-walking animation rates scaled by movement speed.
- Updated the first-person regression to measure actual imported skinned feet instead of hidden fallback bones; added a cloth deformation and recovery regression.

## Field Test 156 (v0.156.0)

- Gave all eleven commanders independently authored crown and mantle silhouettes, with distinct geometry proportions and grouped cosmetic meshes; fight mechanics and contact rig remain unchanged.
- Added miniature fortress footprints, settlement clusters, anomaly markers and the Meridian carrier to the central Basin relief using the actual surveyed locations. Four instanced batches keep rendering costs bounded.
- Simplified repeated hub and training-room signage while retaining tutorial boards, essential interaction instructions and the exit marker.
- Added regression assertions for actual map coordinates, all fortress miniatures and the eleven distinct commander silhouette profiles.

## Field Test 155 (v0.155.0)

- Added three independently sculpted Remnant forms: Frostveil, Dune Bastion and Rose Crown, doubling the ordinary Remnant visual catalog to six.
- Added separate idle movements for the three new forms and deterministic encounter distribution while preserving the established contact rig and boss assignments.
- Expanded the Model Workshop to 91 permanent specimens. New Remnant distant displays are merged into a single bounded vertex-colored mesh derived from the actual model.
- Added distinct geometry and palette checks for all six Remnant forms.
- Corrected the racetrack integration regression fixture: assert mounting is blocked in the elevator, then verify mounting and dismounting on the actual open pit apron and return to the cabin for descent.

## Field Test 154 (v0.154.0)

- Added six companion undergrowth species with individual 3D geometry, bringing the core canopy and undergrowth collection to 18.
- Integrated companion species into their regional plant batches using an independent deterministic selector; total plant-instance limits, road clearances and canopy random stream are retained.
- Expanded the Workshop to 88 permanent specimens with existing catalog IDs unchanged.
- Added authored idle timing and pose profiles for 20 wildlife species and integrated anatomical relief for the 17 newer species, without separate detail draw calls.
- Expanded regional flora regression coverage to check that all six companion species actually appear in the sampled world.

## Field Test 153 (v0.153.0)

- Added 19 distinct natural formations, including salt rings, hoodoos, mesas, shard clusters, arches and fossil mounds. The original stone arch remains, for 20 natural infrastructure exhibits.
- Expanded the Workshop to 82 permanent specimens, with more lighting across the enlarged upper floor. Existing catalog IDs and the eight-nearby-model detail limit are preserved.
- The new formations also replace selected existing rare geology placements in the Basin, with mesh-fitted collision, road and site clearance, and deterministic streaming.
- Fixed the wall-polishing regression: if both cleaning tools can already reach the surface, cleaning takes precedence over assisted movement.
- Fixed the isolated model inspector's viewport refresh and guarded idle preview metadata lookups.
- Updated regression coverage for the expanded gallery, original arch carry interaction, and infrastructure floor.

## Field Test 152 (v0.152.0)

- Finished the older North Ramp sentinel gunmetal finish request while retaining luminous signals and coolant.
- Updated the polisher's reach to the extended ramp geometry and added a collision-resolved walk toward aimed walls and windows while holding the tool.
- Nearby Workshop wildlife and enemy specimens now play idle poses without running their combat or habitat AI; the tutorial dummy uses its yellow training fit.
- Added species-dependent idle variation and restored movement to undulating species at rest.
- Retained the faster flat-slide deceleration and updated the regression to check both an active decelerating slide and an earlier, correctly completed slide.
- Updated motorcycle contact checks for the new mechanical arms and shortened the background score fade when paused or radio is active.

## Field Test 151 (v0.151.0)

- Added an original western-inspired background score on the Music bus, with quiet transitions when using the radio.
- Expanded ambient creaks, distant calls, gusts and ground texture sounds across indoor, deck and Basin zones.
- Increased most commanders' health and attack cadence while keeping existing dodge telegraphs and Ghostlight's tested phases.
- Tripled the height of the terrain-anchored Atlas pin beacon.
- Increased vegetation budgets and coverage for all six biomes while retaining terrain and road exclusions.
- Improved off-road suspension following and made the mounted chassis visually follow ground pitch and camber.
- Let every Workshop specimen be picked up and set on a nearby floor, table or original plinth; large specimens use compact display scaling.

## Field Test 150 (v0.150.0)

- Restore the approved Marshal's baked vertex palette in the live and distant Workshop models.
- Use the original mechanical upper-arm and forearm plates with existing first-person hand and weapon contacts.
- Retarget the original seated body, arm, leg and foot geometry to the motorcycle's existing steering, saddle and peg anchors.
- Match the animated grip hands to the graphite and bronze finish while retaining their contact poses.

## Field Test 149 (v0.149.0)

- Integrated the approved Bronze Marshal character model and initial lower-body animation and gallery support.
- Turned Workshop display mounts inward and added a pickup cue and on-demand eligible specimen detail.
- Added a visible elevator door seam and prevented mounting while on the lift.
- Increased slide deceleration on flat terrain.
- Full Marshal animation and specimen rebake validation and further report fixes remain in progress.

## Field Test 148 (v0.148.0)

- Centered first-person gear while keeping aim and camera behavior unchanged.
- Reused terrain height samples during Basin horizon builds to reduce repeated work.
- Added pause and resume inside both Workshop rooms without losing your place.
- Prioritized full-detail specimens in the Workshop row you're looking at without raising the detail limit.
- Added shaped brick pavers at the Workshop's mineral, fired and sooted brick samples.
- Trimmed Skyway brace ends that poked through the Atrium ceiling.
- Let players carry the Workshop's Silt Strider to a display table without changing campaign saves.
- Made the Workshop's miniature Basin use the live terrain surface materials.
- Reworked the crew charging station as a walk-in pod with timed doors and recovery.
- Matched collision to the marked Atrium portal pillars.
- Filled the marked east Basin foothills with denser, biome-specific undergrowth.
- Reduced motorcycle mirror lag at high speed on desktop without adding reflection passes.

## Field Test 147 (v0.147.0)

- Open the changelog directly from the title or pause menu. Scroll through all bundled release notes, newest first, without paging.
- Furnished the marked empty Atrium bay with a survey table.
- Added a climbable Workshop infrastructure mezzanine and lit its ladder approach.

## Field Test 146 (v0.146.0)

- Added a persistent Surface Degradation toggle that pauses and hides wear without resetting accumulated wear.
- Added independent Master, Music and SFX volume controls.
- Cleared the orange crate from the marked Pressure Hall aisle.
- Added three moving range targets while keeping the twelve stationary targets.
- Gave the Skyway more headroom and taller windows.
- Flattened the Skyway oval and its approach to the pit.
- Restored player controls inside the moving Skyway elevator while keeping its closed doors solid.
- Enlarged the earned motorcycle display in the Atrium by 25% without changing rideable motorcycles.
- Added local previews and an explicit retry for selected queued playtest clips.
- Replaced the marked crew bed with a collidable charging pod.
- Rebuilt the Workshop miniature Basin map from actual elevations, waterlines and roads.
- Added rocky craters and ringed-planet storm detail that resolve through field optics.

## Field Test 145 (v0.145.0)

- Climbing audio follows the surface the player actually contacts, including at material transitions.
- Landings have their own surface-specific sounds.
- Added binocular inspection to the Model Workshop.
- Escape clears a pending playtest bookmark without discarding the recording.
- Adjusted open-world encounter pacing to reduce overlapping pressure.
- Smoothed motorcycle mirror handoffs and reflection edges in the desktop build.
- Removed the marked backboards in Pressure Hall while keeping the targets and maintenance consoles.
- Simplified the training links to one Atrium return sign per branch.
- Continued the inset walking tread into Pressure Hall without an overlapping floor seam.
- Fitted North Ramp door collision to the visible uprights and left the entrance clear.
- Added denser, varied alien planting on the reported Meridian hillside.

## Field Test 144 (v0.144.0)

- The Meridian carrier keeps its exterior sunlight shadow visible near the hub when directional shadows are enabled.
- Continuous Playtest can clear the local queue for the selected inbox only, after explicit confirmation. Uploaded reports, in-flight reports and other inboxes are left alone.
- Raised Meridian and lengthened North Ramp while retaining the plaza grade and mapping supported older station checkpoints to the new deck.
- Gave exposed carrier plating matching structural collision without blocking training-room openings, the ramp, or the lift.
- Mounted the friendly ramp sentries on articulated arms with faster swiveling.
- Added a keyboard and touch directory for the Material Workshop's seven banks.
- Added an offline changelog for the running build.
- Cleared the unused exterior yard structures by Meridian while keeping the location and approach paths.
- Removed the duplicate road strip at the foot of North Ramp without breaking its road connections.
- All Model Workshop specimens stay visible on their stands with static display models at a distance; the nearest displays still load full-detail models.
- Ordinary Model Workshop specimens use their gameplay scale, while oversized items are reduced to fit.
- Added true brick and cobblestone relief to the selected Material Workshop samples. Basin-wide surfaces are unchanged.

## Field Test 143 (v0.143.0)

- Keep carrier plating clear of training-room interiors while retaining symmetrical hull geometry.
- The hub polisher can clean reachable walls and glass as well as floors.
- Tap E with Field Radio selected to pause or resume the same track; tune in with a subtle receiver crackle.
- Intentional bunk rests no longer get counted as frame hitches in playtest telemetry.

## Field Test 142 (v0.142.0)

- Field Radio draws from a shuffled queue without repeating at the shuffle boundary. It keeps playing while switching field gear and slows with the weapon wheel.
- The Model Workshop adds four labeled wings around a navigable Ashfall Basin terrain relief. All 63 displays remain in the gallery; full-detail previews still load nearby rather than rendering all at once.

## Field Test 141 (v0.141.0)

- Trimmed the exterior carrier plating where it intruded into the Sentry Foundry; the room, training targets, and exterior geometry beyond the interference are unchanged.
- Fixed mirrored workshop signage and made display labels readable from either direction along the gallery.
- Clarified the report queue count and kept the last inbox rejection code visible while rejected clips are held for retry.

## Field Test 140 (v0.140.0)

- Continuous Playtest distinguishes an inbox rejection from a network outage.
- A rejected clip stays on disk and is retried later while other clips for the same pairing can upload. Repeated rejections pause the batch briefly; only a verified receipt can remove a clip.

## Field Test 139 (v0.139.0)

- The Continuous Playtest menu leaves room for the full queue warning without covering the saved-pairing toggle.
- If a queued clip cannot be read, it stays on disk and is retried later. Other valid clips for the same pairing can still upload; deletion still requires a verified receipt.

## Field Test 138 (v0.138.0)

- Continuous Playtest can hold up to 300 local clips (150 MiB). Automatic uploads still remove only a matching clip confirmed by the inbox.

## Field Test 137 (v0.137.0)

- The offline radio is louder and more distinctly filtered. Press J or tap Skip to change tracks. Ambient wind and water fade out while the station plays; other sounds remain.
- Sliding on flat ground spends momentum and ends even if you keep moving forward. True downhill slides still reach 45 mph.
- The hub polisher now needs real, reachable surface contact. The right hand runs the brush, the left holds a yellow cleaning cloth, and you can move into position before working the finish.

## Field Test 136 (v0.136.0)

- The Basin now has 20 species, with 17 new silhouettes, habitat distributions, and seven new gait profiles. The live wildlife limit is unchanged. All 20 species have named stands in Models; the workshop now contains 63 entries.

## Field Test 135 (v0.135.0)

- A dry drive-through tunnel connects Crown of Silt and Sundrop Fault. Both directions are rideable at the motorcycle's normal top speed.
- Meridian has a more clearly mirrored carrier silhouette and four larger engines. The original dock path, collisions, and lights are unchanged. Its training links share recessed ceiling routes, trim, and readable directional signs.
- The sky has rounded planets with lit and shadowed terrain, properly layered rings, and finer cloud detail.
- In Models, all 46 entries have permanent named stands. Models load as you approach; there is no paging. Contextual playtest marking still works.
- Using the crew bunk moves your view onto the pillow before your eyes close. The polisher shows the finish returning gradually while held.

## Field Test 134 (v0.134.0)

- Sliding no longer accelerates uphill; on flat ground it slows to a stop when you release directional input. Deliberate flat and downhill slides keep the existing 45 mph cap.
- The offline radio is louder and has a subtle speaker sound. Equipping another tool stops it. During playback the Basin's surf quiets, but the wind and distant ambience stay audible.
- Mountains stay visible from connected training rooms at the selected draw distance. Both Atrium side entrances now have flush visuals without changing their walking collision.
- The hub polisher has a rotating brush with individually modeled bristles that flex while polishing. Restoration works as before.
- The Web smoke test now checks the recessed training guides separately from the existing hall draw-batch budget.

## Field Test 133 (v0.133.0)

- Meridian's hub and Skyway share one swept carrier hull, with the existing rooms, ramp, elevator and working thrusters intact. The Atrium and training areas share recessed floor guides. The Skyway's pit-rail joints are closed, its portal labels fit their frames, and lighting blends through the elevator ride.
- Binoculars zoom from 3× to 50× with the scroll wheel while raised; ordinary weapon scrolling is unchanged. Desktop Graphics has an opt-in sharper mirror mode; the default and Web keep their prior budget.
- Foundry dummies that can witness a close loud hit now visibly react; closed shutters and cover still matter. Stealth Grounds dummies match the newer training shell without changing their drill behavior. Looking sharply down no longer folds the weapon sleeves through the vest. The two reward weapons have distinct fictional models and unchanged handling.
- The armoury shows all four Super models beside the standard row. The armory, gear display and bike berth are text-free, with brackets removed from the display slots. Resting now lowers the view and closes the eyelids before the time change.
- Models is a walkable workshop with all 46 specimens across five cases. With playtest reporting enabled, tap N to mark either workshop or hold N to write a description. Workshop reports are explicit bookmarks, not continuous recording.

## Field Test 132 (v0.132.0)

- All 22 full Vector Velocity recordings are included in the game files. The Radio works offline once the application or web game has loaded. Hold E (Tools on touch) to select Radio, then tap to listen. Only one compressed song is loaded into playback at a time; the game never retrieves audio from the internet.
- Source builds can stage the soundtrack before importing Godot with `python3 tools/stage_vector_radio.py`. An existing pinned Vector Velocity checkout can be supplied with `--source /path/to/Cracked` for a fully local build.

## Field Test 131 (v0.131.0)

- Meridian's actual Basin ridges load earlier through the Atrium windows. A localized bounce softens the hard North Ramp color transition without changing its nighttime palette. The Skyway has a continuous enclosed shell and supports anchored to the floating station. The entrance façade has deeper framing, vents, and ribs.
- Canopy trunks use the approved bark with real bark grain and fissures. Existing foliage movement and collisions stay intact.
- The pistol and its dual version are visually smaller in first person, with the original hands, grip and handling. The Workshop motorcycle no longer shows rider hands. Both Gridline tanks reveal the coolant more clearly while retaining the white opal sheen.
- Hold E (or Tools on touch) to select Radio, then tap to listen. All 22 Vector Velocity recordings use the same versions as that game. Each track loads on demand over the internet; radio is off by default and does not add music downloads to startup.
- Distant terrain streaming runs at most once per rendered frame even during physics catch-up. Immediate footing and collision stay responsive. This fixes a measured burst of scenery work, not a verified fix for every Windows freeze.

## Field Test 130 (v0.130.0)

- Pausing freezes the visible sky, wind and wave-driven plant motion. Resuming continues from the same frame.
- The motorcycle has a stronger headlight. A manual dismount preserves travel momentum and brakes normally instead of snapping to walking speed.
- Surviving wildlife reacts to impacts, loud close passes can startle nearby wildlife, and defensive herds alert nearby packmates without pulling in unrelated herds.
- Meridian’s bed skips to dawn or dusk and refreshes normal encounters without undoing commander victories or secured relays. The armory is wall-mounted and shows the four actual loadout models. Reward items hang diagonally and the docked motorcycle has fitted collision.
- Repair the web regression checks for the new Skyway shaft and retained Atrium windows.

## Field Test 129 (v0.129.0)

- The tutorial cargo corner no longer pins the player. The live-fire lane is 15 m longer, with taller yellow training dummies. The return pad and Atlas exit unlock after all tutorial dummies are cleared.
- Atrium and training lights fade from teal to warm orange at night. The station shares one visible sky, and the north ramp and Skyway cabin no longer jump between lighting profiles.
- The Skyway is enclosed by a supported hangar. Its recessed wall-mounted elevator has solid guides and roof, enclosed landings, and consistent cabin lighting. Meridian has a bed, armory, a parked motorcycle berth and gear displays that populate as you earn rewards.
- Hold Shift for rechargeable motorcycle nitrous. Mirrors move smoothly between captures, and their supports no longer poke through the glass. Releasing crouch ends a slide without disabling hold-to-slide.
- Hold W to travel forward with the Atlas open. A navigation pin casts a marker beam outdoors. Tap E to use your selected flashlight or binoculars, or hold E for the utility wheel. Z changes magnification, including new steps between 10× and 20×. The earned Aegis Capacitor now reduces incoming damage passively.
- East Ledge Crossing has road markings, and the Hollow–Prism road has a tested two-way tunnel. The redundant Meridian kiosks are gone.
- Ghostlight has a dodgeable close-range counter. Nearby exposed loud shots draw faster recognition, including through the open Foundry doorway rather than through walls.
- Surface Workshop has a read-only Models gallery of 46 game assets. Marked moments now accept 480-character notes. The player’s sleeves no longer open at steep upward angles, scope depth is cleaner, and both Gridline tanks use white opal with visible coolant.

## Field Test 128 (v0.128.0)

- The player suit, sleeves, gloves, and boots now render as one skinned character driven by a shared skeleton. Walking, crouching, sliding, airborne poses, grip changes, climbing, and finishers drive the same rig. The helmet is hidden in first person to keep the camera clear.

## Field Test 127 (v0.127.0)

- The Skyway elevator now has an enclosed cabin with its own ceiling lights. Its front doors retract at both landings; lift travel, boarding and safety behavior are unchanged.

## Field Test 126 (v0.126.0)

- Breakbeam's inspection prop now distinguishes blue blanks from red live shells. The in-game ammo and inspection pose are unchanged.
- The motorcycle's analog speed needle now sweeps clockwise as speed rises and aligns with the dial markings. The digital MPH display and handling are unchanged.

## Field Test 125 (v0.125.0)

- The Gridline carries a compact blue opalite tank in its standard form. In super, the support hand twist-locks a larger rainbow-sheen reservoir beneath the barrel. Its clear coolant sloshes and visibly drains with the existing super timer.
- The tigerwood Breakbeam and weapon behavior are unchanged.

## Field Test 124 (v0.124.0)
- The cruiser retains its original purple sugilite and copper finishes. Shaped burgundy rosewood panels and handlebar sleeves fit over the existing model.
- Pyrite mirror housings frame working rear views, and a real fork-mounted headlight lights the road and walls ahead. Steering, collision and the dash are unchanged.

## Field Test 123 (v0.123.0)
- The Gridline automatic wears desert ceramic, red sandalwood, mahogany and polished hardware, with a wine-red tracer and a translucent opal coolant tank that responds to motion. Weapon handling, heat and supers retain their original behavior.

## Field Test 122 (v0.122.0)
- The cruiser has East Indian rosewood beneath its leather saddle and in two sculpted side inlays. Copper-finished steel, sugilite, grips and riding behavior are unchanged.
- The Meridian hub gets satin mahogany entrance inlays and console hand caps. Steel, floor guides, training rooms, and collisions are unchanged.

## Field Test 121 (v0.121.0)
- The motorcycle gets a longer low cruiser silhouette with wider tires, a broad stretched tank, an exposed V-twin, and thicker twin exhausts. The tank, side panels and fenders are polished violet sugilite over a copper-finished steel chassis.
- Steering, ground contacts, camera, readouts and riding physics are unchanged. The longer wheelbase is visual.

## Field Test 120 (v0.120.0)
- Road clearance and grade repairs smooth steep approaches and keep arches, signs and a settlement pillar off paved lanes without removing off-road collision.

## Field Test 119 (v0.119.0)
- The Breakbeam shotgun stock and pump use sharp tigerwood grain, paired with satin gunmetal. No other weapon, controls, or stats changed.

## Field Test 118 (v0.118.0)
- Meridian’s floor guides sit inside steel channels. Amber guides are off in daylight and fade in at dusk; blue atrium guides fade out.
- Pressure Hall, Sentry Foundry, the tutorial and Stealth Training share the hub’s steel palette and follow the same dusk and dawn transition. Objective markers and original movement remain unchanged.
- Steel has copper, gold, silver, adamantine bronze, brass, cobalt, palladium, bismuth and carbon-fiber treatments. No new gameplay material or collision type is introduced.

## Field Test 117 (v0.117.0)
- Meridian keeps the same steel everywhere but adds directional brush marks, polished contact edges, traffic-worn machined lanes, micro-peened housings and cross-honed cladding. Lighting, glass, footsteps and collision are unchanged.

## Field Test 116 (v0.116.0)
- Meridian Atrium uses one steel alloy with polished rails, brushed panels, honed cladding, satin housings and a machined deck.
- The canopy lens, beam strips, and entrance lights are recessed. The amber dusk fade, glass, navigation marks and original collision surfaces are preserved.

## Field Test 115 (v0.115.0)
- Meridian’s exterior access ramp uses slope-aligned graphite traction strips instead of the atrium’s square floor finish. Ramp shape, controls, rails and checkpoints are unchanged.

## Field Test 114 (v0.114.0)
- Meridian eases from its original daylight rig into a darker amber night mode. Blue atrium guides switch off while the warm fixtures, exits, and outdoor lights stay on.
- Short-cracked, translucent Brine Ice is embedded into one northern Basin shore, without changing collision, vehicle behavior, or water.
- Surface Workshop has 80 original materials, including 11 new named finishes with separate walking and climbing sounds. Meridian adds celadon, layered resin, and patinated bronze to selected architectural accents.

## Field Test 113 (v0.113.0)
- Meridian uses directional brushed steel on its main wall panels and exposed beams. Its terrazzo decking, rubber treads, and ceramic cladding still give the steel contrast.

## Field Test 112 (v0.112.0)
- Sand and regional terrain use irregular world-space variation instead of identical repeating patches. Rejected plank finishes have been removed from canopy trunks.
- The Basin has two moving cloud layers and a continuous outdoor day–night cycle. The ringed planet stays in place, the sun and exterior light travel together, and indoor lighting keeps its original profile.
- Wind bends land foliage, while the shallows move plants rooted in the water. Player and motorcycle contacts create short-lived local ripples. This does not change climbing, plant collision, water depth, swimming or riding physics.

## Field Test 111 (v0.111.0)
- Atlas materials are assigned to playable scenery, not just the Surface Workshop. Meridian has separate deck, treads, rail, wall, and trim finishes; outposts use different brick, awning, glass and service fittings; the six terrain regions use distinct paired rock and soil scans.
- Look for rippled dry sand and wet tidal sand at shallow banks. Tree trunks use a shared bark shader with five assigned atlas finishes by species, while leaves retain their original material colors. Existing collision geometry and sky are unchanged.

## Field Test 110 (v0.110.0)

- Basin shallows show the real rock and sand below; deeper water picks up a soft mineral tint. Ripples, reflections and moving caustic patterns are visual only. Water depth, swimming, motorcycle behavior and the sky are unchanged.

## Field Test 109 (v0.109.0)

- Open Surface Workshop from the main or pause menu to walk on and climb 69 original finishes. Exit via pause to return without changing the campaign checkpoint.
- Each finish has its own set of footsteps and climbing contacts. The hub, roads, outposts, tunnels and terrain use selected finishes in the campaign.
- Exposed steel starts glossy. Many surfaces age during active campaign play. Equip Hub Polisher and hold V (or Gear on touch) on foot in Meridian to restore the hub's finish without changing outdoor weathering.

## Field Tests 107–108

- The Field Atlas now shades relief, contours and shallows, and the planetary ring casts a softer shadow.
- Continue recovers legacy saves embedded in the Meridian hull without moving ordinary saved checkpoints.
- The Web shell and smoke check now agree with the current build version.

## Field Test 106 (v0.106.0)

- Arrow keys now navigate the Field Atlas and gear wheel without also moving the player or steering or accelerating the motorcycle. Moving and riding work normally once the menu closes.
- The proposed ring shadow gets a real same-camera art test. It is excluded from the game builds until the comparison can be reviewed.

## Field Test 105 (v0.105.0)

- The visual build check keeps the same terrain loaded for both north rim comparison images and rejects missing frames or script errors instead of reporting a false pass.
- Relay 24 testing now verifies the entire climb and a grounded summit dismount, not just mounting the ladder.

## Field Test 104 (v0.104.0)

- Releasing crouch no longer lets the player stand inside a marginally low ceiling. The player stands normally after moving clear.
- Field Atlas and minimap route previews reuse the static road network and skip distant road segments when recalculating. Route selection and driveable roads are unchanged.

## Field Test 103 (v0.103.0)

- The desktop Graphics menu includes optional 30, 60 and 120 FPS limits, saved independently of quality presets and campaign progress. Default keeps existing display pacing; web pacing is unchanged.
- Terrain streaming does less redundant work when matching distant ground to close-up tiles, with the same seams and road geometry.

## Field Test 102 (v0.102.0)

- Regraded the steep eastern Meridian ridge crossing so the two lanes meet without the cliff-like drop or doubled asphalt.
- First-person motorcycle and rider visuals now stay with the interpolated camera during fast turns and free look. Actual steering and collision are unchanged.
- Ghostlight Justicar now telegraphs a dodgeable ward pulse when first knocked to half health within attack range. It still takes damage while warded and keeps its existing health and rewards.

## Field Test 101 (v0.101.0)

- The motorcycle no longer loses all momentum on the marked dry terrain seam when its path is clear. Real blockers and the deep-water limit still stop it.
- The marked north edge has a rocky drop beyond the existing map limit rather than a bare cutoff. The new scenery is not playable and does not change collision.
- Cleared the closest pair of Meridian promenade kiosks while keeping the lane lights, pavement and remaining side bays.

## Field Test 100 (v0.100.0)

- Windows Auto Report gives its same-account secure storage more time on a slow startup. Pairing remains encrypted and Stop still clears it.
- Smoothed the sharp Meridian road split and its side slope, without changing the junction's paving or lane paint.
- The marked return lane at the end of the tutorial now brings you back to Meridian automatically. It keeps your health, equipment and campaign progress, and leaves ordinary map travel unchanged.
- The hip-held pistol sits farther from the camera and takes up less screen space. Both grips, aimed view and projectile behavior are unchanged.

## Field Test 99 (v0.99.0)

- Ghostlight defenders stay put when a closer spawn socket becomes available. Distant guards still stream out, and defenders who spot the player still pursue.
- Motorcycle mirror glass is visible in front of the trim instead of hidden under it. The existing live-mirror setting is unchanged.
- The shotgun inspection slides its receiver cover aside and lines up the magnifier with the visible chamber. Actual ammunition and aiming are unchanged.

## Field Test 98 (v0.98.0)

- Quiet takedowns no longer send nearby guards the loud finisher back-away cue. Normal line-of-sight detection and later body discovery still work.
- Terrain streaming reuses distant road footprints when switching between levels of detail, without changing pavement, lane markings or draw distance.
- Plant collision meshes are built in batches from the same vertices. Trees and other solid plants keep the same shapes while nearby tiles load with less preparation work.

## Field Test 97 (v0.97.0)

- On Windows, tapping or holding N while opted into automatic playtest reporting also saves the visible gameplay frame. Each chunk keeps up to three bookmark frames alongside regular footage, within its existing image and upload limits.
- Playtest screenshots, movement samples, and bookmark timestamps use the same end-of-chunk clock, including reports that end between movement samples.

## Field Test 96 (v0.96.0)

- The HUD minimap no longer highlights the covered part of a road tunnel when you are directly above or below its deck. The passage is still marked, and the approach roads and destination pin remain visible.

## Field Test 95 (v0.95.0)

- Road arrows now respect elevation: a tunnel route guides riders on its deck, not on the rock or platform above. The destination pin remains available at every height.

## Field Test 94 (v0.94.0)

- Road guidance now follows a turn when two route spans share the same junction. It still falls back to the pin when the road actually ends or has a gap.

## Field Test 93 (v0.93.0)

- Glasshorns have a rounded muzzle and layered mineral horns. The revised face uses fewer triangles and keeps the original gait, hit shapes and behavior.

## Field Test 92 (v0.92.0)

- Reused height samples during terrain streaming so nearby and distant terrain can join with less repeated work. Road grades, terrain meshes and collision are unchanged.

## Field Test 91 (v0.91.0)

- High-magnification scopes retain fine stone detail on distant cliffs where the screen can resolve it. Normal views, terrain geometry and streaming are unchanged.

## Field Test 90 (v0.90.0)

- Field Atlas captions no longer cover other landmarks, relay markers, pins or the scale. Names placed farther away have a short guide line; pin and fast-travel locations stay the same.

## Field Test 89 (v0.89.0)

- The desktop Graphics menu offers optional 4× edge smoothing for 3D silhouettes. Existing settings stay off unless enabled; quality presets leave the choice alone. The HUD and web rendering are unchanged.

## Field Test 88 (v0.88.0)

- Options → Graphics includes Full, Reduced and Sparse ground foliage. Only small decorative plants change; terrain, solid trees, and progress are unaffected.
- The western offshore horizon fades into the sky instead of stopping at a bright, stepped edge. The shoreline and playable water keep their existing look and collision.

## Field Test 87 (v0.87.0)

- Installed real foundations under nine elevated floors at Vesper Hive, Brine Vault, Umber Harvest, Cinder Nest and Twin Vesicles. Existing floors and road approaches are unchanged.
- Cinder Censers now have open seed cups and folded wax leaves, with their original placement, collision and mesh budget.

## Field Test 86 (v0.86.0)

- Set the two elevated Vermillion Chapel platforms on solid piers fitted to the actual slope. The original decks, stairs, and access paths stay in place.
- Western coastal water shows mineral shoals fading into deeper water, with broad moving swells. The shoreline, water level, and swimming physics are unchanged.

## Field Test 85 (v0.85.0)

- Cleared 36 more roadside fixtures from shoulders and pavement edges without removing them. The Basin-wide regression also checks fixture clearance against the paved-road index.
- Vermillion Chapel now reads as a foundry, with fired-clay frontage, copper flues and a pitched gate. Its original collision remains intact.

## Field Test 84 (v0.84.0)

- Cleared four additional road junctions by moving or turning fixtures onto safe shoulders. All adjoining lanes and their paving remain intact.
- Black Halo's foothills now have dark obsidian flats and a pale ash band across the existing ridgeline. Geometry and collision are unchanged.

## Field Test 83 (v0.83.0)

- Cleared 15 road obstructions caused by misplaced cargo wrecks, posts, and field stations. The fixtures and paving are still there, but the carriageways are clear.
- Added a distinct copper-and-ceramic brine condenser to the eastern Reef pump station without changing its collision.

## Field Test 82 (v0.82.0)

- Atlas pins now survive Continue, including named road destinations, towers, and custom map points. Clearing a pin saves immediately too.
- Moved the Aubergine Shelf field station off the paved lane and gave the nearby road arch a distinct fractured crown. The roadbed and arch collision are unchanged.

## Field Test 81 (v0.81.0)

- When you're near a pinned road route, the HUD points along the next stretch of that road instead of straight at the destination. It returns to a normal pin bearing at breaks in the mapped road.
- The western Prism Basin has a continuous dry wash with darker clay, pale silt banks, and exposed strata. Pavement and collision are unchanged.

## Field Test 80 (v0.80.0)

- Pinned Atlas road routes also show on the minimap, so you can follow turns while riding without reopening the full map. The highlight uses the mapped road spans and clears on arrival.
- A wind-monitoring relay breaks up the western flats skyline with two distinct sail housings. Its road clearance and collision are unchanged.

## Field Test 79 (v0.79.0)

- Windows release checks now continue two isolated saved checkpoints in a fresh process and ride a Basin route using the exact exported game data. That expands coverage; it does not establish a fix for the previously reported crash.
- Tunnel walls now read as cast mineral panels, with staggered joints, tie holes, and subtle seep marks. Conduits, pavement, and collisions are unchanged.

## Field Test 78 (v0.78.0)

- Pin a named landmark to preview a route along the mapped road connections from your nearest approach. No new pavement or fast travel is implied.
- Tunnel labels sit in front of the structural lip so they stay visible on approach. Grades, pavement and collision are unchanged.
- Black Halo's Moonspindle trees have arched branches and open lantern-like seed cages, with fewer triangles and the same trunk collision.

## Field Test 77 (v0.77.0)

- The navigation HUD shows the pinned place's name and scales up in portrait. On a bike, directions follow the bike's heading rather than free look.
- Two Chitin Reef basins now have pale mineral banks and darker runoff channels. No new vegetation, collision, or geometry was added.

## Field Test 76 (v0.76.0)

- Select a settlement, fortress, or anomaly in the Field Atlas to pin its exact named location. Nearby relays are still separately selectable, and map symbols are easier to see in portrait.
- Brine Chimney plants have bent reef-like trunks and irregular crowns instead of repeated cups. Their placement and collision stay the same.
- Regression tests now cover the road surface as nearby terrain loads and unloads at two previously reported Meridian views.

## Field Test 75 (v0.75.0)

- Opened both signed Farlight approaches and moved the lab back from the east track. Cleared the section of Cinder Nest's fence that crossed its actual paved exit.
- Added motorcycle regression rides at both locations without changing general handling or removing the neighboring fences.
- Ashfall's rock arches now have weathered mineral layers and softer fine detail. Shapes and collision are unchanged.

## Field Test 74 (v0.74.0)

- Outpost streets have distinct service windows, freight shutters, utility panels and shallower entry awnings; doorways and ramps remain clear.
- Both paved approaches to Farlight Colony are signed so the change to a settlement track reads as intentional. Road clearance is unchanged.
- Options → Graphics now has Automatic, Performance, Balanced and Detail presets. You can still tune each option, and switching presets leaves camera motion alone.

## Field Test 73 (v0.73.0)

- Outpost towers have recessed vertical detail, grouped architectural bands, and calmer glass and masonry. Collision, roof access, and streaming limits are unchanged.
- Basin stone and ash suppress close-range speckling; distant terrain detail under scopes stays intact.
- The Field Atlas distinguishes genuine water from low dry ground and uses shaded terrain relief instead of bright speckles. It prepares the survey in brief slices on first open.

## Field Test 72 (v0.72.0)

- The Field Atlas follows real curves and detours, including Meridian's approach. Fortress outlines draw upright, and waypoint labels fit smaller screens.
- Frontier roads use matte rolled basalt and softer ash shoulders. Lane markings, grades and collision are unchanged.
- The Meridian Atrium has a continuous bevelled navigation canopy with recessed lighting and acoustic baffles in place of the squared overhead pieces.

## Field Test 71 (v0.71.0)

- Options → Graphics lets you choose 3D resolution, terrain distance, sun shadows, live mirrors, and camera motion. Preferences persist separately from save progress. Windows retains its extended horizon option.
- The Skyway and its pit are now enclosed under a tall fitted canopy with windowed walls. The open center over Meridian, track clearance and elevator access remain.
- Refined the Basin daylight sky with cloud layers, clearer rings and moon details, plus subtle distant rock relief under zoom without raising the terrain streaming budget.

## Field Test 70 (v0.70.0)

- Shallows remain walkable, while deep water supports real surface swimming. The player rises off the lakebed, can swim out to shore, and cannot jump off the submerged floor or queue traversal gear.
- Meridian Skyway has an approximately 1,834-foot circuit, 98-foot lane width, eight spaced practice targets, and a gentler exit from the marked bend. The pit, rails and working elevator remain.

## Field Test 69 (v0.69.0)

- The marked western edge now curves into shallow coast and open water rather than running abruptly into the dry world limit.
- The tutorial exit points to safe map travel back to Meridian, and Relay 24 no longer consumes the ladder grab when you back across its foot.
- Fixed overlapping asphalt and lane paint at the old west Meridian merge without changing the road surface area or collision.
- Trail ambience prepares in small slices instead of generating its whole loop during the first playable frame.

## Field Test 68 (v0.68.0)

- Added an animated first-person torso and legs on foot, and a seated rider with sleeves connected to both the shoulders and handlebar grips.
- Relay commanders face the entrance, survive an opening burst, and give players real cover to use after a safe ladder exit.
- Added fixed off-road patrols alongside occasional wandering enemies that vary by session. Fortress defenders load ahead of fast riders instead of appearing beside them.
- Restored the climbing hand cycle for unmarked surfaces while keeping hands planted on authored relay rungs.

## Field Test 67 (v0.67.0)

- Continue prepares the saved area at the title screen instead of loading the hub and then immediately rebuilding nearby terrain.
- The motorcycle now has a readable live MPH dial and rear-view mirrors.
- Relay ladder hands now grip the actual rungs and release cleanly when dismounting.
- The automatic turns red with heat and has a distinct hot inspection. The pistol twirls, the scoped rifle checks its current magazine, and the shotgun examines a randomly marked live round through a cracked loupe. These poses do not change aim or ammunition.

## Field Test 66 (v0.66.0)

- Moved the marked Ashfall Basin gate supports and cargo wreck clear of the paved driving lanes.
- Removed stacked pavement and conflicting lane paint at two newly reported convergences, without changing terrain or driving grades. Restored center dashes at the marked bare merge.
- Fixed three recorded downhill motorcycle stalls caused by opposing road-mesh contacts. Real obstacles still stop the rider.

## Field Test 65 (v0.65.0)

- Blended the lighting on the Meridian entrance ramp and made the empty Skyway lift hold above an occupied landing.
- Training rooms now reset after a real exit, without resetting campaign progress. Training dummies animate sideways movement instead of appearing to slide.
- A motorcycle can cross shallow water but stops at the deep-water edge. Rider gloves stay connected to the bars while steering.
- Removed overlapping asphalt on the two marked road convergences without changing terrain collision or other road tiles.

## Field Test 64 (v0.64.0)

- Windows: Continuous Playtest can resume after restarting or updating. Choose **Keep Auto Report on after restart** and Start once to save the pairing with Windows account protection. Stop clears that saved consent.
- Corrected the Pressure Hall roof lighting boundary, stopped blocked slides from restarting themselves, and made nearby guards investigate thrown or rolled grenade detonations without revealing the player.
- Moved the marked streetlights farther off the shoulder and cleared a service island and relay gate from two travel lanes.

## Field Test 63 (v0.63.0)

- Regraded both roads at the separate eastern ledge intersection to remove the near-vertical approach.

## Field Test 62 (v0.62.0)

- Regraded the marked Ashfall Basin crossing so its two roads agree on a shared elevation. Both approaches now join the crossing without the steep drop inside the traveled lane.

## Field Test 61 (v0.61.0)

- Windows can refresh a staged update and skip directly to the latest release with one manual restart. A failed refresh leaves the existing verified download ready.
- Windows releases can include direct changes-only packages for up to three recent builds, with a full-download fallback.

## Field Test 60 (v0.60.0)

- Moved the marked Pump Terrace bollards back to the actual road shoulder and centered three Relay Crossing gates over the current roadway. Their collision stays clear of the traveled lanes.

## Field Test 59 (v0.59.0)

- Smoothed the sharp grade on the marked east branch leaving Meridian. The bike can ride its full approach without the previous steep kink.
- Added marked climbing bays to fortress catwalks. They give players room to mantle onto the walkway without phasing through normal overhangs.

## Field Test 58 (v0.58.0)

- Meridian's playable roofs now consistently use the outdoor lighting. The rooms below keep their shared indoor look, and the actual ramp still transitions to the Basin sky and haze.

## Field Test 57 (v0.57.0)

- Wildlife holds its position and pose while the pause menu or playtest description editor is open. Resuming continues from the same state.

## Field Test 56 (v0.56.0)

- Tap N for a quick playtest marker, or hold N to add a description. Enter saves it; Escape skips the description but keeps the marker. The report uses the moment N was first pressed.

## Field Test 55 (v0.55.0)

- The invisible Basin map limits still block movement, but no longer act as climbable walls. Normal climbing on real walls is unchanged.

## Field Test 54 (v0.54.0)

- Prevented a motorcycle fall through solid Basin terrain after a tight foliage collision. A short, capsule-checked recovery keeps the bike on the surface without resetting the player. Normal drops and tunnel routes remain unchanged.

## Field Test 53 (v0.53.0)

- Press N while Windows playtest recording is enabled to mark an important moment. The complete report is kept, with a timestamp pointing to the exact gameplay sample.

## Field Test 52 (v0.52.0)

- A north-up HUD minimap shows your heading, nearby roads and tunnels, waypoints, and your atlas pin. An off-screen pin stays on the rim to point you in the right direction.

## Field Test 51 (v0.51.0)

- Hold S on the motorcycle to brake to a stop and then reverse at up to 16 mph. Backing up does not ram enemies or breach walls.
- Tap B to cycle unlocked commander rewards, or hold B to open their separate gear wheel and release it to equip. On touch, hold KIT and drag to a choice.
- Atlas travel prepares landing terrain across multiple frames and shows a clear loading state. The player stays put until the landing is safe.

## Field Test 50 (v0.50.0)

- Pin any location in the field atlas and continue exploring with an on-screen direction and distance. Click an empty spot or a locked tower to pin it; click the same spot to clear. Right-click or use P to pin an unlocked destination without fast travelling.
- Motorcycle rams still take down regular enemies in one hit. A commander takes damage based on impact speed and stops the bike unless the hit finishes the fight.

## Field Test 49 (v0.49.0)

- Frontier terrain shares vertices wherever the near terrain meets the distant horizon. This cuts work per streaming transition without changing the terrain's shape, road surface, or collision.

## Field Test 48 (v0.48.0)

- Live riding reports revealed a curb that stopped motorcycles at Meridian and an eastern split that turned a lane into a wall. The promenade is flush and the routes at the split share one driveable shelf.

## Field Test 47 (v0.47.0)

- The Windows EXE adds opt-in Continuous Playtest reporting. A paired inbox receives game-only timing, movement, collisions and periodic game images. The game keeps unsent chunks and removes its local copy only after a verified receipt.

## Field Test 46 hotfix (v0.46.1)

- Motorcycle pavement traction checks elevation, so being above a tunnel or road does not count as being on it.

## Field Test 46 (v0.46.0)

- Basin roads use graded roadbeds, rounder bends, and better connections at tunnels, gates, and Meridian.

## Field Test 45 (v0.45.0)

- Playtest Report records the last 35 seconds of opted-in diagnostic gameplay and one paused game frame. Export a local JSON to share with a bug report; no automatic upload.

## Field Test 44 (v0.44.0)

- Frontier streaming reuses distant terrain and road geometry and spreads new horizon work across frames, reducing stalls during fast travel across the Basin.

## Field Test 43 (v0.43.0)

- Windows can download only changed blocks when a matching update patch is available. It verifies the rebuilt EXE before a manual restart and falls back to the full download otherwise.

## Field Test 42 hotfix (v0.42.1)

- On Windows, verified updates remove their own previous executable after a successful launch. Failed updates retain the rollback copy; saves and separate downloads are untouched.

## Field Test 42 (v0.42.0)

- Outpost and hub shutters lift in about a fifth of a second and start early for an approaching motorcycle.

## Field Test 41 (v0.41.0)

- Motorcycle rams carve a local opening through breakable walls and retain 75% of approach speed after breaching or defeating an enemy. Solid scenery still blocks the bike.

## Field Test 40 (v0.40.0)

- The motorcycle now builds speed to 160 mph, with stronger braking at high speed and steering tuned for the higher cap.

## Field Test 39 (v0.39.0)

- The motorcycle builds speed gradually to 90 mph. Use W to accelerate, A/D to turn, S to brake and V to dismount. While riding, jumping, crouching, sprinting, sliding and shooting are disabled. A direct ram defeats an enemy and stops the bike. The motorcycle has a new model and original engine, ignition and impact sounds.
- Take the marked elevator in Meridian Atrium to the **Meridian Skyway**, a 1,713-foot circuit with climbs, dips, a pit lane and 15 training dummies. Use X at the elevator (USE on touch) to ride up or return. Motorcycle ownership is still a Ghostlight Stoop reward. On touch, KIT cycles equipped rewards, GEAR/OFF mounts or dismounts, and the movement stick drives and steers.

## Field Test 38 (v0.38.0)

- The start menu offers New Game or Continue, Options, and a confirmed Clear Save. Pause offers Resume, Main Menu, and optional Save Now instead of Restart at Base or encounter reset buttons.
- Autosave records progress on deployment, every 15 seconds at a grounded checkpoint, when pausing, and after milestones such as defeating a commander, unlocking a waypoint, or fast traveling.
- Clear Save removes the local campaign, recovery copies, and commander rewards but keeps audio and control settings. Desktop and browser saves remain separate.

## Field Test 37 (v0.37.0)

- Ghostlight Justicar at Ghostlight Stoop unlocks the Motorcycle; Lacuna Reaver at Lacuna Relay unlocks Impulse Boots. Prior wins carry over to the new rewards on launch.
- Impulse Boots are passive: one ground jump and three fresh airborne jumps, with no change to planar momentum or landing reset behavior.
- 18 new waypoint towers (24 total) fill gaps between routes and landmarks. Defeat the summit commander to unlock fast travel from the atlas.

## Field Test 36 (v0.36.0)

- Outpost entrances use approach-activated shutters with obstruction protection and closed-door collision.
- A continuous road surface and edge marking runs through tunnel mouths, open terrain, and outpost approaches. The terrain apron joins the road grade and has a rounded, buried outer edge.
- Reworked basin, tunnel, fortress, and Meridian shaders use quieter surfaces and lower-contrast seams. Fortress edges, range props, and atrium seating have fitted bevels, biome boundaries blend gradually, water reflects the muted sky, and flora silhouettes are more varied.
- First-person grip and sleeve geometry is fitted per weapon; finisher contacts use smaller effects that obscure less of the view.
- Health regeneration starts 2.5 seconds after taking damage (1.75 seconds with Medweave); the recovery rate is unchanged.

## Field Test 35 (v0.35.0)

- Mountain roads have fitted tunnel crowns and physical portal returns. The stone caps taper into the surrounding terrain, and the portals keep their original driving clearance. Slope material has subdued mineral bands and distant water no longer goes pink.
- Meridian's atrium and indoor rooms now share exposure, key light, ambient color and surface textures. Outdoor lighting starts outside, while the atrium keeps its view of the Basin sky.
- Keep the full outpost roster, but only a small frontline pursues; reserves hold ground and rotate in. Firing waves leave longer openings to move or recover behind cover.
- Rounded gloves, separately shaped fingers and a thumb that closes into the grip replace the angular gauntlets. Farline's rifle shot is a single crack with a short irregular tail, not a sequence of pitched echoes.

## Field Test 34 (v0.34.0)

- One temporary super window still follows weapon swaps. The Pivot becomes dual-wield, Breakbeam converts to the **Super Shorty** with double damage, and Gridline attaches a coolant unit to prevent overheating. Farline swaps to a separate 12-round magazine with twice its normal fire rate and 1.5× normal shot damage.
- Press **I** to inspect the equipped weapon or its currently active super form. Start another action to put it back into combat position.
- Meridian exterior service bays have clean roof-to-wall joints: the competing red and blue faces no longer overlap the roof.

## Field Test 33 (v0.33.0)

- Meridian's rooms and ranges share an architectural finish shader. The Basin has smoother near-to-far terrain, fixed overlap when detailed tiles appear, less grainy ground, and closed, planted flora geometry. Remnants and wildlife have more distinct profiles and smoother contours.
- Outpost walls have a full walkable catwalk with guardrails, gate bridges and access ramps.
- Commanders resist point-blank head-pellet stacking. Outpost guards stagger their attacks and spread their search instead of all closing on the same position. Regular shotgun damage is unchanged.
- Trails emit from the actual rendered muzzle under movement and recoil. Shell reloads show each inserted round; first-person sleeves, gloves and finisher limbs share one rig, and the weapon stays hidden during unarmed finishers.
- Breakbeam has a short bass-heavy blast and mechanical pump; Farline has a sharp crack and two spaced reflections.

## Field Test 32 (v0.32.0)

- Keep holding **Space** at the top of a wall climb to pull yourself over onto a clear surface. A blocked landing does not pull you through geometry.
- Windows downloads and verifies updates in the background, including during a run. Restart only when you choose. [Upgrade instructions for older builds](docs/windows.md).
- Replaced the shared synthetic hit sound with distinct weapon reports, material impacts, footsteps, controls, and creature cues. Steel rings, grit scatters, and the suppressed pistol has a short, dry sound.
- Grenades apply distance-based splash to every exposed enemy, including tightly packed groups. Bodies no longer shield one another; solid walls still block damage.

## Field Test 31 (v0.31.0)

- Different footsteps on steel, concrete and Basin ground, impact-scaled landings, and positional hostile charge and discharge cues. Equipment has its own draw and reload beats, with separate room, deck and Basin sound beds that fade between areas.
- Reloads show shotgun shells entering before the pump, pistol hand-over-slide, and the rifle magazine rocking into place before the bolt cycles. The four weapons have distinct first-shot and draw poses.
- Dashes, slides, takeoffs, landings and ledge steps drive distinct first-person gear motions. The gear also settles cleanly after climbing; camera aim and gameplay timing are unchanged.

## Field Test 30 (v0.30.0)

- Read incoming hits from the red screen edge, bright directional chevron, impact sound and health meter. Outdoor guards share a firing cadence, show a longer warning, and cancel charged attacks when blocked by cover. Crouched detection takes longer and suspicion clears faster when you break sight.
- Six waypoint towers now have 12–30 floors, ladders instead of ramps and rest platforms on long climbs. Move toward a ladder to mount, up/down with forward/back, and jump to dismount. Summit commanders still unlock fast travel.
- Wall climbing and ladders have distinct visible hand cycles. Ground wildlife now articulates its hips, knees and planted feet, while Lumawings flap and glide.
- Refined rock/soil contrast and ribbonwood shapes, rebuilt Remnant silhouettes and attack-glow scale, and fixed scoped terrain/proxy overlaps, long-range joins, and road fragments.

## Field Test 29 (v0.29.0)

- Replaced the Basin’s high-contrast procedural stripes with original basalt and ash-grit textures. Slopes use world-space mapping, and distant terrain now joins the same edge vertices as playable terrain instead of using overlapping skirts.
- Kept the ringed sky and teal/copper light. Added wispy high clouds, more distinct cloud shading, and finer detail in the planet and rings.
- Reshaped Emberback and Glasshorn, and refined the three Remnant masks. Creature collision and encounter behavior are unchanged.
- Terrain source assets: `art/ashfall_basalt.png` (weathered iron basalt with shallow chips) and `art/ashfall_grit.png` (compacted ash with embedded graphite and oxide grains), generated with the built-in image tool and prepared as 512-pixel mipmapped material maps.

## Field Test 28 browser update (v0.28.1)

- Web starts in stages and loads the same prebuilt road, tunnel, and fort index as desktop, before activating the 3D view on Deploy. The loader reports slow starts and lost graphics contexts instead of silently leaving a black canvas.
- Phones and tablets get a movement stick, drag-to-look, and on-screen combat and map controls without mouse capture. Desktop controls are unchanged.

## Field Test 28 (v0.28.0)

- First visual makeover: a daylight sky with clouds and a ringed world, low basin haze, layered rock and shoreline materials, six naturally eroded arch landmarks, and rippling water. Outpost surfaces get concrete, panel seams, and window lighting; transit bores get liner panels, conduits, fixtures, and reflectors.
- Emberback, Glasshorn, and Lumawing have new models and motion, with fitted collision. All three Remnant shapes get new silhouettes and a lower-cost crowd version. First-person weapons use beveled receivers, finer surface texture, and less accent glare.
- **31 new combat animations:** eight first-person finishers, six additional training-dummy deaths, six additional Remnant deaths, and eleven guard reactions to live events. This count excludes visual revisions and the redesigned wildlife motion.

## Field Test 27 (v0.27.0)

- The Basin has biome-specific canopy groves, shoreline reeds and filter chimneys, ribbonwood, scrub, and dense understory patches instead of repeating the same silhouettes. Plants stream in groups and keep roads, tunnels, and built areas clear.
- Look for three kinds of alien wildlife: Emberbacks defend their habitat, Glasshorns attack only if hit, and passive Lumawings flee. Wildlife is separate from outpost garrisons, and a defeated creature does not instantly return when you leave and re-enter its habitat.

## Field Test 26 (v0.26.0)

- **Tap middle mouse** to swap to your previous weapon. **Hold** it to open the redesigned slow-motion wheel, then release to equip. Normal speed returns as soon as you close it.
- Guards have a narrower forward view and can spot you on a modest rise, but not far overhead. They no longer spawn or patrol on roofs, while still using upper interior floors.
- Meridian gets new layered materials, room lighting and a suspended navigation ring. Refinements include distinct reload hand paths, animated weapon changes, separate grenade actions, a shield gesture and two new melee finishers.
- **M** opens the atlas. Click an unlocked marker to travel, including the return to Meridian. Each landmark tower unlocks only after you beat the commander at the summit. The **T** shortcut is gone.
- Use **Continue** on the start menu. The game saves local checkpoints automatically; **Pause → Save Now** is optional. Web and Windows saves are separate.

## Field Test 25 (v0.25.0)

- Sealed the unwanted gaps beside the south atrium entrance and windows. The intended entrance to the Stealth Grounds stays open.
- Discovering a body alerts nearby guards into a local patrol with heightened vision. Guards who can see a finisher back away while it plays. Chain follow-ups now require a target within roughly 16 feet.
- Bullet reach is tripled on all four stock weapons; damage falloff, clear paths and cover still matter. Windows builds draw the distant terrain three times farther; other builds keep the existing viewing distance.
- Options saves independent hold/toggle modes for crouch, sprint and aiming. Sliding tops out at 45 mph. Hold **Space** against a wall to climb; release it to drop.

## Field Test 24 (v0.24.0)

- The new **Stealth Grounds** connects directly to the south side of the Meridian Atrium. Practice rear and aerial takedowns, suppressor work, and cover penetration, with its own **Reset Stealth** button.
- Quiet ground and aerial takedowns restore full health. Tap **F** during an active finisher to queue one nearby target; you can chain up to three follow-ups after the opener. Walls and unsafe drops stop the rush.
- Walk or run into a low ledge to climb it automatically when the top and headroom are clear. This doesn't replace the regular jump or interrupt a slide.
- Tap **F** against a breakable wall for a medium breach. Bullets pierce one sufficiently thin soft panel with reduced damage. Structural walls and the reinforced outpost perimeter still stop them. Hits through cover do not get the clean-headshot finisher bonus.

## Field Test 23 (v0.23.0)

- Pursuers search your last visible position instead of tracking you through walls. Stay out of their sight for seven seconds and they give up. Being seen again resets the timer.
- Start a slide while sprinting and keep holding crouch to accelerate without a speed cap while grounded. Release crouch to stop sliding, or jump to carry the speed into the air.

## Field Test 22 (v0.22.0)

- A guard wounded by the suppressed Pivot investigates the firing position. Other guards do not hear the pistol or receive a callout from the hit alone.
- A direct hit on an enemy head is lethal with the Pivot, Gridline, Farline, Minigun, or a direct rocket hit. Breakbeam needs a near point-blank head hit; distant pellets and explosive splash use ordinary damage rules. Farline headshots still refill its magazine.

## Field Test 21 (v0.21.0)

- Open **Options** from the title or pause menu to set master volume. The slider includes mute at 0% and saves automatically on this installation.
- A small symbol at the top shows a search, a discovered body, suspicion, or a confirmed sighting. Nothing appears while undetected. The symbol moves below an active commander health bar.

## Field Test 20 (v0.20.0)

- Loud weapons draw nearby enemies toward the firing position even on a miss. The Pivot's visible suppressor keeps normal and Deadlock shots quiet; it does not stop guards from seeing you.
- **Hold F** behind an unaware enemy for a quiet takedown, or aim down and hold **F** while airborne up to about 33 feet above one for a distinct drop finisher. A quick **F** tap still does the normal melee finisher. Solid cover blocks both.
- Quiet defeats do not trigger immediate panic. Bodies remain visible, and a guard who actually sees one alerts allies within 300 feet to investigate the body, not your location.
- Farline now has true 15× and 20× zoom, in addition to the original five positions.

## Field Test 19 (v0.19.0)

- **C / Ctrl** crouches for quieter movement and slower guard recognition. Guards have a forward field of view; fit behind real cover or get out of sight before the meter fills. Sprinting draws attention faster and nearby guards investigate loud footsteps.
- A small reticle meter distinguishes **Undetected**, **Being Noticed**, **Guards Investigating**, and **Spotted**. Noise alone cannot trigger a squad alert. A confirmed sighting still starts persistent pursuit and the existing 300-foot callout.
- Hostile mounted sentries still watch their radius, but take longer to lock onto a crouched player and aim at the crouched body's real height.

## Field Test 18 (v0.18.0)

- A wounded Remnant checks the direction of the shot for up to 79 feet or five seconds, not indefinitely. Unaware nearby allies scatter when one is hit or killed; allies with a known player position don't panic.
- A guard who actually spots you calls out your last known position to allies within 300 feet. They investigate that report, not a live marker. Only fresh direct sightings start a persistent chase or send another call.
- Windows now downloads, verifies and applies updates inside the game. Choose **Check for Updates**, **Download in Game**, then **Apply & Restart**. Older copies need one final manual replacement.

## Field Test 17 foundation

- **Farline rifle:** 2×, 4×, 6×, 8×, or 10× optical zoom. Press **Z** to cycle or scroll while aiming to step both ways. Standard reach is 3,281 feet (4,593 in super), with at most 3% damage falloff. A confirmed head hit on a living enemy refills all six rounds, including if that shot used the last round. Terrain and hard cover still block it.
- **Gridline automatic:** no magazine reload. Sustained fire builds heat until the weapon temporarily locks. Burst fire or switching weapons lets it cool. The separate commander Minigun still has its own behavior.
- **Breakbeam shotgun:** two quick shots before a 0.32-second pump cycle. The support hand slides with the fore-end. Point-blank contact still drops common enemies in one shot; commanders don't use that instant-kill rule.
- Remnants patrol until they spot you, then keep pursuing even after they lose sight. Their shots still require real visibility. Outdoor spotting reaches up to 410 feet; standard outdoor attacks reach 161 feet.
- The eleven commanders have enlarged models and fitted hitboxes, individual boss bars, and different telegraphed attacks. Rewards, outpost locations, and respawn rules carry forward. A close-range finisher opens up at 15% boss health.

## Field Test 16 foundation

- Outposts now mix 4–25 playable stories and distribute defenders across both streets and floors. The perimeter is 164 feet tall. Local breaches keep their exact shape, but the runtime recycles old physical rubble and converts older damaged bays into static collision.
- Each of the eleven forts has one commander with a distinct unlock. The first five are Minigun, Rocket Launcher, Grapple, Motorcycle, and Glider. Six other forts unlock permanent movement, defense, or recovery upgrades. Press **B** to cycle acquired gear and **V** to use traversal gear. Unlocks are stored in this installation; browser and Windows saves are separate.
- A connecting point-blank shotgun blast drops an enemy without bypassing cover. The guns and both first-person sleeves have distinct silhouettes, and the sentries have structural mounts and track visible targets during cooldown.
- More steep road sections are replaced by actual drive-through mountain bores, including connections off the Meridian approach. Large rocks sit into the same triangle terrain used for collision.
- **[Windows x64 builds](https://github.com/Unborne-Fetus/Crackshot/releases)**: standalone EXE with **Check for Updates** in the pause menu. The update check opens the official release and does not install automatically. See [Windows notes](docs/windows.md).

## Prior field test foundation

- **Meridian Atrium** is a single floating base in the center of the 40-square-mile Basin. Walk east to the optional tutorial, west to both shooting ranges, or straight north down the exterior ramp. Thrusters visibly support both wings and the connecting decks. **T** recalls you to the atrium from outside without refilling health or ammo.
- All eleven city outposts are ⅛ square mile, one quarter of their previous area. Streets mix 3–10-story blocks with narrow alleys, differing architectural profiles, furnished floors, setbacks and rooftop links. The existing Remnant garrisons remain and stream by location.
- The 82-foot walls still use the tutorial’s irregular local fractures, weapon tiers and physical debris. Enter through a gate or make a breach. Friendly and hostile pulse turrets have recognizable moving emitters and fitted hitboxes. Hostile turret and wall damage persists within your session.
- Mountain roads cross major ridges in walkable, illuminated tunnels, with open portals, a solid roadbed, and preserved terrain above. The field atlas marks the bores. Clear a command garrison and use **X** at the relay.
- Pivot keeps its sprint-fire and timed Deadlock. Breakbeam decisively wins close fights but falls off sharply. Gridline fires at 900 RPM and interrupts enemy windups. A clean Farline headshot can drop a full-health Heavy within rifle range; body hits and hard cover still matter.
- Terrain, props and encounters stream in spatially. Distant infrastructure remains visible in simplified form, and the Web build can scale 3D resolution without softening the HUD or atlas.

Four rebuilt weapon silhouettes and animated reloads, distance-based footfalls, movement camera bob (stronger while sprinting), directional dashing, and a lower impact grenade arc. The build version is shown in the pause menu. Range signage uses feet. Widescreen and ultrawide viewports expand the range without stretching the image or moving HUD elements away from their corners.

- Walk, sprint, crouch, slide and double-jump with aim independent of locomotion. Crouch while sprinting to slide; clear the low passage before standing. Shots kick the view up and sideways; crouching and aiming down sights both steady it. Aim stays where recoil moves it until you correct it. Health rapidly recovers after 2.5 seconds without a hit. Q dashes. Tap E for the selected field tool and hold E for the utility wheel.
- Shotgun, full-auto, pistol, and long-range rifle. Magazines hold 8 shotgun shells, 40 automatic rounds, 16 pistol rounds, or 6 rifle rounds, with unlimited reserve. Press F near a visible enemy for one of six fast finishers. You cannot take damage during the animation, and your gun stays equipped. The pistol uses a two-handed grip. In its super mode, one trigger press queues a burst across up to three close targets, taking down Scouts and Sentries in one shot, while armored Heavies take more. Guns deal less damage across longer distances.
- Earn a timed Super through real combat defeats, then press Tab once the charge is full. Your support hand grabs and operates controls to physically alter the same weapon, then reverses the operation when the super ends. The selected loadout stays locked until the Super expires. There is no shot cap, and pressing the activation key again does not refresh the active window. Supers emphasize their weapons' strengths with tradeoffs, rather than replacing normal gunplay.
- Hold G to preview the longer throw arc, then release to throw. Quickly tap G twice to roll the grenade along the floor. It carries your sprint, slide, or strafe momentum without slowing you, and firearms wait until the grenade leaves your hand. The small grenade icon gains color as it becomes ready. Shots and grenades break only irregular shards near an impact on marked panels. Pistol is low, automatic mid, rifle high, shotgun and grenade full. Untouched sections stay solid, and irregular pieces fall as debris. Grenades also do more damage to nearby enemies. Restart the range to rebuild its walls.
- Turn west from the atrium for target practice in Pressure Hall and live crash-test dummies in Sentry Foundry. Turn east for tutorial movement, shooting, breach practice and two combat drills. The pause menu can respawn targets or enemies in your current area without resetting your loadout or a breach. Models are original procedural Godot 3D geometry, not imported game assets.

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
| Z / wheel while scoped | Rifle zoom: 2×, 4×, 6×, 8×, 10×, 15× or 20× |
| F | Close combat finisher |
| Q | Dash in your input direction, or forward with no input |
| M | Open or close the Ashfall Basin field atlas |
| M, then click an unlocked marker | Fast travel, including Meridian Base |
| X | Bring a cleared compound’s dispatch relay online |
| B | Cycle unlocked commander gear |
| V | Grapple, toggle motorcycle, or hold to glide |
| E | Tap to toggle the selected tool, hold to choose flashlight or binoculars |
| 1 / 2 / 3 / 4 | Shotgun / full-auto / pistol / rifle |
| Wheel up/down | Cycle weapons |
| Middle mouse (tap / hold) | Tap for the last weapon, or hold for the slow-motion wheel and release to equip |
| R | Reload |
| Tab | Activate a Super (loadout stays locked until it expires) |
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
