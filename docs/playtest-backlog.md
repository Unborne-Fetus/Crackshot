# Playtest backlog — chronological audit

Scope: manually marked reports from Field Test 127 onward. A later changelog entry indicates implementation, not necessarily a new runtime reproduction. Reopened or repeated reports take precedence. No report is considered runtime-verified solely by this ledger.

## Reviewed older reports (127–135)

- 127: elevator lighting, supports, enclosure (129, 131, 133); report length (129); building cluster and intersection (129, 144); nitrous and mirror mounts (129); more tunnels (129, 135); binoculars (129); planet/sky presentation (135, 146); smooth sky motion (render-frame substep in arena); boss difficulty (151); sentinel gray finish (152); crew area/gear display (129–130); tutorial stuck/length/yellow dummies/night color (129); near-shot recognition, mirror smoothness, Atlas forward movement and pin (129, 145, 148, 151).
- 128: Model Workshop (129, 133–144); ramp shader changes, elevator roof/shaft, portal collision (129–133, 148); sky/horizon seam requires targeted visual recheck; arm/body clipping (129, 133, 150, visual recheck needed); nearby target reactions (129–130, 133); tutorial exit and slide (129, 137, 149, 152); opal coolant (129, 131); utility wheel/zoom (129, 133); radio (131–142); fauna response and pack alert (130); motorcycle headlight and momentum (130); bark and pistol size (131); pause motion (130).
- 129: motorcycle collision, diagonal rewards, bed time/encounter reset, wall armory (130); ramp appearance and distant terrain (131, 134); carrier details/supports (131, 133, 135); parked motorcycle hands removed (131).
- 130: clearer coolant (131); walkable model gallery, unique reward models, display brackets/text/super row, yellow stealth dummies, rest animation, Foundry reactions, portal formatting and elevator appearance, Skyway gap, binocular zoom (133); mirrors (133, 145, 148). Mistaken/retracted reports skipped.
- 131: coherent carrier, connected recessed lights, Workshop marking (133); distant mountains, clipping and slide (133–137, 149, 152); detailed polisher (134); radio audio (134–142; later request to continue radio across gear switches supersedes earlier stop request).
- 133: all specimens, carrier symmetry/engines, planets/clouds, gradual cleaning, bedding, fauna species (135–136, 144, 146, 148).
- 134: radio, reach/contact and cloth, flat slide, redundant road and exterior structures (137, 142, 144, 149); automatic wall/window approach and extended-ramp eligibility (152).
- 135: changelog (144, 147).

## 138 onward — ongoing

- 138: four-wing gallery and central relief implemented in 142/146/148. Idle animations and the yellow training dummy preview are addressed in 152; individual bespoke animation sets and deeper model detailing remain open. More enemy variants and plant species remain open. The requested 20 natural infrastructure specimens are implemented in 153 (19 new formations plus the existing stone arch); 82 permanent gallery entries and deterministic rare world placements. Runtime checks pending. Bronze Marshal replaced the player model in 149–150; visual validation is outstanding.
- 148: the audio, boss, beacon, vegetation, off-road and specimen-carry batch shipped in 151. Remaining mirror/display, miniature structures, material expansion, dismount animation and weapon-detail reports still require work. 

Next audit: finish the remaining v138 notes, then v139 onward in chronological order. Keep uncertain visual reports open for in-game checking rather than duplicating changes.

### Field Test 153 follow-up

- Windows 152 published successfully. Web 152 failed the wall brush contact regression; fixed the actual contact priority in 153 rather than weakening the assertion.
- 138: realistic display size, permanent distant meshes, material navigation, true masonry preview surfaces, radio shuffle, carrier wing clearance and wall/glass cleaning already have implementations in 142–148; the automatic wall approach was repaired in 153. More plant and enemy variety and deeper visual/animation detailing still need work. 
- 141: reviewed shadow issue, radio randomization/crackle and pause/resume, raised hub and longer ramp; corresponding implementations exist in 142–144. Retain visual shadow verification as open if reproduced.
- Do not mark the 153 natural formations or gallery expansion runtime-verified until build checks and visual inspection complete.

### Field Test 154 follow-up

- v138 plant variety: six new biome companion species, replacing approximately one quarter of existing undergrowth placements deterministically. Core flora collection is 18, gallery 88. Runtime verification pending.
- v138 animal details and idle diversity: anatomical relief on 17 newer species, 20 authored idle profiles. Not a complete bespoke animation library; more enemy variety and animation work remains open.
- Windows 153 build and native smoke checks passed. Web 153 was still running during patch preparation. Continue reviewing the next marked v141+ reports, retaining unresolved v138 model work.

### Field Test 155 follow-up

- v138 enemy variety: six ordinary Remnant morphologies (three new sculpted designs), independently authored idle poses for the new forms, world integration and gallery expansion to 91. More bespoke animations and any requested enemy count beyond these six remain open.
- Windows 154 published; Web 153 passed the formerly failing polishing test and progressed to the racetrack integration test. Its fixture expected mounting while standing inside the docked carriage, contrary to the report addressed in 149. The 155 test explicitly checks that restriction as well as successful mounting outside on the actual pit apron. Runtime confirmation pending.
- Remaining older visual and animation work and v141+ report reconciliation remain open. Continue chronologically; do not mark a report verified solely on a commit.

### Field Test 156 follow-up

- Reopened marked v141–144 reports in chronological order. v141 carrier collision, queue clearing, ramp extension, swivel visual design, radio and density have later implementations in 142–154; test/ignore note skipped. Mirror smoothness and unexplained texture/shadow issues remain visual rechecks. v142 infrastructure floor exists (147/153), textured relief exists (148), and detailed site miniatures are now implemented in 156. v143 report unmark, audio, binoculars, target/backboard and training corridor changes, centered view, pod, volume sliders, track ceiling, lift, local clip review and wear toggle have later implementations in 145–148. v144 repeat request for less text-heavy hub/training rooms and commander visual differentiation addressed in 156. Further model visual checks, display geometry, mirror smoothness and later reports remain open.
- Windows 155 build succeeded. Web 154 still had the old elevator-mount test; Web 155 running during this patch. No runtime verification claimed for 156.

### Field Test 157 follow-up

- Reviewed v145–146 marked reports: pause in Workshops, dense planting, charging pod and textured miniature relief have later implementations (148–156). v145 clipping screenshot showed the Atrium ceiling; v148 trimmed the reported brace ends. Remaining visual rechecks: carrier coverage and clipping, reported lighting/shadows, streetlight collision, coolant iridescence and mirror cadence. Do not mark them runtime-verified.
- v146 cleaning towel exhibit, brush/cloth motion and disconnected-looking grip are addressed in 157. Cloth is a damped cosmetic contact simulation, not a general collision cloth solver. v145 repeated sharp mirror reflections addressed with an enhanced desktop filter; actual perceived smoothness remains unverified.
- v147 requests reviewed: larger patch batches, central ladder, 30 additional infrastructure models, doubled flora, individual enemy/fauna animations, binocular-only Workshop presentation, museum layout, more 3D floor materials. Retain incomplete requests; 153–155 are partial progress on model variety, not fulfillment of the larger requested counts.
- Windows 156 published. Web 155 failed two legacy first-person assertions (mesh count and gait lift on hidden bones); 157 adds actual imported-rig checks and speed-linked animation timing. Web 156 was still running when checked. No 157 runtime success claimed.

### Field Test 158 — urgent delivery reliability

Inbox synthetic receipt, duplicate, permissions and readback verification passed. User reports local backlog; local PC unavailable for inspecting actual HTTP errors. Added drain-only mode, individual receipt retry and live diagnostics without deleting or rerouting existing clips. Actual local recovery remains unverified. Resume oldest-first v147 audit after delivery issue.

### Field Test 159 — remaining queue recovery

User confirms queue decreased from 14 to 6 after 158. Live inbox accepts reports and synthetic receipt checks pass; PC bridge unavailable, so exact remaining failure causes cannot be inspected. Added live list refresh, individual delivery status, receipt-confirmed local removal retries, and local byte-exact recovery archive. No claim that six clips have been delivered; request archive/status if still stuck.

### Field Test 160 — recovered archive and delivery hypothesis

15 archived files, all checksums match; seven marked notes, five HTTP 400 statuses. Rejected lengths: 188, 223, 188, 161, 212. 29 sampled accepted marked notes had 4–146 characters. 205-character v157 note was waiting, not a proven rejection. Likely mismatch with 480-character client limit; exact server schema unavailable. New paired editor limit 160; local-only limit unchanged. Existing files untouched, per-clip diagnostic flags suspected note length. No claim the old clips were uploaded.

Recovered radio, hub-polisher default gear, ongoing polishing and start/stop requests implemented in 160. Update request addressed with explicit install-and-reopen and pre-relaunch save, not hot-swapping a running executable. Hub/exterior visual lighting transition remains open; remaining recovered presentation requests and v147+ inbox audit remain outstanding. No raw reports or pairing data committed. Windows 159 passed; Web 159 was running before this commit. Runtime verification pending.

### Continued report audit — flora and wildlife

- v138/v147: all 20 wildlife species now have individually authored resting gestures in addition to the existing gait system. This is partial animation work, not a complete custom action library. Added a live preview motion regression.
- v138/v141/v145/v147: added six independently sculpted understory species, increasing the original twelve-species flora catalog to twenty-four. Gallery now has 98 displays. Existing placement caps, collision, and original baked IDs are preserved. Added mesh uniqueness, regional distribution, and exhibit-count checks. Build/runtime verification pending.
- v141/v142/v145/v146: reviewed archived lighting, floor patches, mirror and carrier screenshots. Keep open until reproduced in the current renderer; no speculative fix or false closure.

- Build follow-up: the 500-character local report regression passed on Web. The next failure was `MeshLibrary.has_item()` (nonexistent API), aborting the Model Workshop's initialization. Switched to membership in `get_item_list()` and added complete display metadata checks. Await both build results.

- v147 central-ladder request: added a second, near-rotunda access shaft to the infrastructure mezzanine with guarded edges, retained the original far ladder, extended the upper corridor, and added climb/descent and deck continuity checks. Runtime confirmation pending.

- v147: added a separate collection of thirty original architectural scale models (shelters, bridges, civic structures, transit and industrial landmarks). 52 infrastructure exhibits and 128 total gallery entries. Existing catalog IDs preserved; these are museum models only, not arbitrary placements in the campaign. Added geometry-budget/uniqueness checks and extended upper-floor inspections. Runtime verification pending.

- v147/v148 repeated material-relief request: expanded the true-bevel workshop collection from eight to seventeen surfaces, including ceramic, porcelain, celadon enamel, two timber finishes, and ribbed rubber. Shared indexed geometry and flat contact planes remain, with finish-specific roughness. Existing material IDs and catalog size are unchanged. Added per-face geometry and contact checks. Runtime confirmation pending.

- v147/v151 binocular-only Workshops: both rooms now independently suppress ordinary held equipment even when inspection zoom is off. Added a lowered binocular instrument, retained the existing raise/stow zoom, hide the prop during climbing/carrying and modal states, and restore normal presentation on exit. Added entry, zoom, stow and exit regressions. Visual hand fit and CI confirmation remain open.

- Web CI progressed past the previous MeshLibrary crash and failed the level walkway assertion after central access was added. Restricted the central ladder's lower approach to players deliberately walking north toward its rungs, without changing existing relay ladders. Added an explicit no-climb assertion and positional failure details. Runtime confirmation pending.

- Both builds failed parsing the binocular patch because the inferred carry-state expression referenced dynamically typed model-room internals. Added a typed polymorphic `is_carrying_specimen()` query on the base and model rooms, with explicit bool at its caller, and exercised the material-room default. CI confirmation pending.

- CI coverage audit: `workshop_infrastructure_floor` and `workshop_specimen_carry` existed but were omitted from the Web marked-report gate. Added both without removing other checks; extended carrying regression for the binocular visibility lifecycle. The prior export and material showcase jobs have passed; full traversal and browser release remain pending.

- v147 report `7abd7043`: the elevator floor now uses an independent self-lit finish that fades between teal by day and amber by night through the Atrium clock. Other cabin materials, collision and movement are unchanged. Added a day/midpoint/night and ceiling-isolation regression. Visual and runtime confirmation pending.
- Web gallery regression: corrected the bike plinth measurement to use the rotated specimen's local axes and check margin on both horizontal axes; retained the actual-size assertion. Runtime confirmation pending.

- v147 `b382b65c`: allow a held playtest marker to open its description editor in the elevator instead of auto-committing the short marker. Capture the explicitly marked frame while normal sampling is suspended; retain moving-car transport of paused passengers. Added a live ride/mark/resume regression to the existing wildlife pause suite. Runtime confirmation pending.

### Field Test 163 — exhibit collision and cloth presentation

- v156 museum collision: fixed specimens use bounded box collision within plinths regardless of detail streaming; removed specimens disable original collider. Carried/staged objects remain cosmetic. v157/v160 cloth: threefold width and depth and orientation-aware damped gravity sag in the visual shader, not a general-purpose cloth solver. Regressions exercise fixed display collision, pickup/return, dimensions, free sag and wall contact. Runtime verification pending.

### Field Test 165 — map readability and museum finishing

- v147 report `622663ef`: 0.8 m extra headroom on both levels, matching upper-deck and ladder rise. Existing model scale caps unchanged to avoid aisle obstruction.
- v156 report `b853317e`: remove the projecting colored plinth strips visible in the supplied screenshot, retain section signs and overhead light.
- v154 report `aae29a9a`: extend forward detail radius to 26 m (from 17 m), keeping the eight-model limit and one-load-per-update budget. Not a tenfold increase; measure performance and perceived swaps before raising further.
- v156 report `66eaf020`: draw true cached district outlines, site types, contrasting road outlines, cardinal ticks, distance rings, map scale and out-of-range pin direction; use existing circle clipping. No new terrain sampling or route computation. Regression updates pending CI.

### Field Test 166 — navigation, dashboard, elevator and audio

- v155 `205e6fb9`: fivefold beam height, existing camera far-plane/graphics options still limit visibility. No global render-distance increase.
- v155 `634dbebf`: actual measured speed drives digits and wheel cosmetics, with a separate extended analog scale. No vehicle physics changes.
- v147 `f46984f1`: dark seam and metallic edge trim on each face of the moving leaf; original safety collision retained. Dual-direction doors remain open as a separate request.
- v149 `9d343dc7`: explicit pause/resume of radio and background streams during report text entry. v151 `ebdc6ce8`: reduce outdoor bed by 4 dB, raise original score by 6 dB. Broader sound overhaul and wave-specific balance remain open. Added regression coverage; runtime verification pending.

### Field Test 167 — environmental variety

- v148/v153/v155 flora density and regional color requests: denser non-solid ground-cover grid and double its cap (420), varied clump dimensions and three blended vegetation tint families. Keep original collision layout and high-detail plant cap; the requested threefold increase in every vegetation type remains open pending performance tests. v155 fauna palette and v147/v152 idle animation requests: individual palettes for seventeen new species and independently phased idle breaks for all twenty. Distant baked fauna assets retain old pigments pending rebake. More extensive bespoke locomotion remains open. Added source-side regressions; CI pending.

### Field Test 168 — jukebox and museum palette continuity

- v151 report `3f0fb3d0`: add direct selection of existing installed radio catalogue from Options, Off control, defer playback while paused, retain one-stream budget and existing shuffle. It is a menu jukebox rather than a new physical hub cabinet. Runtime tests pending.
- v155 `f2c33f5c`: remap original baked fauna palette anchors to current species-specific palette on static gallery meshes. Preserve topology, silhouette, surface materials and metadata; colors are approximate because the original merged mesh has baked blended pigment. More bespoke art remains open.

### Field Test 169 — material workshop relief and navigation

- v138 `2b6788bc`: mark the existing continuous bypass aisles with floor inlays and bidirectional bank signs; retain directory teleports and physical sample positions. v138/v144/v147/v148 relief reports: add eight actual floor/wall relief faces (25 total) to the shared indexed mesh; new timber and roofing variations retain their established contact planes. Geometry remains bounded; not every world material has geometry relief, and this patch does not add new global material IDs. Runtime verification pending.

### Field Test 170 — CI repair

- Windows 168 exported and passed native smoke but did not publish: sand render inland unchanged check 12616/13320, below the existing 95% threshold. Freeze the environment motion clock in the texture-only A/B fixture rather than lower the threshold. This targets an identified uncontrolled render variable; CI must confirm whether it explains the failure.
- Web 164 stopped at gallery line 42. Its structural wall ray intersects new exhibit collision from 163; exclude only specimen RIDs from the structural ray, explicitly retain the real wall identity and location assertion. Separate carry tests still check exhibit collision. Await full regression results.

### Field Test 171 — soundscape and pod finish

- v147/v148 sound and western ambience/music reports: original two-phrase 32-second score, authored instrumental decay, additional ambient layers for each zone, silent incremental prewarm. No new third-party recordings. Audio quality and full overhaul remain open pending playtest. Freeze audio gain and synthesis during report descriptions. v151 pod appearance: additional cosmetic panel, indicator, canopy and backrest detailing, existing collision and rest sequence unchanged. Runtime verification pending.

### Field Test 172 — parked model mirror reports

- v147 `264ffe36`: parked hub and detailed museum bike models now use the existing rear-view shader with one shared 248x84 target, proximity-gated .55-second refresh, no reflected feedback, and scaled exhibit camera placement. The distant baked silhouette remains static. Existing riding reflection algorithm unchanged; visual appearance and performance await verification. Added hub and gallery tests without adding gameplay systems to the display.

### Field Test 173 — Web regression repair

- Web 168 failed in tests/meridian_racetrack.gd:233 because `panel` was already declared in the same function. Use a distinct leaf variable, name inside/outside seam nodes separately to avoid automatic names, and check both physical face placements. No test gate or collision seal removed. Runtime verification pending.

### Field Test 174 — reward display lighting

- Archived v148 `98aa6140`, `e88ceb72`: white emissive border/row lighting in the two displays; projecting decorative middle shelf replaced by narrow light. No structural collision change. v160 `63e38525`: translucent gray reward-module outlines, size and pose matched, separately gated by unlock state and restored on reset. Original module geometry unchanged. Regression coverage added; visual verification pending.

### Field Test 175 — release queue retention

- GitHub confirmed Windows 171 run 47552055155 was cancelled before jobs started. The workflow used the default single-pending-slot concurrency policy despite cancel-in-progress being false. Set documented `queue: max` for Windows, preserve the same group and serial release guard. Do not restore or relabel skipped builds as latest; never bypass CI. Windows 174 had already been assigned build/render jobs before this commit. Web retains its coalescing queue because deploying obsolete web snapshots is unnecessary. Queue behavior requires confirmation across later legitimate patches.

### Field Test 176 — wildlife locomotion variation

- v138/v147/v148/v155 fauna animation requests: add authored visual movement profiles for all 17 newer species in addition to their existing independent idle gestures. Original three profiles retain their baseline gait. No new action animations, movement or collision changes. Full bespoke animation request remains partial. Add roster tests for uniqueness and bounded pose parameters; CI pending.

### Field Test 177 — newly incoming reports

- New v170 `f83484472fb1e4ec53c7236e80826c40`: replace the options jukebox with a physical Atrium cabinet, proximity interaction, all recordings and original ambience/score choices. Selection uses a dedicated panel opened from the cabinet; audio is heard on return to gameplay. v170 `ff2764af0c0aed54c8dca35712c74217`: move overhead lights to the floor and brighten day/night floor finish. Both source changes have regression updates, pending CI and visual validation. Other recent cosmetic reports remain queued: polishing arm mismatch, light intersection, sign text fitting and damage-feedback color. Scan recent marked inbox entries each pass as well as the archived backlog.

### Field Test 178 — physical text fitting

- New v170 `0f121b1a16c797196a686e0456cc7278`: inspected original screenshot, rear elevator plaque overflow. Add shared font-aware fitting and apply to bounded Atrium, Skyway and material gallery signage (80 specimen name/family pairs). Wider world audit remains open. New v173 `4ef8f07b7fc698f95cbf0bdbd6e55408` blue Atrium lighting and v170 `6ed1fb34d90f2fb5654cafc76ce1c5bc` intersecting ramp light inspected but not yet diagnosed. v170 polishing arms remains open. Runtime verification pending.

### Field Test 179 — consolidated visual and regression batch

- Web 174 passed the elevator gate and failed the marked gallery check at commander_0 scale comparison. Refresh stale library previews for commander, remnant, bike and cloth against live authored geometry; preserve display policy and cache. Add dimensions to failure output. Related gallery scale/commander differentiation requests remain open for visual verification.
- v153 `60a22a75` and new v170 `20e0180f96029606ab62bd908070e02f`: use the imported Marshal contact armor during polishing where available. Existing glove contacts and fallback remain.
- v152 `8aebc227`: smoother round tire meshes, zinc-colored spokes and darker rims. Carbon-colored rim finish is a material color, not yet woven carbon-fiber texture. v170 `0f121b1a16c797196a686e0456cc7278`: fit wing and plinth labels plus two Atrium plaques. v170 `6ed1fb34d90f2fb5654cafc76ce1c5bc`: separate intersecting window and ramp lamp ends; screenshot-specific reproduction remains open. Repair jukebox menu and ambience lifecycle on restart. No changes to weapons, encounter strength, or physical driving controls. v174 static furniture lighting adds one batch; retain a nine-surface ceiling. Runtime verification pending.

### Field Test 180 — visual transitions and fixed-color fixtures

- v173 `4ef8f07b7fc698f95cbf0bdbd6e55408`: screenshot shows pod glass still blue. Synchronize its original translucent tint and common indicator lights to the clock, plus remaining fixed-color elevator side/landing and ramp-foot signals. Maintain neutral reward displays. Exact screenshot recreation pending.
- v173 `5f0df9bac5b505c032653867ef389139` / v148 `61e98068`: add short cosmetic entry and exit offsets with original rest pose and immediate controller transition. Not a bespoke articulated rider swing-leg animation; report remains partial. v152 `8aebc227` / `6e1791c4`: actual procedural woven carbon rim finish and zinc brake hardware. Extend physical bank sign fitting and prevent jukebox use across conflicting modal states. Tests added; CI pending.

### Field Test 181 — placement and audio follow-up

- Web 178 failed parsing tests/meridian_racetrack.gd:255. Use the typed SignFit preload and explicit Vector2. Keep regression gate and actual dimensions assertion. Explicit ArrayMesh source cast in palette rebake.
- v148/v151 pickup/placement reports: prevent staging across walls or into another physical display, reject vertical view, fit held large specimen to display-scale dimensions, give explicit feedback when no clear surface. Staging remains temporary and single-specimen; no new collision on staged models. v151/v170 jukebox: repair same-zone selection after score-only playback, skip unnecessary bed start. v151 `ebdc6ce8` reduce low-frequency wind/gust components, no change to original score level; exact wave-mix preference remains open. Parked display mirror graphics Off respected directly. All tests pending CI.

### Field Test 182 — material and distant navigation follow-up

- v147/v148 material-relief requests: ten additional faces, six distinct existing catalog finishes. Cinder block uses larger masonry units, enamel uses a metallic finish class, slab and timber patterns retain bevels below the original contact planes. Terrazzo floor only and charred timber wall only. Thirty-five total faces; expanded indexed geometry budget explicitly checked.
- v154 `aae29a9a`: extend forward detail selection to 39 m, retain focus threshold and eight-model cap. Not the requested tenfold general rendering distance. v155 `205e6fb9`: widen far beam core and indicate out-of-clip pin via existing navigation title. Actual world-space beam still respects camera far plane. Wider range report remains partial. Runtime confirmation pending.

### Field Test 183 — incoming visual reports

- v181 `cf9f6cbc6bc7b4fa7bfb6a71b073a80b`: screenshot of Emberback underside. Five ventral rib plates and ten small bilateral accents in original body mesh. Rebuild the associated low-detail museum preview. Runtime/visual verification pending.
- v181 `4744c326067ce0e37407e11197d116fc`: normalize the museum dummy to the player's 1.82 m standing reference; update distant geometry and display caption. No changes to campaign actors.
- v181 `3f090ed82ad9fbb868b828fe53fc6bdd`: fictional compact unfolding presentation with original controller and camera, not a separate thrown deployment pad. Partial interpretation of report. Two further incoming v181 display requests retrieved (`a6ab99af`, `cc462091`); remain unresolved. No changes to weapon parts or functionality.

### Field Test 184 — racetrack regression and presentation follow-up

- Web v181 failed the racetrack integration immediate-visibility assertion. Keep immediate controller exit and require artwork to hide and reset within 24 physics frames; no disabled assertions or bypass.
- v181 `4a401839377c52b48efea92b3bec6f4f` / older rider continuity reports: player camera samples earlier than parent presentation, add padded neckline and moderate extreme tuck. Visual capture at reported speed remains pending.
- v181 `1830a4c0889ec5e0b57d6a5cd486a7d1`: more acoustic-inspired original score timbres and arrangement. Actual recorded instruments not supplied; report remains partial. Score-only mode no longer starts an already queued ambient bake on completion. Add edge checks. v182 wall mirror report remains open pending accurate location and reflection implementation. All new regression checks pending CI.

### Field Test 185 — archived partial-report batch

- v141 `113229a5`, v145 `5135db21`, v148 `199e56c7` / `8a810104`, v155 `2438db34`: expand supplemental non-solid cover and separately seeded solid canopy, preserving previous placements. Higher caps are not proof of threefold actual population or full performance parity. Runtime density and frame-time verification remain open.
- v154 `aae29a9a`, v144 `0ea2eb9d`, v138 `ef523022`: extend forward selection to 170 m with a focused distant slot, eight-model cap and near-shell priority retained. All exhibits remain visible as proxies when not selected. Not simultaneous full-resolution rendering of every specimen; visual/runtime confirmation pending.
- v127 `ff64cc09`: align local notes with 1000-word/16 KiB default and dynamic paired limits; show counters and reject rather than truncate over-limit text. Existing queued data untouched. Runtime verification pending.

### Field Test 186 — perimeter scenery

- v182 `5ff87a583c26f12cc6f691cfcf83c1ca`: exposed blue horizon screenshot without reliable coordinates. Add eastern and southern visual cliff aprons at detailed boundary tiles. Six depth bands extend 1050 m past the original rim; no collider or change to playable boundary, western sea or northern cliff. Exact screenshot reproduction and distant unloaded terrain remain open. Rebased on independently updated v185 without replacing its flora or exhibit changes. Regression execution pending.

### Field Test 187 — swimming and verdant sky

- v182 `8bb963d6f0b211aa4c546117034cc7f2`: add a green planet in a fixed opposite sky sector; screenshot does not establish exact bearing. Keep the existing worlds and cloud layering. Test visible difference with the planet disabled.
- v182 `1dc35cc854ffb0f22ef68bfed14cb449`: add cosmetic swimming strokes that appear only during surface swim and hide ashore. Existing gear visibility and combat behavior untouched; report remains partial. v182 `168a87c8fe5beb7eed1bbcb903938488`: screenshot alone insufficient to determine event; needs timeline reproduction. Other new reports remain open. Web v183 failed an old dismount assertion, already replaced in v184; current CI pending. No independent combat changes.

### Field Test 188 — Museum detail budget

- User requested 40 detailed models and 400 m range, replacing eight/170 m for archived v154 `aae29a9a`. Museum camera clips at 450 m; retain same-floor eligibility, near priority and bounded build work. Actual frame-time and visual verification pending.

### Field Test 189 — water motion and rider presentation

- v182 `d7567a8f`, `8fda85dae`: broad low-frequency swell, softened fine-wave harmonics, wider contact envelope and rounded highlight, 60 Hz wake clock. Original shared shader field and six-slot capacity preserved. Visual tests pending.
- v184 `8059382a`: earlier collar and process order changes did not resolve the report. Direct horizontal eye alignment avoids independently sampled feet/eye mismatch, while vertical pose retains the terrain reference. v184 `2cfa287ad`: smooth cosmetic chassis banking only; steering remains unchanged and report partial. No claim of full high-speed reproduction. Rebased without replacing concurrent v188 museum changes. CI pending.

### Field Test 190 — attachment geometry and hub presentation

- v184 `f752db3543599835c491a9810c3de86e`: embed Emberback ventral armor and limb roots; thicken Glasshorn shoulder roots, move Lumawing rear-wing pivot inward, embed new-species leg roots and wing pivots, reposition eye details especially on headless forms. Preserve triangle counts and physical behavior. Refresh original three museum previews; newer static library remains stale geometrically (palette refresh unchanged). Added wing-pivot regression. Screenshot reproduction and all pose validation pending.
- v184 `05c8fe7dd972432d6dd919ca14d6a594`: screenshot points at floor without reliable coordinates. Add noninteractive detailing to existing survey table, retaining furniture batch and footprint. Specific requested area unresolved. v184 `18fd93e2edfaa637b01d3fbe4d1109f7`: identify tutorial/practice rooms as Meridian subareas in HUD; room state and practice mechanics unchanged. Report partial if intended to change functional hub classification. v184 `556f23ba3664e6239438986e3d3a00e1` remains open. CI pending.

### Field Test 191 — camera, material relief and audio balance

- v154 `aae29a9a`: user-requested Museum camera clip of 1,000 m; existing 400 m selection radius and forty-model budget unchanged.
- v138 `69ba1c5d`, v144 `014660f6`, v147 `1ac84f8a`, v148 `e782b804`: expand to 47 relief faces with six additional catalog finishes on both floor and wall, including distinct metallic treatment. This is not conversion of every campaign-world surface; retain remaining scope and runtime checks.
- v151 `ebdc6ce8`: attenuate outdoor weather synthesis by approximately 3.6 dB and raise the original score by 3 dB. No separate shoreline recording was identified; exact wave balance and perceived loudness need playtesting. No automatic report closure.

### Field Test 192 — radio feedback and cloth contact

- v184 `2baec533f3738fb996582ff572f6d092`: manual radio toggle plays distinct local chimes, same Master-routed speaker bus, lazy allocation. Game suspension and jukebox selection remain silent. Regression checks preserve playhead and track bag.
- v184 `66e85c8f72bd73e4e06a3ff858b5dfa8`: .16 m maximum gravity displacement, fixed grip footprint, pressure-dependent supported area and asymmetric drape. Cosmetic deformation only; full contact solver and spray replacement remain open. Tests inspect orientation-dependent sag and pressure.
- Web v186 Atlas fixture failure: synchronize rendered camera samples before distance assertions using normal relocate/reset. No relaxed assertions. Concurrent v191 changes preserved. Other new display reports pending; CI pending.

### Field Test 193 — planetary detail and torso continuity

- v187 `e3ae21c27cce0aca85951f88923a4937`, `212dc1fec2ed1afcc01688009a665ed3`: layered green terrain, coastlines, snow, atmosphere/cloud shadow; additional ringed giant jets/cyclone/ice lanes and satellite craters. Existing positions, atlas and IBL scheduling preserved. New green optical detail comparison.
- v187 `65b9b4226de421aeb92976891f396e21`: visible first-person torso with authored contact chest and procedural garment fallback. Actual rendered armor center checked on downward glance. Potential overlap with lower import must be checked visually.
- v187 `d8abf62ab2fbac51788bff08b99c40a6`, `01a53f12375736f791a31f44de112bb4`: bounded padded neckline insert follows rendered eye below camera, overlaps existing collar, and hides outside mounted player art. Does not change player physics or camera. High-speed/angle reproduction pending. Audio report `0feb8b1d1e2ca1a851d2e9682894e50b` remains open: another synthetic arrangement is not equivalent to recorded instruments. Remaining reports unresolved. CI pending.

### Field Test 194 — wildlife preview continuity and full report notes

- v138 `04201771`, `3dfd9111`, v155 `f2c33f5c` and v184 `f752db354`: replace the stale newer-species distant meshes with bounded bakes of current authored geometry and colors, using the existing cache and fallback. The 20-species roster and gameplay unchanged. This advances detailed wildlife presentation, not a claim that every requested animation is complete.
- v143 `b4fa57c7` / v127 `ff64cc09`: queued preview now displays complete notes at the expanded inbox limit. Existing ownership and payload limits remain enforced; read-only UI change. Added long-description regression. CI and visual/performance verification pending.

### Field Test 195 — supplemental flora and sign fitting

- v167 `013a988576890fec8dee909e13464d12`: closed thin radial leaf meshes for the six supplemental ground-cover variants, unchanged placement/collision and explicit 24-triangle budget. Actual perceived detail and dense-world performance remain open.
- v170 `0f121b1a16c797196a686e0456cc7278`: extend font-aware fit to eleven frontier sign placements and district frontage labels. Remaining world signs and visual reproduction remain open. Added flora volume/budget and physical-caption fit regressions; CI pending.

### Field Test 196 — material museum and terrain table

- v188 `e9306ee2da14b0f1d3a5caaf5c6414b8`: 73x73 live terrain survey, thinner route inlay and cardinal table labels. v188 `acdfcbb30857641d55589ab84488f347`: read existing defeated-commander IDs to show red symbolic completion markers on miniature towers. Map startup timing and visual accuracy still need runtime review.
- v190 `3cb9ab026c0080353583afceec423517`: eight additional geometric relief faces (55 total). v191 `c2135bab7c949477d7d4a6fa04f8a839`: larger specimen labels and two-way numbered bank directory signs plus cross-aisle guides. No navigation or collision changes. Remaining outdated model report and wall-panel gap require specific visual reproduction. CI pending.

### Field Test 197 — plant exhibit refresh and Atrium seams

- v190 `23d9713197184e569e9bd9ea3bc15ff6`: report timeline identifies Ribbonwood Groves; screenshot shows an older simplified silhouette. Refresh all twelve original canopy/understory proxies from the current live plant factory, preserve independent secondary plant meshes, and synchronize the private in-memory library with successful refreshed meshes. Existing cache, fallbacks and scale policy retained.
- v188 `f3fbefe88a16e6902edba783483a21f4`: inspected marked frame and recorded Atrium position. Stacked horizontal window rails leave a measured .06 m gap in source; increase rail thickness from .67 to .76 m to give .03 m overlap without changing the glass panes or door openings. Add actual collision seam rays and current-geometry proxy tests. Exact screenshot reproduction and CI pending.

### Field Test 198 — reference-driven cleaning cloth drape

- User supplied a hand-held microfiber cloth reference: gathered fabric near the fingers with long hanging folds below. Live cloth now uses a gravity-aligned gathered shape and flared skirt, improved fold lighting and weave, preserving the yellow color, pinned hand footprint and horizontal contact. This is procedural deformation, not a general cloth collision solver. Screenshot comparison and runtime verification pending.

### Field Test 199 — wildlife CI repair and green planet depth

- Web v193 failed `tests/basin_fauna_actor.gd`: ventral abdomen has individually sculpted plate and rib geometry. Following v190 the ridges were recessed too far for the original assertion. Extend lower contours while preserving embedded upper edges, loft count and movement hull. Keep the old assertion intact; CI pending.
- v193 `437b0793f489f4ea87ad285c5d4e87a0`: inspected marked binocular screenshot. Add light-direction terrain relief, distinct ocean specular highlights, stronger offset cloud shadows, separately lit clouds and shaded atmospheric limb; no new IBL passes or planetary positioning changes. Existing optical detail/sky-isolation checks retained. Visual review pending. Preserve concurrent v198 cloth update.

### Field Test 200 — global sign fitting continuation

- v170 `0f121b1a16c797196a686e0456cc7278` and v191 `c2135bab7c949477d7d4a6fa04f8a839`: extend measured sign fitting to 19 additional authored call sites across practice-room boards, return connectors, Atrium portals, upper infrastructure directions and Museum headings. Use actual glyph extent for distance fading. Add physical label bounds regressions without changing movement or geometry.
- Web v197 failed the same earlier fauna assertion as v193. v199's source correction independently calculates 103 distinct qualifying ring vertices for its ventral plate lofts alone, versus 53 before, exceeding the 81 threshold. This is a numeric check, not a Godot test; await latest CI.

### Field Test 201 — additional geometric material surfaces

- v138 `69ba1c5d`, v144 `014660f6`, v147 `1ac84f8a`, v148 `e782b804`, v190 `3cb9ab026c0080353583afceec423517`: add ten geometric relief faces (65 total) for layered rock, quartz-veined stone, verdigris copper, patinated bronze and hammered nickel. Distinct course spacing, corner clipping and material-specific pigments within existing indexed mesh. Maintain all 160 contact surfaces and original hard geometry budget. Runtime confirmation pending; these are Museum specimens, not a conversion of all campaign surfaces.

### Field Test 202 — spray and Museum access

- v184 `66e85c8f72bd73e4e06a3ff858b5dfa8`: live brush replaced by cosmetic spray bottle and mist; cloth retains existing deformation. Full runtime verification pending.
- v165 `d1c0aa02c58ba88427e85df9d6d230be`: add two physical access points in Atrium, interact to load museum and return to original hub position. Museum rooms remain isolated loaded interiors, not a seamless attached wing. Menu shortcuts preserved. Mirrors and broader display reports remain open.

### Field Test 203 — infrastructure test precision and map legend

- Web v199 passed the former fauna regression and full 128-model gallery test (5,329 terrain vertices, 4,047 route segments), then failed the headroom test. The geometry specifies 6.3 m both floors; binary subtraction 12.9−6.6 is slightly below 6.3. Use approximate equality to the same required dimension and add physical upward ray checks with 5 mm measurement tolerance. No geometry or movement changes.
- v188 map model/completed marker reports `e9306ee2da14b0f1d3a5caaf5c6414b8` and `acdfcbb30857641d55589ab84488f347`: add five color-linked miniature legend captions on the near rim, using shared category colors and font fitting. Preserve concurrent v202 spray/portal changes. Runtime tests pending.

### Field Test 204 — Atrium wall mirrors and Museum wayfinding

- v182 `1400e72f` and v148 `66af529f`: original screenshots and coordinates inspected. First 4.8 x 2.4 m reflective panel positioned near the east window bay indicated by v182; second symmetric east-bay panel is an inferred location, not verified against v148. Shared viewport renders only the nearest eligible panel, with a mirrored-eye off-axis frustum and no recursive glass. Visual/geometry verification pending; mirror-material catalog request remains open.
- v165 `d1c0aa02`: correct physical portal sign orientation and add a return marker inside each Museum for hub visits. Seamless connected rooms remain open.

### Field Test 205 — material-specific relief grain

- v190 `3cb9ab026c0080353583afceec423517` and archived material requests: assign distinct original continuous atlas grain to ten of the existing relief finishes, on 20 floor/wall faces. Keep geometric joints and neutral grout, one shared indexed surface, same relief face count and existing contact planes. Added UV slot and per-face checks; visual/CI validation pending.
- Web v201 logs confirm 65 geometric faces and the 128-model gallery passed before the old headroom assertion. v203 is retained in concurrent v204, whose Windows build published successfully.

### Field Test 207 — mirror cadence, report editor and spray presentation

- v204 `a44ed1ef8ed42a756fa1068d3000e71f`, `d9dcda0e3feb252486376fba215b5d48`, `2a8feb0a18ca7eee7616031d6f133ff9`: increase wall mirror range to 42 m, near desktop cadence to 60 Hz and resolution up to 1536×768. Keep one lazy viewport, 30 Hz far/web cadence, Off setting and editor-visible wall capture. Performance and visual review pending. Full player rig reflection `4a1bf6d600c2d6477460457418b54ff9` remains open.
- v202 `331e75dbc5ddaea0ac6975af0f0b4d48`: softer billboard mist and cosmetic bottle details. No cleaning-contact changes. v202 seamless Museum connection `5e08c9229e0fa00f6fa369e2f46abaa2` remains open. Two marked reports have no written descriptions. Preserve concurrent v206.

- v204 `b5bd9f527210fe447ae4df29a9956529`: marked frame shows upper rider shell obscuring view; prior lateral anchor regression does not cover this. Measure transformed chest and collar mesh bounds and lower only the visual spine by up to .26 m to retain .14 m eye clearance. Refit sleeves after the correction; no controller, camera or collision changes. Extended existing anchor test with vertical bounds and banked pose. Exact in-game reproduction and performance pending.

### Field Test 208 — relay map and celestial detail

- v204 `968f7e91d8832fc7ff5e2c735f3daf5c`: tall red locked/blue unlocked relay pillars at actual tower coordinates, shared legend, two bounded batches and read-only state. Added regression coverage for both states.
- v204 `6cf49c60def2ec3ba9c7f27aab9956d0`, `a85453befea56815211b066fada33fa0`, `4b1b593e769dafdfc7e8be6ea6d007b6`: add green river valleys, red canyons/plateaus, ringed rocky continents and water plus optics-resolved ice/rock flecks. Shader-only appearance, not physical debris simulation. CI pending.
- Web v204 failed suit_lookdown_clearance wrist alignment after passing Museum headroom. Not changed here. Radio easter egg `806bdb6b0f6994981ea751a1fced6d5f` remains open.

### Field Test 210 — visible sleeve contact regression and relay marker legibility

- Web v204 failed suit_lookdown_clearance because the imported rigid arm renderer intentionally folds the unused skin bones. The visible lower mesh's distal contact is local Y=1 by `marshal_contact_parts.gd`. Check that actual contact against the wrist with the original .004 m tolerance, additionally check the upper/lower elbow seam, and retain fallback checks and original stance/angle coverage. No gameplay changes. Godot verification pending.
- v204 `968f7e91d8832fc7ff5e2c735f3daf5c`: follow-up on v208 miniature relays; add modest color emission without new lights or draw calls, and verify actual position, height and color on each pillar. No campaign writes. Preserve concurrent v209 changes.

### Field Test 212 — individualized collectible displays

- v207 `7385f03ff378e3563e57439d62b7eeb7`: give the ten collectible display plaques unique silhouettes, finishes and abstract graphics, with matching locked outlines. Cosmetic exhibit only. Added profile and color uniqueness checks; runtime pending. Preserve concurrent v211 changes.
- v207 `423ee97b8ee36da4d7bb341c99cd96c5` and newer reflection reports remain open. No equipment behavior changes here.

- v207 `b1e6cf1212179e3df7d3a58e2b45603e`: wall mirrors exclude layer 20, and the ridden bike previously assigned its entire visual hierarchy to that same layer. Keep glass on 20, move ridden chassis and seated body to 18, exclude both from the bike rear capture and retain the wall mirror's glass exclusion. Added layer assertions. Does not yet render a separate helmet or solve all full-rig issues; `3dd26b41bba880d6e79b95cfddd6f92b` and rear capture style `ca2af83e1d1db11d46f8ce4e5c5ba558` remain open.

### Field Test 213 — map palette, irregular rings and reflection helmet

- v209 `030af0c0d0d232ef602c76dc0bf685ca`: locked miniature tower color changed from red to gray, blue unchanged. Existing shared legend and regression extended.
- v211 `970ec25a4e9a4552884c06102893beaa`: add uneven ring-plane density, irregular radial lanes, varied ice tint and localized debris clusters; optics fade retained and no physical geometry simulation. Visual confirmation pending.
- v207 `3dd26b41bba880d6e79b95cfddd6f92b`: add reflection-only on-foot helmet from existing procedural meshes, synchronized to chest pose. Dedicated layer excluded from primary camera, included in wall mirror. Hide alongside body on alternate action/preview states. Partial fix; full imported rig and mounted helmet remain open. No gameplay changes.

- Windows v212 smoke failed with TypedArray validation errors for SpotLight3D and Label3D during reflection-layer traversal. Only query the typed glass list after confirming the branch is MeshInstance3D; add non-mesh layer coverage without weakening startup error detection. Compilation/actual Windows boot pending.

### Field Test 214 — mounted reflection helmet

- v207 `b1e6cf1212179e3df7d3a58e2b45603e` and `3dd26b41bba880d6e79b95cfddd6f92b`: reuse the on-foot helmet's mesh and material resources for a seated reflection-only head tracking the rendered eye and look yaw, preserving controller and primary camera. Exclude the new helmet from the bike's rear capture, hide on dismount, retain correct layer on traversal. Added replay checks. Exact visual review and full imported-model reflection remain pending.

- Web v210 failed the waypoint pillar position/height assertion. The test read back a MultiMesh transform in a headless run. Preserve the actual submitted pose array for the CPU assertion and compare it with GPU readback on display runs. Retain .0001 position tolerance, tighten height check to the authored dimension, and add failure transform diagnostics. Dummy-renderer explanation is a hypothesis until the next test passes.

### Field Test 216 — report editor pose retention

- v211 `318d8d67bb1ad1851a74ed9f2adcc665`: preserve the existing body pose while input is disabled for the report editor. Clear freeze after valid save/cancel/keep/menu exits; no physics or gameplay changes. Tests pending. Weather report `7cfd16778eead90bae0d70a2b6362484` remains open.

### Field Test 217 — outdoor weather

- v211 `7cfd16778eead90bae0d70a2b6362484`: first weather pass adds clear intervals and two natural shower windows per Basin day; shared radio/jukebox audible title triggers visual rain outside. Bounded one-batch shader streaks, reduced web budget, no collision, audio asset, save or gameplay edits. Test weather state and indoor/report-editor gating; actual screenshot and shader/CI pending. No wet surfaces or rain audio yet.

- Web v213 build log 145820530024 reached `CRACKSHOT EARNED SUPER PASS`, then failed at the workflow grep because the explicit success-marker alternation omitted `EARNED SUPER`. Add exactly the missing alternative; do not skip or change the test. Next full web run pending.

### Field Test 218 — banked neckline continuity

- v215 `fe14e294b2042757128eb15ef28d919c`: marked frame shows a gap at the seated neckline while tilted. Replace the old .24 m connector cap with exact collar-to-helmet fitting plus .026 m overlap at each endpoint. Verify actual world-space endpoint continuity across the replay and four bank poses. No movement or view changes. Exact visual/runtime validation pending.

### Field Test 219 — weather continuity and renderer verification

- Follow-up to `7cfd16778eead90bae0d70a2b6362484`: use stable world-aligned wrap for rain centers rather than shifting the entire pattern on camera-grid recenter. Quantize speeds to continuous 1200 s clock wrap, fade volume edges, add fixed-camera visible/moving/frozen/indoor pixel checks to Windows and web render CI. Runtime pending. No wet surfaces/audio yet.

### Field Test 221 — authored reflection head and drape

- v215 `e815e1415fbe42ccfd18a23ab57dabf0`: use actual head/neck bone-weighted triangles from Bronze Marshal and add cloth-weighted drape on the reflection-only layer. Cache immutable geometry; leave first-person body, camera and gameplay unchanged. Seated copy shares the head; full cloth deformation and exact alignment remain subject to visual review. Added region, pose and visibility regression assertions. Runtime pending. Preserve concurrent v220.

- Web v218 `47568422349` failed the flat-slide entry-burst assertion at 25 physics ticks. The existing 1.5 m/s entry increment and 6.2 m/s² flat brake imply an above-sprint interval of about 14.5 ticks at 60 Hz. Assert the burst at six ticks, then assert decay below sprint at 25 ticks, keeping coast and slope tests. No gameplay changes. Runtime confirmation pending.
- v215 `7cb3ed2f45fe68bceff2ad8fc5644436` repeats the approved reflection model request addressed by the prepared imported head/drape patch.

### Field Test 222 — original rainfall ambience

- Follow-up to `7cfd16778eead90bae0d70a2b6362484`: add one SFX voice with a deterministic 3-second filtered-noise and droplet bed, generated in bounded 4096-sample slices. Crossfade loop boundary, scale by actual rain intensity, attenuate 9 dB under the radio-triggered weather, pause for reports, stop indoors/clear, reuse stream after resuming rain. No existing recordings or music modified. Added sound state and resource assertions. Actual audio and CI verification pending; wet surfaces remain open.

### Field Test 224 — wet terrain presentation

- Follow-up to `7cfd16778eead90bae0d70a2b6362484`: shared terrain wetness uniform, gradual accumulation and slower drying, world-space deposit/slope retention, darker porous material and increased specular response. Preserve moisture during report editing and indoor transitions. Real terrain dry/wet render comparison and weather state checks added. No road, indoor, collision or movement changes. CI pending. Rebased without overwriting the v223 frontier and miniature changes.

### Field Test 226 — Windows release queue reliability

- Windows publication: distinct commits finish validation independently. Every fully validated, unique version may publish even when superseded on main. Older releases never replace Latest; same-version reruns require matching manifests. Update deltas use verified older versions only. Eight local unit tests passed; live workflow validation pending.
- Preserve concurrent v225 entrances and all existing test gates. v224 shader and native Windows tests passed, and the version was published. Museum walk-through work remains separate from release policy.

### Field Test 227 — shoreline rain isolation

- Isolate rainfall darkening and puddle sheen from submerged Basin sediment using the existing depth and lake mask, feathering the shoreline. Add paired underwater render evidence and reject missing or mismatched dry/wet captures explicitly. Preserve existing terrain textures, water optics and dry defaults. CI verification pending.
- Follow-up to `7cfd16778eead90bae0d70a2b6362484`. Existing v224 exposed-terrain render regression remains in place; the new test compares the actual northern Basin bed with and without rainfall. No report status changed pending validation.

### Field Test 228 — museum camera regression

- Repair the obsolete web camera regression: check the model museum's intentional 1,000 m clip and material museum's 200 m clip independently, across all four graphics presets. Preserve outdoor horizon budget and restore the selected outdoor clip on exit. No gameplay or camera implementation changes; CI pending.
- Web v224 failed two training_horizon assertions expecting the old 200 m model museum limit. The v191 increase was explicit in the backlog and remains in the model room. New checks cover both museums and all four settings, rather than removing the assertions. v227 Windows packaging and web material showcase passed; remaining jobs pending.

### Field Test 229 — volumetric ground-cover silhouettes

- Follow-up to `013a988576890fec8dee909e13464d12`. Differentiate six supplemental vegetation clump silhouettes with distinct leaf heights, widths, shoulder positions, thickness and asymmetry. Retain three closed leaves, 24 triangles, existing colors, placement and collision. Extend mesh regression to verify closed edges per leaf and unique silhouette bounds. Visual and CI verification pending.

### Field Test 230 — museum façade regression

- Correct the old south façade regression for the two intentional museum openings introduced in v225. Retain all 48 existing collision probes and explicitly test both new jambs and the overhead lintel around each opening. No geometry or navigation changes; runtime confirmation pending.
- Web v227 failed exactly eight legacy wall-solid checks at x ±8.00/±9.15 and y 9.70/11.00, inside the documented 2.68 m-wide and 3.18 m-high arches. Preserve all other wall checks and v225 physical walkthrough tests. No report status changed.

### Field Test 231 — wall mirror smoothing and stable selection

- Follow-up to `0c8a1c06436bd2101e161c8fc6304b2e`. Wall mirror presentation: high quality or enabled desktop edge smoothing uses 4× MSAA instead of fixed 2×; Web remains unchanged. Add 1.5 m panel-switch hysteresis with facing/range validity checks. Keep one viewport and existing near/far refresh rates. Add eleven policy assertions to Windows CI. Actual visual performance and runtime confirmation pending.

### Field Test 232 — additional floor relief

- Follow-up to `014660f6f4529f6f6c9a78a8c2f43f7b`. Add five more geometric floor specimens in the Material Museum: charred timber, fractured basalt, cracked iron clay, sheared sandstone and shale gravel. Vary cell dimensions, stagger, pigments and clipped corners; retain continuous atlas grain for four mineral finishes. Preserve all 160 contacts, one indexed relief draw and the existing geometry ceiling. Now 70 relief faces. Runtime verification pending.
- v229 Windows validation passed, but GitHub returned HTTP 403 on release creation after checksum/delta verification. Do not retry the access-denied operation or modify credentials; other independent work continues. Full campaign floor conversion remains open.

### Field Test 234 — museum exit wayfinding

- Correct museum exit wayfinding for both physical galleries. Hub arrivals now display the walk-through return route, while menu-launched visits retain their pause-menu instruction. Refit labels to their original areas and verify both hub return signs during the native walkthrough. No navigation or geometry changes; CI pending.
- v231 and v232 Windows releases published; both museum walkthrough directions passed in native Windows. Report `0b80fe4221a98ee073098c3f7ef001be` verified. Earlier v229/v230 publication failures remain historical exceptions. Preserve concurrent v233 changes.

### Field Test 236 — focused Windows regression gates

- Gate Windows packaging on the focused flora mesh and placement, material-room relief, and museum camera regressions, previously present in the longer web suite. Bound each run to 90 seconds, retain per-suite logs, require explicit pass markers and reject script/import errors. No publication permissions or application behavior changed. CI confirmation pending.
- v233 and v234 passed packaging, shader and native Windows gates and published. v234 actual walkthrough passed with context-aware signage. v184 hub report `05c8fe7dd972432d6dd919ca14d6a594` reviewed: marked frame shows open floor in Atrium; desired additional furnishing remains unspecified. Leave it open rather than invent resolution. Preserve concurrent v235.

### Field Test 237 — sign regression alignment

- Align the legacy pressure-link sign regression with the existing simplified labels: one each of TUTORIAL, RANGES and STEALTH, with ATRIUM on the return side. Retain the one-sided orientation, shared floor and draw-count assertions, and add this suite to the focused Windows checks. No scene behavior changed. CI pending.
- v236 Windows source regression gates passed: flora (18 tiles, all six biomes), material room (70 relief faces), and museum camera. v231 web failed four obsolete sign wording assertions after the deliberate shortening. Keep visual reports open pending visual inspection.

### Field Test 238 — survey desk details

- Add paired compact survey receivers to the existing Atrium desk: beveled housings, metallic faceplates, recessed-looking vents, status strips and brass trim. Reuse existing static furniture materials and collision footprint. Check both assemblies in baked geometry and retain clear adjacent walking space. Visual and CI verification pending.
- v229 vegetation geometry report `013a988576890fec8dee909e13464d12` marked implemented after v236 flora regression passed. v184 hub report remains open; the desk details are independent environmental polish, not a claimed fix for the unspecified area. v235/v236 publication returned HTTP 403 despite passing native validation; preserve existing access policy.

### Field Test 239 — miniature map texture continuity

- Follow-up to `154dbdbb362e688f44673f13af759b3b`. Improve the miniature survey map's real terrain textures: fade the province seam, blend shoreline material with inland material, and smoothly transition dry to damp sand. Reuse the live atlas IDs and explicit mip gradients; no extra scene or viewport. Verify all twelve province slots, both sand slots and the baked sediment mask against actual terrain on both map sizes. Runtime and visual validation pending.
- v237 Windows published; v237 pressure link, flora and material relief regressions passed. v238 packaging passed; native and shader tests pending at review. Keep the texture report open pending visual confirmation.

### Field Test 240 — volumetric Meridian meadow

- Follow-up to `113229a519298157f6489406fa512e1c`. Close the folded leaves of all five Meridian meadow plant varieties with shallow shaded undersides, including forked fans. Preserve original upper silhouettes, wind material, five species, scatter seed, clearance and tile cap. Bound each mesh to 56 triangles and validate closed edges and five distinct meshes in the focused flora regression. Runtime and visual verification pending.
- v238 Windows published; v239 packaging passed. Preserve all placement and density parameters; actual appearance remains pending.

### Field Test 241 — meadow compilation repair

- Repair the v240 import failure by explicitly typing the leaf underside pigment as Color. Strengthen the local meadow regression with exact per-species triangle counts (56, 48, 56, 40, 48) instead of only a maximum. Preserve all authored geometry and placement; CI pending.
- v239 Windows published. Both v240 Windows build and render jobs failed on GDScript inference of shade from an untyped constant array; no runtime result was obtained. Do not claim v240 passed. Older v236 web run has a separate gallery scale assertion failure, not changed here.

### Field Test 242 — nine additional mineral relief faces

- Extend the Material Museum with five distinct mineral floor reliefs (salt pan, scoria, verdigris pumice, emberglass aggregate, tar shale) and matching walls for the four existing fractured rock, cracked clay, sandstone and shale finishes. Nine additional faces, now 79, with existing geometry ceiling, 160 contacts and shared draw batches preserved by regression assertions. Runtime and visual verification pending.
- v241 Windows packaging, shader and native validation passed; publisher pending. v144/v147 museum floor reports `014660f6f4529f6f6c9a78a8c2f43f7b` and `1ac84f8a8df4825ac71246a737f61a18` marked implemented after the 70-face regression; retain visual recheck.

### Field Test 243 — emissive material classification repair

- Fix v242's material classification conflict: replace the proposed emberglass floor relief with snowy rock, retaining emberglass and lava in their dedicated emissive batches. Preserve nine new mineral relief faces (79 total), actual atlas grain, and all geometry checks; add explicit emissive exclusion assertions. Runtime validation pending.
- v241 release published. v242 failed three geometry assertions because the room intentionally renders emberglass in its hot batch rather than the ordinary masonry mesh. Keep original emission; the other eight added faces passed their individual checks. Do not claim v242 passed.

### Field Test 244 — cobble finish consistency

- Follow-up to `32101948d766328ecf9f918483b0a3c1`: archived marked image shows mismatched stone pattern on mossed floor/wall. Match dry and mossed cobble floors and walls using the same seeded beveled stone construction and near-equal stone scale. Mossed stone faces vary between natural rock and olive moss, with greener recessed joints; keep printed joint patterns out of the geometric faces. Two additional relief faces (81 total); preserve the existing geometry ceiling and contact bodies. Runtime and visual confirmation pending.
- v243 Material Museum regression passed with all 79 relief faces. Windows publication still pending at preparation.

### Field Test 245 — timber grain profiles

- Follow-up to `37de7d38a994088b32cfd31051f4a20c`, recorded on End-grain blocks. Add eight distinct shader grain profiles to geometric timber finishes, including end-grain rings, diagonal parquet, subdued painted grain, oiled fibers, irregular knotty timber, charred grain and wet gloss. Preserve physical joints and the existing single mesh draw call; verify every exposed timber face carries its correct profile. Runtime and visual validation pending.
- v243 Windows published; v244 packaging passed. Web v239 still fails an unrelated gallery scale assertion; preserve that unresolved issue.

### Field Test 246 — ringed world detail

- Follow-up to `4b1b593e769dafdfc7e8be6ea6d007b6`. Refine the ringed planet's existing optical detail with continental shelves, alpine snow, ridge shading, individually offset and rotated faceted ice/rock silhouettes, and restrained frost highlights. Preserve ring-plane coordinates, occlusion, clock and IBL paths, and existing distance-resolution fade. Shader-only detail; not physical debris. Render validation pending.
- v244 Windows release confirmed; v245 geometry and shader validation passed. Existing sky render suite verifies detail within the planet sector and unaffected surrounding sky; new shader appearance requires visual recheck.

### Field Test 247 — audio control usability

- Follow-up to `3565eb48ffd2a9374852ae11a02140d8`. Improve independent Master, Music and Effects controls with explanatory tooltips and a dedicated Reset Audio button. Restore all three default levels with one settings save, without modifying other preferences. Add a focused menu-only regression for mute, independent volume, reset and persistence to Windows validation. CI pending.
- v245 Windows published and v246 sky render passed (three planet sectors; zero measured sky-margin difference). v246 publication pending at review.

### Field Test 248 — overcast weather

- Follow-up to `6564e448bead635c79cb68f119b2f15c`. Connect the existing rainfall intensity to a gray moving cloud deck, obscuring direct sun and planetary detail in heavy rain and reducing outdoor direct light. Match ambient, fill and fog colors, using the existing sky/radiance cadence. Preserve indoor endpoint, clear-weather shader and report editing state. Add real-render rain and clearing comparisons. Runtime validation pending.
- v246 Windows release confirmed. v247 packaging passed; native and publication validation pending at review. The unrelated old web gallery-scale assertion remains open.

### Field Test 249 — report-editor reflection continuity

- Follow-up to `2a8feb0a18ca7eee7616031d6f133ff9` and `264ffe36c7cfc0303b45050d6f1b3031`. Preserve nearby parked-display reflections in the Atrium and Model Museum while writing a playtest report. Continue the existing bounded exhibit cadence and range checks without advancing preview animations or movement; honor the mirrors Off option. Add wall-reflection activation, target reuse and deactivation checks. Runtime and visual validation pending.
- v248 all Windows jobs succeeded, including the rain sky render regression and publisher. v247 audio volume regression passed and release published.

### Field Test 250 — mineral wall continuity

- Extend existing mineral relief to six corresponding wall specimens: salt pan, volcanic scoria, verdigris pumice, snowy rock, tar shale and terrazzo. Maintain unique atlas grain on five new wall faces, matching floor profiles, all contact bodies and the unchanged hard geometry ceiling. 87 relief faces intended. Runtime validation pending.
- v249 packaging, mirror policy and 81-face Material Museum checks passed; native and publication pending at review. Five prior archived reports reconciled as implemented, without claiming visual verification.

### Field Test 252 — meadow placement audit

- Follow-up to `113229a519298157f6489406fa512e1c` and `2438db340fc5a3113eff349423558b81`. Add focused meadow placement regression coverage: deterministic samples, five species, four adjoining sample areas, no duplicate plants, tile bounds and density cap, quality ordering, valid transforms, rejection of blocked/steep/submerged/outside areas and real terrain clearance and height alignment. Preserve existing placement and rendering behavior; runtime validation pending.
- v251 Windows and web workflows succeeded, with Windows release and web deployment. No visual claims for meadow until the new sampling test runs.

### Field Test 253 — southern meadow coverage

- Follow-up to `113229a519298157f6489406fa512e1c`. Extend the Meridian meadow to a separate southern planting area near the archived barren-ground report. Reuse five closed-mesh species, existing seeded sampling, shared render batches and per-tile cap; keep road, site, submerged and steep-terrain exclusions. Apply the existing ground-litter tint only inside planted regions. Add real-tile placement and species-count checks for the new patch; runtime and visual verification pending.
- v252 Windows flora regression measured 1,429 actual terrain placements, all five species in the original patch. The archived report coordinate was outside its bounds. No claim of the new placement count before testing.

### Field Test 254 — southern meadow density

- Follow-up to `113229a519298157f6489406fa512e1c`. Increase eligible southern meadow planting density using a separate 1.50 m grid (previously 2.35 m), with slightly narrower plants to retain individual silhouettes. Preserve original meadow sampling and its priority within the shared 920-instance per-tile cap. Keep all terrain, route, water and site exclusions. Require measured improvement over v253's 197 southern plants. Runtime validation pending.
- v253 test measured 197 southern and 1,429 original placements, all five species. Packaging and shader checks succeeded; native/publication pending at review.

### Field Test 255 — reflection interface compatibility

- Restore the established display-reflection call signature, preserving the report-mode flag as an accepted argument without suppressing nearby exhibit mirrors. Align the main caller and existing quarters regression, explicitly checking report-mode quality, edge smoothing, viewport reuse and Off behavior. No changes to reflection budgets or scene geometry. Runtime validation pending.
- v254 Windows packaging, shaders, native validation and publication succeeded. Meadow count 489 southern and 1,429 original plants; report `113229a519298157f6489406fa512e1c` marked implemented. Older web run still pending at review.

### Field Test 256 — paired timber, roofing and rubber relief

- Extend the existing physical relief profiles to seven more sample faces: three timber walls, three roofing floor samples and the ribbed rubber wall. Preserve unique timber grain, shared indexed geometry, all contacts, the hard geometry ceiling and emissive exclusions. Target 94 of 160 relief faces; log actual vertex and index counts. Runtime validation pending.
- v255 packaging and wall mirror policy passed; v252 web deployment succeeded and v254 Windows release confirmed. Remaining v255 validation pending at review.

### Field Test 257 — indexed relief optimization

- Optimize coplanar relief bevels and base walls by sharing one verified face normal across each quad's two triangles, allowing exact indexed vertex reuse. Preserve triangle positions, colors, UVs, winding, nonplanar fallback and all 94 relief faces. Regression checks require fewer than v256's 148,790 vertices, unchanged 173,502 indices and correct triangle-normal orientation. Runtime validation pending.
- v256 material regression measured 148,790 vertices and 173,502 indices across 94 faces. All contacts and four atlas batches passed. The index ceiling remains unchanged; this optimization targets vertex duplication, not triangle count.

### Field Test 258 — wall mirror quality audit

- Extend active wall-mirror regressions to check near/far reflected eye alignment, distance-independent capture dimensions, applied MSAA, nonrecursive frustum, viewport reuse and Off/re-enable behavior. An explicit Off quality now disables capture even if an enabled caller is stale. Keep the existing resolution and update cadence; runtime validation pending.
- Follow-up to `0e2957ffc9929ea35e83ae0d9ba4d0d9` (quality on approach). The prior implementation already keeps resolution independent of distance; add direct regression coverage rather than claim visual improvements. v257 Windows release passed. Web full build pending at review.

### Field Test 259 — localized Basin foothill ground cover

- Increase noncolliding ground cover in the single Basin tile containing the reported foothill site (-856.9, 3890.69 map coordinates). Use 2.4 m scatter spacing and a local 840-instance ceiling rather than the normal 3.35 m / 630 budget. Preserve all slope, road, water and planted-meadow exclusions; other tile seeds and limits remain unchanged. Regression compares actual dense and original counts on live terrain. Visual density and performance validation pending.
- Partial response to `2438db340fc5a3113eff349423558b81`. Do not claim a world-wide tripling or close the color/coverage report until broader validation. Windows v258 published; v257 web build passed, deployment pending.

### Field Test 260 — repair foothill regression parser error

- Correct a duplicate local variable declaration in the foothill regression, identified by the actual v259 Windows packaging log. Preserve the baseline comparison and original safety checks. No changes to the terrain implementation; rerun all release gates.
- v259 Windows build 47585484171, job 145879387038: duplicate local named original; native smoke skipped because packaging failed.

### Field Test 261 — six habitat pigment palettes

- Add distinct mature pigment casts to all six habitats, and enable four age-related casts for both canopy and ground foliage. Preserve alpha, existing random draws, mesh topology, placement budgets and species identities. Regression checks four separated colors per habitat and vegetation class, channel bounds and deterministic endpoints. Visual validation pending.
- Partial response to `2438db340fc5a3113eff349423558b81`; v260 foothill regression passed 630 original vs 840 dense placements with identical collision vertices. Do not close broader biome-color and density request before visual validation.

### Field Test 264 — transit fascia text fitting

- Follow-up to `0f121b1a16c797196a686e0456cc7278`. Fit all mountain transit-bore fascia labels to their actual backplates, including font outlines and an explicit border. Preserve the existing panel geometry, orientation, and clearance; add per-mouth fit checks to the existing approach sightline regression. Runtime and visual verification pending. This is partial progress on the wider text audit, not closure of the original report.

### Field Test 265 — ten physical wayfinding placements

- Follow-up to `0f121b1a16c797196a686e0456cc7278`. Fit ten authored physical sign placements: three Farlight arrival rows, two fortress fascia faces, two Meridian dispatch plaques, and three interior headings. Use the existing font-aware fitting helper with actual panel margins; preserve lettering, geometry, collision, and draw batches. Add checks to the arrival, gate and focused Windows interior tests. This is one report with ten placement-level improvements; wider visual audit and runtime verification remain open.

### Field Test 266 — repeatable physical sign fitting

- Follow-up to `0f121b1a16c797196a686e0456cc7278`. Keep dynamic physical signs at their authored scale whenever text fits, instead of permanently shrinking after a longer caption. Ignore invalid fit areas, and test long/short transitions, repeat fitting, multiline bounds, and restored scale. Correct the Farlight regression's exact floating-point comparison. Shared helper and focused Windows regression; runtime confirmation pending. v264 Windows publication confirmed.

### Field Test 268 — foliage surface character

- Partial environmental polish for `2438db340fc5a3113eff349423558b81`. Add close-range procedural leaf veins, central ribs and subtle wax/pigment variation to six ground-cover profiles and the existing mapped blades and fronds. Keep separate bark coordinates, untouched untextured stems, original mesh topology and wind mask. Fade detail by distance and screen footprint, with no additional texture fetches. Add production-mesh UV checks to the focused flora regression. Not a claim of global coverage/density completion or visual parity with another game. Runtime and screenshot review pending.

### Field Test 269 — Web simulation gate repair

- Repair Web CI's simulation success-marker list for the Credits menu test, which already passed in v267 but stopped deployment because its marker was missing. Add explicit suite names and actionable missing-marker diagnostics; preserve the actual runtime checks and failure gates. Evidence: Web run 47588724713, build job 145889832498 emitted the Credits PASS marker immediately before exit 1. No tests skipped. Subsequent suites and deployment remain unverified. Windows v267 release confirmed.

### Field Test 270 — Meridian meadow leaf surfaces

- Extend the shared close-range foliage material to all five Meridian meadow species. Map both upper and lower folded leaf surfaces, including forked fan tips, while leaving seed pods on their existing pigment-only finish. Preserve each mesh's triangle count, scatter and collision. Validate per-species leaf/seed UV counts and prevent mixed sentinel triangles. Partial environmental polish for the ground cover and palette reports; visual confirmation pending. Five archived v127 reports were reconciled with their existing implementations, not marked runtime-verified.

### Field Test 271 — wildlife surface profiles

- Partial follow-up to `042017717ee59b12bb14f3da96316447`. Give all twenty Basin wildlife species separate skin roughness, grain direction, pore scale and pigment contrast. Cache one shared material per species across its body and articulated limbs. Filter pore variation by screen footprint and distance; preserve mesh counts, movement, collision and population. Extend roster tests to verify each unique material and shared cache. Live materials only; static museum replicas are not claimed updated. Runtime and visual verification pending.

### Field Test 273 — museum detail proximity

- Follow-up to `0ea2eb9d7508ecb048d3b02d55a79be1`. Keep a nearby museum specimen eligible for full detail when the observer looks vertically or the caller supplies no horizontal view direction. Use the displayed surface distance for immediate priority, not just the plinth center. Preserve the forty-model budget, normal center-distance range and one-load-per-update limit. Add eight boundary and symmetry assertions. The archived report identifies an isolated inspector view, so this resolves a related walkable-gallery edge case, not a verified reproduction of the original screenshot. Keep report open pending visual recheck.

### Field Test 274 — guide continuity regression

- Reviewed marked screenshot and Atrium timeline for `1118b7da445d4dff37ae0b31ff0152d2`. Current linked guide design already spans the reported transition. Make Meridian floor-guide continuity checks run in headless CI using the actual authored MultiMesh placements. Check both rims, the Atrium sides of the two horizontal joints, the south threshold and render-transform agreement. Existing guide geometry, materials and collision remain unchanged. Actual CI validation pending; leave archived report pending until the seam checks pass.

### Field Test 275 — Atrium survey instrument detail

- Reviewed archived frames for `18fbe16c04e11e57f8c5368acfdf410b` (empty Atrium window bay), `1819d8b6d4504ce90ae24e615335ecb8` (miniature terrain), and `164d04b0b420608c4982d0bfb2cb388e` (outdoor appearance). Add ten small modeled details to the Meridian survey table: a beveled rear instrument housing, inset face, three keys, three status lenses and two brass end caps. Keep the relief display and existing walkable space clear, use the same static furniture material batches and preserve collision. Verify each key, status lens and end cap in the actual baked mesh. The existing survey landmark partially addresses the empty-bay request; visual approval and larger outdoor improvements remain open.

### Field Test 276 — outdoor road surface character

- Partial visual follow-up to `164d04b0b420608c4982d0bfb2cb388e`. Enrich the shared outdoor road material with irregular binder weathering, warmer exposed aggregate, stronger fine-grain contrast, and localized roughness variation. Fade the additional surface character by distance and retain all markings, intersections, material IDs, mesh geometry and collision. Reuse existing noise evaluations and atlas fetches; add a real renderer before/after comparison for the added material character. Visual parity with a commercial game is not claimed; real renderer comparison and runtime approval pending.

### Field Test 277 — miniature terrain finish

- Partial follow-up to `1819d8b6d4504ce90ae24e615335ecb8`. Feather abrupt flat-to-rock material transitions on the miniature terrain survey and add restrained slope-dependent relief shading from the surveyed surface. Preserve water color, site alignment, atlas IDs, mesh counts, road overlays and both platform extents. No additional texture reads or scene geometry; validate finish settings in both survey regressions. Archived visual request remains open pending visual approval. Tests check material bindings and preserved geometry; no new visual result is claimed.

### Field Test 278 — road render gate repair

- Explicitly initialize the pavement-character uniform on the shared road material. The v276 real-render gate reached the road atlas comparison (4,359 changed samples), then failed because an implicit shader default read back as Nil. Report missing or invalid numeric material parameters directly, preserving the before/after render checks and minimum changed-sample thresholds. Evidence: Windows v276 job 145901613641. v274 Windows published after passing all validation jobs. New render test pending; no gates disabled.

### Field Test 279 — moving celestial bodies

- Address `3f2943e90ee9b3fca44834535530019a`. Move all three sky planets along distinct apparent elliptical paths using the existing Basin day clock. The rocky world moves twice per day, the ringed and verdant worlds use separate phases and amplitudes. Keep the ring plane attached to its body, preserve cloud occlusion, midnight continuity and the existing radiance update cadence. Static fixtures retain their reference bearings. Add three real-render motion comparisons and three held-clock checks, retaining the existing optical detail tests. Stylized bounded apparent motion rather than an astronomical simulation. Runtime rendering and user approval pending.

### Field Test 280 — isolated ring-shadow render fixture

- Repair the isolated ring-shadow render fixture after introducing moving planets. The v279 Web comparison detected 83 shadow pixels and 68 outliers because the planet moved relative to its fixed analytical mask. Default standalone sky materials to their reference bearings and explicitly fix the isolated A/B comparison at that bearing. Production Arena still explicitly enables planetary motion on its active clock; retain both the ring-shadow thresholds and the dedicated three-body motion tests. Web job 145904801608 reproduced the failure. New validation pending. No test gate disabled.

### Field Test 281 — multiple staged specimens

- Address `4934141f8aa3f92b531629ad9712868b`. Separate held and staged museum specimens, allowing up to eight simultaneous temporary loans within the original forty-detail budget. Retain individual positions, prevent overlapping placements, select staged models by gaze/reach, preserve empty-plinth collision behavior, reserve loaned models against streaming eviction, and restore every loan on exit. Extend the staging regression to cover two natural specimens, independent reservations, overlap rejection, pause and exit cleanup. Staged specimens retain their previous visual-only placement behavior. Runtime verification pending.

### Field Test 282 — Windows staging and floor-guide release gates

- Add the multiple-specimen staging and connected Meridian floor-guide headless regressions to the Windows packaging gate. Both were previously gated by the longer Web suite. Require their existing explicit PASS markers, bounded runtime and script-error rejection before publishing. No gameplay changes or skipped tests. v281 Windows published after existing validation, but those logs did not independently exercise the staging regression. Keep staging and floor-guide reports pending until the new gates succeed.

### Field Test 283 — staging clearance fixture

- Repair the multiple-specimen regression fixture after Windows v282 rejected its central floor placement. Probe three clear side-aisle approaches using the existing production collision query, require successful placement at the checked point, retain overlap, budget, pause and restoration assertions, and exit explicitly on fixture failure rather than timing out. The gameplay placement rules and Windows release gate remain unchanged. Windows v282 job 145907884353 confirmed the rejected floor point. Hypothesis: relief-table proximity. New fixture and complete regression results pending.

### Field Test 284 — gravity-settled specimen placement

- Partial follow-up to `6c7d0df873baea5c104641d7cbba02fc`. Give floor-staged museum specimens a short gravity-driven visual descent to their validated landing point. Check the entire vertical swept volume, reserve the destination immediately, settle without bounce or penetration, cancel motion on pickup and clear it on exit. Preserve deliberate tabletop placement, the eight-loan limit, existing collision and rendering budgets. Add deterministic start, hold, intermediate and exact landing assertions. This is bounded visual settling, not free rigid-body physics; low clearance uses a safe immediate landing. Validation pending.

### Field Test 285 — surface-wear preview input boundary

- Reject non-finite hub surface-wear preview input before it can affect shader age or render-step quantization. Normalize finite out-of-range progress before comparing against the existing preview. Add boundary coverage for NaN, both infinities, negative and excessive progress, hidden wear and restoring the display option; keep actual saved wear unchanged. Source audit identified missing finite-value guard; no claim that this reproduces the archived tile artifact. Runtime regression pending.

### Field Test 287 — western rim scenery

- Addresses `5ff87a583c26f12cc6f691cfcf83c1ca` and western portion of `621e982cc72b44aaff54718c4540a612`. Extend decorative cliff aprons along the western Basin rim, including the marked southern-western void. Preserve the exact terrain seam, correct west-facing triangle winding, existing local offshore water and original playable bounds. Keep submerged apron rows beneath the water surface. Extend rim regression to the marked western cell, adjacent cell and original coast, including exact normals and colors. Actual render and runtime validation pending.

### Field Test 288 — western scenery release checks

- Pin the archived rim fixture to the original map layout, verify upward-facing cliff triangle winding and adjacent western cliff seams, and require both existing rim and shoreline regressions before Windows publication. Preserve the release policy and existing world geometry. Actual expanded-map boundary and visual appearance remain to be validated. CI pending.

### Field Test 289 — rim validation diagnostics

- Separate the outer rim regression into exact position, normal direction, exact color, reach and geometry-budget assertions. Match the existing north-rim angular tolerance for re-encoded mesh normals while retaining exact positions and colors, winding, adjacent seam and release gating checks. v288 failed the composite rim assertion; the re-encoded normal hypothesis still requires CI confirmation. Windows job 145914342247 failed the combined assertion on all five outer apron probes, but emitted no winding or adjacent-seam failures. No production mesh changes.

### Field Test 295 — canopy surface detail

- Extend existing distance-filtered foliage UV detail to ten triangle emission sites across the brine filter crowns, ceramic cup exteriors and Moonspindle seed-cage ribs, including shared understory forms. Preserve geometry, pigments, untextured cup interiors and seed cores, collision and material batches. Add production canopy mesh checks for all six species and exact filter crown mapped counts. Partial environmental polish for `2438db340fc5a3113eff349423558b81`; CI and visual confirmation pending.

### Field Test 296 — softened Skyway floor lighting

- Addresses `542d4e8f5cb427b7a268c86a2d2e2083`. Report timeline locates the player on the Skyway elevator. Separate floor strip brightness from the handrail lighting and apply a restrained day/night intensity curve without changing floor tint, collision, lighting geometry or other cabin materials. Add checks for both strip bindings, seven clock samples, restored daylight and unchanged rail/steel settings. Runtime and visual confirmation pending.

### Field Test 298 — settlement sign fitting

- Partial follow-up to `0f121b1a16c797196a686e0456cc7278`. Fit two physical plaque types at all seven independent frontier settlements (14 placements). Center the outward-facing arrival names and move the text outside the backplate. Preserve original wording, collision, and dialogue interaction. Exercise all fourteen actual authored nodes in the existing Windows frontier dialogue regression. Visual and runtime verification pending; no claim of worldwide sign completion.

### Field Test 300 — synchronized world foliage motion

- Source audit: canopy wind used engine TIME while ground foliage and water used the Arena's pause-aware environment clock. Set a dedicated world-only material switch shared by all six canopy meshes, preserving independent preview material animation and explicit fixture times. Existing mesh, UV, collision and placement budgets unchanged. Add binding checks for all six canopy species and preview isolation. Runtime and visual verification pending.

### Field Test 301 — settlement architectural finishes

- General outdoor art polish (related to `164d04b0b420608c4982d0bfb2cb388e`, which specifically depicts the Meridian promenade, not these settlements). Apply seven material profiles to sixteen structural pieces at each of seven independent settlements using the existing distance-filtered surface atlas. Preserve authored geometry, collisions, colors as base tint, emissive details and residents. Check actual mesh material bindings, profile counts and repeated material identity across every site. Runtime and visual quality pending.

### Field Test 303 — Meridian promenade texture pass

- Target `164d04b0b420608c4982d0bfb2cb388e` at the Meridian promenade: replace its flat solid batch with three shared atlas-backed finishes on 7 paving slabs, 12 steel supports and 2 oxide frame members. Retain the original emissive marker batch, transform order within each category and all collision transforms. Check material IDs, counts, original light batch and collision geometry in the existing road regression. Visual and runtime verification pending.

### Field Test 304 — wildlife skin relief and live preview coverage

- Follow-up to `042017717ee59b12bb14f3da96316447` (museum animals' idle and visual detail). Current source already provides distinct idle gestures for twenty species. Add bounded view-space pore relief to their shared near-detail shader, preserving mesh, pigment, distant proxy and shadow budgets. Exercise gallery animation dispatch and material binding for all twenty live museum fauna rather than direct actor calls. Visual and runtime verification pending.

### Field Test 305 — frontier settlement resource reuse

- Performance follow-up: report `090d8ba59a51a829327c5bf6e2b8005c` describes freezes in the Atrium but its final samples are 56 FPS/17 ms, insufficient to identify the stall. Independently remove avoidable settlement stream-in allocations by retaining immutable shared materials, caching exact-size primitives with a 192-entry limit per type, and bypassing unused fallback materials for textured structures. Keep all placement, collider, tint and resident behavior unchanged. Test resource identity across seven settlements and after free/reload, and cache bounds. Frame-time improvement and runtime verification pending; original Atrium report remains open.

### Field Test 307 — museum entrance architectural trim

- General hub furnishings follow-up to `05c8fe7dd972432d6dd919ca14d6a594`. Archived screenshot points mainly at the floor, so it does not identify a precise furnishing footprint. Add five fitted decorative details at each existing museum entrance (ten total), preserving all collision, corridor dimensions and existing shared material batches. Verify the actual baked geometry and clear approach rays. Visual/runtime review pending; original report not closed.

### Field Test 308 — Skyway rail shell closure

- Revisited archived `08c78163a09ea4ef702af296dd24414c`: screenshot shows dark guardrail region; the earlier pit corner return already has regression coverage. Found remaining open underside on 247 rail spans and two open end faces. Close these with shared existing endpoints and matching rail collision triangles, without spanning the pit inlet or changing the drive surface. Add actual mesh face-count, normal, cap and existing clear-entry tests. Exact screenshot reproduction and visual/runtime verification pending.

### Field Test 310 — mounted pavilion titles

- Follow-up to `0f121b1a16c797196a686e0456cc7278`: mount seven previously floating pavilion labels on seven matching shallow fascia panels. Fit typography inside the physical panel, retain the existing accent/palette and preserve clear walking height. Test actual panel and label geometry for every settlement. The older Pressure Hall texture discontinuity (`4dab61f9d0c7023559d0f883a76a8564`) has a source-side shared floor material fix already; visual confirmation still needed. No report closed without runtime evidence.

### Field Test 311 — museum text decluttering

- Target `2c34a69dec6ae49c89cc097afde6e92f`: archived screenshot shows the floating terrain model title obscuring exhibits. Replace it with a short fitted front plaque within the table footprint and reduce its range. Make both secondary scale captions at every specimen close-inspection only (3.8 m rather than 7 m). Preserve exhibit names, scale information, map legend and existing collision. Test plaque bounds and all secondary caption ranges; visual/runtime confirmation pending. Hub tutorial sign in `4b28cd693797bd6dcad6c0ce6108abb3` is already shortened in current source.

### Field Test 312 — second surveyed dense cover tile

- Follow-up `5135db219621aaccce501b1d6df18a00` (v145, recorded map reference 333.38,4994.35). Extend existing bounded dense ground-cover sampling (2.4 m grid, 840 ceiling) to the exact recorded tile in addition to the separate foothill site. Preserve existing exclusion and quality policies, solid canopy and other tiles. Test baseline vs boosted count on actual terrain and maintain limits. This is targeted density improvement, not global vegetation completion; runtime and visual performance pending.

### Field Test 313 — pillar and lamp collision audit

- Follow-up `29cd9ec5b8ded9b391ebadc4c5bea55d`: archived Atrium pillar is now represented by fitted solid cores and brass sides in current source. Add eight physical rays covering four uprights at two heights. Found two visible Lantern Rest lamp posts without colliders; add exact-size box shapes and verify both bindings. Low road markers, light lenses and decorative trim are unchanged. Runtime and exact visual verification pending; not a claim of worldwide collision completion.

### Field Test 314 — carrier exterior material pass

- Revisited `1f57a22de90b6b9bfc61e13b46292a4f` (v144 carrier visibility). Current hull has extensive later geometry changes; original coverage must be re-rendered before closing the report. Independently improve four previously flat carrier material surfaces with atlas tint, roughness, normal and ambient occlusion detail, fading to the original authored palette at distance. Preserve geometry, collision, window openings and the fifth emissive finish. Check the material bindings and five-batch budget. Runtime and rendered verification pending.

### Field Test 315 — museum return motion continuity

- Partial follow-up `5e08c9229e0fa00f6fa369e2f46abaa2`: existing doors support ordinary walk-through entry and exit but isolated rooms still relocate the player. Preserve the return view pitch and doorway-relative heading, retain sideways walking velocity and cap the horizontal total speed while discarding inward/vertical velocity. Keep the menu-return behavior unchanged. Add ten bounded velocity cases and both existing live walk-through pitch checks. This does not implement a physically connected museum or remove synchronous loading. Runtime confirmation pending.

### Field Test 316 — carrier compilation repair

- v314/v315 Windows export and shader-render jobs failed to parse the carrier script. Source inspection found a local variable named `signal`, a reserved GDScript keyword. Rename it consistently to `navigation_finish` without changing material behavior. Verify import and export before claiming resolution.


### Field Test 362 — archived display-caption reconciliation

- Re-read the marked images and linked `1e368bee567f2ff05f6aad8a00d52f61` (motorcycle berth caption) and `38bc4943e287c93d65bd947cca441637` (display wall header and reserved captions) to original removal commit `771e2994d8aeb3b41a41d906708f6e13a94ab228`. Both sets of captions remain absent in v361 source. Inbox status set to implemented, not visually verified. Add direct node checks for these two named areas to the native Windows museum walkthrough; no scene or gameplay changes. The broader text-clutter request remains open.
