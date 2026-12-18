extends Node3D

const ShipIdentity := preload("res://scripts/ship_identity.gd")
## Streamed exterior world. One Godot unit is one metre; the bounds enclose 40 miÃ‚Â².
signal enemy_down
signal commander_down(title: String, reward: StringName)

const Tunnel = preload("res://scripts/frontier_tunnels.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const Road = preload("res://scripts/frontier_road.gd")
const Highways := preload("res://scripts/frontier_highways.gd")
const LegacyRoadside = preload("res://scripts/frontier_service_locations.gd")
const FortDistrict = preload("res://scripts/fortress_district.gd")
const FortressWall = preload("res://scripts/fortress_wall.gd")
const MeridianBase = preload("res://scripts/meridian_base.gd")
const FrontierLand = preload("res://scripts/frontier_landscape.gd")
const FrontierOutposts = preload("res://scripts/frontier_outposts.gd")
const FarlightArrival = preload("res://scripts/farlight_arrival.gd")
const FIELD_FINISH = preload("res://shaders/field_surfaces.gdshader")
const SURFACES := preload("res://scripts/surface_catalog.gd")
const WEB_INDEX_PATH := "res://generated/basin_index.bin"
const WEB_INDEX_MAGIC := 0x42415342
const WEB_INDEX_FIELDS := [&"_peak_bins",&"_basin_bins",&"_trail_bins",&"_site_bins",
	&"_fort_cells",&"_fort_grade_bins",&"_fort_counts",&"_fort_tile_counts",&"_fort_original_counts",
	&"_site_cells",&"_site_heights",&"_sign_links",&"_roads",&"_tunnels",&"_tunnel_bins",&"_tunnel_segments",
	&"_road_bends",&"_road_courseways",&"_road_grades",&"_route_bins",&"_route_feature_bins",&"_route_feature_positions",&"_proxy_bins"]
const GEOLOGY = preload("res://scripts/basin_geology.gd")
const Nature := preload("res://scripts/basin_natural_formations.gd")
const GroundShader = preload("res://shaders/basin_ground.gdshader")
const UNDERSTORY_SHADER = preload("res://shaders/basin_understory.gdshader")
const FOLIAGE_VIEW_BEND_MARGIN := 1.47 # ambient bend plus the bounded near-player brush
const STONE_ALBEDO = preload("res://art/ashfall_basalt.png")
const ASH_ALBEDO = preload("res://art/ashfall_grit.png")
const Guard = preload("res://scripts/enemy.gd")
const Commander = preload("res://scripts/commander.gd")
const CommandArena = preload("res://scripts/commander_arena.gd")
const OutpostLift = preload("res://scripts/outpost_command_lift.gd")
var _outpost_lift: OutpostLift
var _outpost_lift_site := -1
var _outpost_arena_site := -1
const COMMAND_LIFT_OFFSET := Vector2(5.4,-31.0)
const COMMAND_LIFT_RADIUS := 3.0
const COMMAND_TOWER_HEIGHT := 144.0
const COMMAND_TOWER_PREFIX := "command_tower_"
const SIDE_METERS := 1609.344 * sqrt(40.0)
const HALF := SIDE_METERS * 0.5
const NORTH := -191.5
const ENTRY_HEIGHT := -0.04
const CELL := 128.0
const CELLS := 80
const SUBDIVISIONS := 16
const VIEW_RADIUS := 3
const WALK_RADIUS := 1
const SHOT_RADIUS := 2
const COARSE_GROUP_SIZE := 8
const COARSE_BAKE_BUDGET_USEC := 3700
const COARSE_BAKE_CELLS_PER_STEP := 18
const HORIZON_HEIGHTS_PER_GROUP := 3072
const COARSE_BAKE_SAMPLE_CAP := 4096
const COARSE_ISOLATED_GROUP := &"isolated_horizon_group"
const COARSE_ATLAS_OWNERSHIP := &"atlas_horizon_ownership"
const COARSE_RADIUS := 2
const WINDOWS_COARSE_RADIUS := COARSE_RADIUS*3
const COARSE_RESOLUTION := 4
const COARSE_CELLS := 10
const WATER_LEVEL := -3.2
const WEST_SHELF_CENTER := 505.0
const WEST_SHELF_DEPTH_RANGE := 162.0
const WEST_SHELF_END := 1450.0
const OFFSHORE_WIDTH := 6400.0
const OFFSHORE_SPAN := 2200.0
const MOTORCYCLE_WADING_DEPTH := .75
const ROAD_GRADE_BIN := 48.0
const ROAD_GRADE_CORE := 17.0
const ROAD_GRADE_EDGE := 38.0
const ROAD_MAX_GRADE := .17
const MERIDIAN_SPLIT_GRADE := Vector2(0.0,5355.43)
# One seeded ribbonwood under the port deck rose through the floor.
const MERIDIAN_PORT_RIBBONWOOD := Vector2(172.4533,4956.989)
# Recorded paint convergences. Do not run polygon partitioning
# across the whole world when only these small corridors need this repair.
const ROAD_PAINT_JUNCTIONS := [Vector2(1.54,5922.17),Vector2(-2953.38,1101.92),
	Vector2(5.08,5360.65),Vector2(1667.40,5504.42),
	Vector2(-365.03,5105.20),Vector2(474.0,5197.0),Vector2(248.04,5548.11)]
const ROAD_PAINT_JUNCTION_RADIUS := 90.0
# The road regrade displaced these legacy fixtures from their pavement.
# Keep stable encounter ordinals; do not move unrelated service locations.
# Measured roadside blockers only: shift their fixture anchor onto the
# nearest aligned paved frame, keeping the original model and encounter ID.
const REALIGNED_ROADSIDE_IDS := [
	2,5,9,11,13,18,20,30,51,53,54,55,56,60,63,64,76,77,79,
	80,88,89,90,94,95,96,97,105,108,114,117,122,124,125,126,127,128,129,
	130,132,133,137,154,158,163,173,179,180,182,183,186,188,189,196,201,205,206,
	220,229,
]
# At these splits the closest legacy-aligned centerline still fouls an
# intersecting approach. Surveyed poses retain the fixture on a real road.
const JUNCTION_ROADSIDE_POSES := {
	0: Vector4(-1116.584,1090.956,.998516,-.054452), # Prism Watch approach: opposite shoulder.
	31: Vector4(2963.358,1113.076,.968842,-.247679), # Lacuna: keep it on the Umber approach.
	70: Vector4(-2385.627,4974.313,-.978142,-.207940), # Keep the pump off the neighboring road.
	72: Vector4(773.3687,5017.328,.880381,.474266), # Cinder split: beyond the crossing.
	81: Vector4(3063.505,6304.114,0.0,1.0), # Chromatic Well: face the local north-south spur.
	221: Vector4(-2061.817,2987.22,-.890158,.455653), # Past the service split.
}
const BASIN_PUMP_WIDER_SHOULDER_ID := 5
const BASIN_EDGE_BOLLARD_ROW_ID := 58
const ROADSIDE_ALIGNMENT_LIMIT := 40.0
const HUB_ROAD_OUTLET := Vector2(0.0,187.0)
# The close-spaced Cinder/Drowned split shares one engineered shelf.
const MERIDIAN_EAST_FORK := Vector2(255.0,5350.0)
const EAST_FORK_GRADE_ZONE := 170.0
const EAST_FORK_SHELF_RADIUS := 85.0
const EAST_RIDGE_CROSSING := Vector2(474.0,5197.0)
const EAST_RIDGE_PAD := 34.0
const EAST_RIDGE_BLEND := 260.0
# Surveyed straight through the low escarpment on the HollowÃ¢â‚¬â€œPrism road.
# Adopt the existing lane elevation at both dry ends, not the crest profile.
const PRISM_BORE_LINK := Vector2i(0,2)
const PRISM_BORE_START := Vector2(-466.8439,1055.526)
const PRISM_BORE_END := Vector2(-690.5117,1067.723)
const PRISM_BORE_ELEVATIONS := Vector2(28.41,44.50)
# This westbound stretch crosses a dry ridge between Crown of Silt and
# Sundrop Fault. Follow the existing asphalt tangent and its approach grade.
const SUNDROP_BORE_LINK := Vector2i(35,24)
const SUNDROP_BORE_START := Vector2(-3186.506,9256.495)
const SUNDROP_BORE_END := Vector2(-3618.506,9256.495)
const SUNDROP_BORE_ELEVATIONS := Vector2(24.680,6.344)
const EAST_RIDGE_LINKS := [Vector2i(27,16),Vector2i(36,10)]
const BASIN_CROSSING := Vector2(770.55,6052.55)
const BASIN_CROSSING_PAD := 32.0
const BASIN_CROSSING_BLEND := 140.0
const BASIN_CROSSING_HEIGHT := 22.0
const EAST_LEDGE_CROSSING := Vector2(248.04,5548.11)
const EastLedgePaint := preload("res://scripts/frontier_crossroads.gd")
const EAST_LEDGE_PAD := 38.0
const EAST_LEDGE_BLEND := 200.0
const EAST_LEDGE_HEIGHT := 106.0
const EAST_LEDGE_MAX_GRADE := .30
const HUB_SITE := 36
const FORT13_SIDE := 1609.344
const FORT_SIDE := FORT13_SIDE * sqrt(0.125)
const FORT_HALF := FORT_SIDE * 0.5
const FORT_MARGIN := 108.0
const FORT_DEFENDER_MULTIPLIER := 4
const FORT_ACTIVE_MAX := 44
const FORT_VISIBLE_MAX := 52
const FORT_PREWARM_BATCHES := [2,2,1] # Same five slots across three present frames.
# Pre-position visible defenders well before the unchanged 143m AI radius.
# Fast vehicles can cross a tile while the bounded garrison queue is busy.
const FORT_PREWARM_RADIUS := 189.0
const FORT_RELEASE_RADIUS := 200.0
const FORT_SPAWN_CLEARANCE := 42.0 # Covered arrival can reveal nearby authored sockets.
const FORT_LIVE_SPAWN_CLEARANCE := 64.0 # Never create those same sockets alongside live movement.
const FORT_GUARD_ID_START := 40000
const COMMANDER_ID := 900000
const LACUNA_SITE := 8
const GHOSTLIGHT_SITE := 16
# A whole-cell relocation preserves the canonical saved district and boss
# keys. The separate starter relay remains at its published location.
const GHOSTLIGHT_LAYOUT_EPOCH := 1
const GHOSTLIGHT_PREVIOUS_WINDOWS_CENTER := Vector2(0.0,7452.0)
const GHOSTLIGHT_WINDOWS_CENTER := Vector2(-640.0,6812.0)
const GHOSTLIGHT_PAVEMENT_END := 6015.505
const GHOSTLIGHT_TAPER_START := 5984.505
const COMMANDER_REWARDS := [&"minigun",&"rocket",&"grapple",&"impulse",&"glider",&"aegis",&"motorcycle",&"trailblazer",&"overdrive",&"medweave",&"phase"]
const MOTORCYCLE_DISPLAY_NAME := "M-10.1011.11"
const REWARD_NAMES := ["Minigun","Rocket Launcher","Grapple","Impulse Boots","Glider","Aegis Capacitor",MOTORCYCLE_DISPLAY_NAME,"Trailblazer","Overdrive","Medweave","Phase Coil"]
const FORT_IDS := [0,2,6,8,10,14,16,19,22,28,31]
# Stable site and commander IDs carry their existing rewards and unlocks.
# Windows stretches the original fort layout around Meridian, rather than
# reassigning named forts around the perimeter. Hollow stays as the starter.
const FORT_LAYOUT_EPOCH := 1
const WINDOWS_FORT_LAYOUT := [2,6,8,10,14,16,19,22,28,31]
const WINDOWS_FORT_STRETCH := 2.0
const HUB_MAP := Vector2(0, SIDE_METERS * 0.5)
const SITE_SPAWNS := [Vector2(0,-25),Vector2(-6,-13),Vector2(7,13),Vector2(-8,24)]
## Fixed open-ground spots for searchers away from fortress, town and road traffic.
## Save IDs are explicit; keep them when changing an anchor or reordering this list.
const FRONTIER_POSTS := [
	[31000,Vector2(-465,6425)], [31001,Vector2(650,5660)], [31002,Vector2(-300,7035)],
	[31003,Vector2(-395,990)], [31004,Vector2(-1195,2960)], [31005,Vector2(448,3670)],
	[31006,Vector2(-256,452)], [31007,Vector2(-1800,2530)], [31008,Vector2(-2230,6610)],
	[31009,Vector2(1250,8180)], [31010,Vector2(-666,8510)],
]
# An authored stop on the otherwise sparse forest leg south of Meridian.
const FOREST_SCOUT_ID := 31011
const FOREST_SCOUT_MARKER := Vector2(69.0,6162.0)
const FOREST_SCOUT_SPOTS := [Vector2(72.0,6176.5),Vector2(86.0,6192.5)]
const WANDERING_PATROL_ID_START := 32000
# Sparse authored cells in both terrain layouts; IDs are permanent save keys,
# independent of the cell. Keep the bands separated by more than a view ring.
const FRONTIER_BAND_CELLS := {
	Vector2i(15,43): 39000, Vector2i(52,22): 39001, Vector2i(27,60): 39002,
}
const FRONTIER_BAND_SIZE := 15
const PATROL_APPEARANCE_RADIUS := 143.0
# A queued guard can replace a distant slot, not a live local patrol.
# Leave a buffer between combat activation and distance-based eviction.
const FORT_REBALANCE_RADIUS := PATROL_APPEARANCE_RADIUS+8.0

const EXCHANGE_STREET := Vector2(0,118)
const HUB_LINKS := [[36,9],[36,11],[36,12],[36,34],[36,16],[36,13],[36,10]]
const POIS := [
	["HOLLOW OUTPOST", Vector2(0, 1050), "outpost"],
	["VESPER HIVE", Vector2(942, 352), "village"],
	["PRISM WATCH", Vector2(-3410, 1110), "outpost"],
	["BRINE VAULT", Vector2(923, 1080), "village"],
	["CROWN SPINES", Vector2(-970, 990), "anomaly"],
	["UMBER HARVEST", Vector2(1000, 1615), "village"],
	["THE SILICA GATE", Vector2(-3390, 3480), "outpost"],
	["VERMILLION CHAPEL", Vector2(-1950, 2700), "village"],
	["LACUNA RELAY", Vector2(3380, 1100), "outpost"],
	["FUNGAL SPIRE", Vector2(-910, 3400), "anomaly"],
	["DROWNED ARRAY", Vector2(3430, 3540), "outpost"],
	["CINDER NEST", Vector2(240, 4730), "village"],
	["BREATHING STONES", Vector2(-1110, 5480), "anomaly"],
	["VESSEL'S REST", Vector2(-2500, 4950), "village"],
	["THE RED PERCH", Vector2(3450, 6360), "outpost"],
	["LATTICE TEMPLE", Vector2(-4390, 1170), "anomaly"],
	["GHOSTLIGHT STOOP", Vector2(0, 6300), "outpost"],
	["HELIX SPOOR", Vector2(4410, 3930), "anomaly"],
	["TINCTURE HIVE", Vector2(-4360, 5900), "village"],
	["MOLTEN OBSERVATORY", Vector2(3440, 8890), "outpost"],
	["THE ANTLER GARDEN", Vector2(-2900, 7290), "anomaly"],
	["GLASS EYE", Vector2(840, 7620), "anomaly"],
	["ASH-MOON TERMINAL", Vector2(0, 8890), "outpost"],
	["FARLIGHT COLONY", Vector2(2250, 8840), "village"],
	["SUNDROP FAULT", Vector2(-4330, 9270), "anomaly"],
	["BLACK HALO", Vector2(4360, 9300), "anomaly"],
	["RIVEN SCAR", Vector2(-2490, 1290), "anomaly"],
	["SHIVERING GATE", Vector2(2500, 2040), "anomaly"],
	["BELOW-NINE STAIRS", Vector2(-3440, 6260), "outpost"],
	["THE CHROMATIC WELL", Vector2(2870, 5050), "anomaly"],
	["AXIOM RIDGE", Vector2(3210, 7540), "anomaly"],
	["BURNT VEIL", Vector2(-3400, 8870), "outpost"],
	["KEEL SINK", Vector2(-400, 2040), "anomaly"],
	["PULSE SHRINE", Vector2(430, 3090), "anomaly"],
	["TWIN VESICLES", Vector2(985, 6300), "village"],
	["CROWN OF SILT", Vector2(-2440, 8700), "anomaly"],
	[ShipIdentity.EXCHANGE, HUB_MAP, "base"],
]
const LINKS := [
	[0,1],[0,2],[1,2],[1,3],[2,4],[3,5],[4,6],[6,7],[5,8],[7,9],[8,10],[9,11],[10,11],[11,12],
	[12,13],[11,14],[6,5],[6,26],[26,15],[7,28],[28,18],[8,27],[27,16],[16,17],[10,29],[29,17],[29,19],
	[19,30],[30,25],[25,23],[14,34],[14,19],[13,18],[18,20],[20,24],[20,35],[35,24],[35,22],
	[12,31],[31,20],[31,34],[34,21],[21,22],[21,23],[32,6],[32,5],[33,8],[33,9]
]
const BASINS := [
	Vector4(1180, 615, 229, 318), Vector4(-740, 1910, 420, 300),
	Vector4(930, 3350, 428, 730), Vector4(-1490, 5920, 320, 243),
	Vector4(-1900, 3860, 530, 740), Vector4(1960, 7300, 410, 530),
	Vector4(-1610, 9180, 370, 525), Vector4(2220, 3800, 402, 425),
]
# Windows-only outer shelf features. Place the larger landforms in the
# broad spaces beyond the original Basin and the settlement/relay pads.
# Each peak is [x, northing, radius, rise]; each lake is [x, northing, rx, ry].
const FRONTIER_PEAKS := [
	Vector4(-9500,1740,560,248), Vector4(-9400,7550,530,212),
	Vector4(-7530,13820,650,285), Vector4(-6220,-4230,590,245),
	Vector4(9400,1250,630,260), Vector4(9510,7480,590,232),
	Vector4(6500,14020,660,288), Vector4(3200,-4520,460,198),
]
const FRONTIER_BASINS := [
	Vector4(-9500,4200,360,570), Vector4(-9400,12400,440,530),
	Vector4(-8350,-4470,570,365), Vector4(9300,-950,570,510),
	Vector4(9400,9650,490,600), Vector4(1390,14500,640,440),
]
# Keep the original survey datum for existing road/site elevations.
# Native terrain and the Web horizon relocate the physical peak below.
const MERIDIAN_SURVEY_PEAK := Vector4(320,5300,650,385)
const MERIDIAN_VISIBLE_PEAK := Vector2(1510,5790)
const PEAKS := [
	Vector4(-760, 720, 600, 305), Vector4(870, 780, 605, 284),
	Vector4(-1760, 1550, 750, 480), Vector4(1840, 1400, 665, 415),
	Vector4(-2330, 3280, 650, 510), Vector4(2440, 3020, 645, 570),
	Vector4(-1440, 4400, 620, 380), Vector4(2510, 4770, 700, 495),
	MERIDIAN_SURVEY_PEAK, Vector4(-2220, 5800, 750, 455),
	Vector4(-3970, 1970, 940, 610), Vector4(4090, 5640, 800, 530),
	Vector4(-3620, 7500, 990, 775), Vector4(3160, 8180, 890, 735),
	Vector4(-2250, 9740, 1160, 670), Vector4(4340, 9770, 760, 680),
	Vector4(-130, 8790, 800, 520), Vector4(760, 6930, 940, 545),
	Vector4(-4560, 4850, 1150, 658), Vector4(4580, 2550, 790, 470),
]
const REGION_NAMES := ["HOLLOW PASS","PRISM BASIN","THE CHITIN REEF","AUBERGINE SHELF","THE BLISTERED SEA","BLACK HALO"]
const BIOME_BASE := [
	Color("#625a52"), Color("#4a4048"), Color("#334f58"), Color("#4f4b54"), Color("#70443a"), Color("#3c3846"),
]
const BIOME_HIGH := [
	Color("#a49784"), Color("#9e7479"), Color("#659499"), Color("#938886"), Color("#b78366"), Color("#797891"),
]
const BIOME_GLOW := [
	Color("#ffb876"), Color("#c486ff"), Color("#7deafb"), Color("#ff8bd4"), Color("#ffc768"), Color("#c8a8ff"),
]
# Rocky profiles authored in [x, south, width, height]. Preserve the y=-0.04 entrance
# floor while making the first exploration direction visibly unlike an Earth biome.
# [east/north map offset, arch span/metres, rise, alignment, depth]
const EROSION_LANDMARKS := [
	[Vector2(246,291), 108.0, 86.0, -0.19, 23.0],
	# The left column used to stand in the HollowÃ¢â‚¬â€œPrism asphalt. Span the
	# lane squarely with both fitted supports on the natural shoulders.
	[Vector2(-847,1081), 157.0, 137.0, PI*.5, 36.0],
	[Vector2(783,2870), 170.0, 99.0, -0.74, 38.0],
	[Vector2(-1174,5588), 178.0, 125.0, 0.42, 42.0],
	[Vector2(1059,7792.5), 148.0, 148.0, -0.904, 31.0],
	[Vector2(4125,9136), 132.0, 113.0, 0.64, 33.0],
]
const ENTRY_LANDMARKS := [
	Vector4(-18, 29, 3.9, 11),Vector4(13, 43, 2.9, 8),Vector4(-22, 88, 6.3, 14),
	Vector4(22, 109, 3.8, 12),Vector4(31, 56, 4.1, 10),Vector4(-38, 128, 4.7, 15),
]
var enemies: Array[CharacterBody3D] = []
var chunks: Dictionary = {}
# Keep the ship's party drawables in the scene tree far beyond normal
# interaction range. Terrain streaming and sentry activation stay unchanged.
const MERIDIAN_PARTY_VIEW_METERS := 12000.0
var _settlement_party_beacons: Node3D
var _party_ship_show := false
var colliders: Dictionary = {}
# Keep only one recently deactivated shot-ring edge. Fine terrain is
# immutable while its chunk is resident, so returning does not need to
# rebuild its triangle collision. Nine 16x16 tiles hold 162 KiB of faces
# plus bounded physics-backed data; active bodies are not in this cache.
const DORMANT_TERRAIN_TILE_LIMIT := 9
var _dormant_terrain: Dictionary[Vector2i, ConcavePolygonShape3D] = {}
var _terrain_samples: Dictionary = {}
# Padded fine grids overlap by three rows along each ordinary tile seam.
# Keep only edge samples from a small run of recently baked walking tiles;
# never cache a mesh, active collider, RNG result, or the whole loaded grid.
const FINE_EDGE_CACHE_TILES := 12
var _fine_edge_heights: Dictionary[Vector2i,Dictionary] = {}
var _flora_collision: Dictionary = {}
# Only dormant shapes count toward this cache; active bodies still own their
# original shapes. The packed face budget excludes physics backend overhead.
const FLORA_DORMANT_TILE_LIMIT := 6
const FLORA_DORMANT_FACE_BYTES := 2 * 1024 * 1024
var _dormant_flora: Dictionary[Vector2i, Array] = {}
var _dormant_flora_face_bytes := 0
var _background_field_cover := false
var _field_cover_job: Dictionary = {}
var _stream_queue: Array[Vector2i] = []
var _background_stream_frame := -1
var _far_canopy: RefCounted
var _far_canopy_allowed := true
var _coarse: Dictionary = {}
var _coarse_queue: Array[Vector2i] = []
var _coarse_cell_cache: Dictionary = {}
# Keep recently displaced seam variants for the scope/ride return path.
# Resident coarse batches are unchanged; the alternate bank has hard limits.
const COARSE_ALTERNATE_CAP := 64
const COARSE_ALTERNATE_BYTES := 512 * 1024
var _coarse_alternate: Dictionary[Vector3i, Array] = {}
var _coarse_alternate_bytes := 0
var _horizon_height_cache: Dictionary[Vector2i,Dictionary] = {}
var _coarse_road_cache: Dictionary = {}
var _coarse_pending_steps: Dictionary = {}
# Only the group currently being sliced keeps temporary lattice samples.
var _coarse_bake_group := Vector2i(-999,-999)
var _coarse_look_octant := -99
var _coarse_look_retick := 0
var wilderness_front_horizon := true
var _coarse_bake_samples: Dictionary = {}
var _dirty_coarse: Dictionary = {}
var _dirty_proxy_groups: Dictionary = {}
var _coarse_focus := Vector2i(-999,-999)
var _graphics_horizon := -1
var _encounter_keys: Dictionary = {}
var _frontier_patrol_seed := -1
var _defeated: Dictionary = {}
var _focus := Vector2i(-999, -999)
var _noise := FastNoiseLite.new()
var _peak_bins: Dictionary = {}
var _basin_bins: Dictionary = {}
var _trail_bins: Dictionary = {}
var _site_bins: Dictionary = {}
var _fort_cells: Dictionary = {}
var _fort_grade_bins: Dictionary = {}
var _legacy_fort_bins: Dictionary = {}
var _legacy_fort_grade_bins: Dictionary = {}
var _legacy_fort_heights: Dictionary = {}
var _fort_damage: Dictionary = {}
var _fort_counts: Dictionary = {}
var _fort_tile_counts: Dictionary = {}
var _fort_sockets: Dictionary = {}
var _fort_live: Dictionary = {}
var _fort_wounds: Dictionary = {}
var _fort_original_counts: Dictionary = {}
var _fort_spawn_tick := 0
var _fort_spawn_present_frame := -1
var _web_next_chunk := 0
var _web_next_coarse := 0
var _commander: CharacterBody3D
var _commander_site := -1
var _commander_hp: Dictionary = {}
var _command_arena: CommandArena
var _command_tower := false
var _command_rooftop := false
var _command_return := Vector3.INF
var _optics_cells: Array[Vector2i] = []
var _retained_pursuers: Dictionary = {}
var _far_pursuit_clock := 0
var _optics_fort_guard: Dictionary = {}
var _site_cells: Dictionary = {}
var _site_heights: PackedFloat32Array
var _sign_links: Dictionary = {}
var _empty: Array = []
var _terrain_mat: ShaderMaterial
var _rain_wetness := 0.0
var _roads: Dictionary = {}
var _paint_junction_cells: Dictionary = {}
var _road_join_index: Dictionary = {}
var _road_grades: Dictionary = {}
var _road_courseways: Dictionary = {}
var _frontier_highway_pads: Dictionary = {}
var _frontier_highway_stops: Dictionary = {}
var _frontier_legacy_split: Dictionary = {}
var _frontier_highway_road_ids: Dictionary = {}
var _frontier_highway_node_count := 0
var _grading_highways := false
var _bore_keepouts: Dictionary = {}
var _bore_course_id := -1
var _tunnels: Array[Dictionary] = []
var _tunnel_bins: Dictionary = {}
var _tunnel_segments: Dictionary = {}
var _road_bends: Dictionary = {}
var _route_bins: Dictionary = {}
var _route_feature_bins: Dictionary = {}
var _route_feature_positions: Array[Vector2] = []
var _proxy_bins: Dictionary = {}
var _proxy_nodes: Dictionary = {}
var _proxy_exclusions: Dictionary = {}
var _near_site: int = -1
var _secured: Dictionary = {}
var _land_meshes: Array[Mesh] = []
var _liner_mesh: BoxMesh
var base: Node3D
var _water_mat: ShaderMaterial
var _offshore_mat: ShaderMaterial
var _water_disturbance := preload("res://scripts/basin_disturbance.gd").new()
var _wilderness_prints := preload("res://scripts/wilderness_footprints.gd").new()
var _wood: StandardMaterial3D
var _stone: StandardMaterial3D
var _roof: StandardMaterial3D
var _trim: StandardMaterial3D
var _lamp: StandardMaterial3D
var _trail_mat: StandardMaterial3D
const BasinFlora = preload("res://scripts/basin_flora.gd")
const WildernessScree = preload("res://scripts/wilderness_scree.gd")
const WildernessFronds = preload("res://scripts/wilderness_fronds.gd")
const WildernessShortGrass = preload("res://scripts/wilderness_short_grass.gd")
const WildernessWind = preload("res://scripts/wilderness_wind.gd")
const WILD_BRUSH_CAP := 45
const WILD_BRUSH_TAG := "WildernessBrush"
var _wild_brush_meshes: Array[ArrayMesh] = []
var _wilderness_exclusion := Rect2()
var _wilderness_surface_depth := true
var _wilderness_canopy_shadows := true
const MeridianMosaic := preload("res://scripts/meridian_plant_mosaic.gd")
var _meridian_mosaic_meshes: Array[Mesh] = []
var _flora_species := BasinFlora.new()
const UNDERGROWTH_RATIOS := [1.0,.66,.38]
const UNDERGROWTH_RANGES := [184.0,145.0,105.0]
const FIELD_COVER_PREFIX := "BasinGroundFill"
const LEGACY_FIELD_COVER_CAP := 630
const FIELD_COVER_CAP := 1260
const FIELD_COVER_SLICE_US := 2800
const FIELD_COVER_CLEARANCE := 12.0
const FIELD_COVER_STAGE_DISTANCE := 272.0
const FIELD_COVER_FINISH_DISTANCE := 224.0
const WEB_FIELD_COVER_CAP := 840
const ORIGINAL_CANOPY_CAP := 16
const CANOPY_CAP := 48
const UNDERSTORY_CAP := 112
const FIELD_COVER_REFERENCE := Vector2(333.38,4994.35)
const LEGACY_FIELD_COVER_STEP := 3.35
const FIELD_COVER_STEP := 2.35
const WEB_FIELD_COVER_STEP := 2.75
# Give the two recorded sparse sites an additional density tier, while
# keeping web geometry bounded and leaving solid vegetation untouched.
const FOOTHILL_COVER_REFERENCE := Vector2(-856.9,3890.69)
const FOOTHILL_COVER_STEP := 2.05
const FOOTHILL_COVER_CAP := 1680
const WEB_FOOTHILL_COVER_STEP := 2.40
const WEB_FOOTHILL_COVER_CAP := 1120
var _undergrowth_quality := 0

var _undergrowth_mesh: Array[Mesh] = []
var _growth_mesh: Array[Mesh] = []
var _field_cover_meshes: Array[Mesh] = []
var _growth_faces: Array[PackedVector3Array] = []
var _growth_mat: StandardMaterial3D
var _glow_pin_mesh: Mesh
var _rng := RandomNumberGenerator.new()
var _structure_groups: Dictionary = {}
var _structure_bits: Array = []
var _building: Node3D
# Authored route wayfinding depends only on the road index and map mode.
var _relay_wayfinding_mode := -1
var _relay_wayfinding_pairs: Array[Vector2] = []
var _relay_wayfinding_cells: Dictionary = {}

var defer_initialization := false
var initialized := false

func _ready() -> void:
	if _frontier_patrol_seed<0:
		var roster := RandomNumberGenerator.new()
		roster.randomize()
		_frontier_patrol_seed = roster.randi()
	add_to_group(&"frontier_ground")
	if not defer_initialization:
		initialize()

func initialize(yield_frames: bool=false,stage_ship := false) -> void:
	if initialized:
		return
	_noise.seed = 427129
	_noise.frequency = 0.0068
	_noise.fractal_octaves = 3
	if yield_frames:
		if OS.has_feature("web") and load_web_index():
			print("CRACKSHOT WEB BOOT: loaded baked Basin index")
		else:
			await _index_landscape(true)
		await get_tree().process_frame
	else:
		_index_landscape()
	if not legacy_overworld_structures:
		_hide_retired_skyline()
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = GroundShader
	_terrain_mat.set_shader_parameter(&"rain_wetness",_rain_wetness)
	RenderingServer.global_shader_parameter_set(&"crackshot_wilderness_wetness",_rain_wetness)
	SURFACES.finish(_terrain_mat,&"fractured_rock",.35,.26)
	_terrain_mat.set_shader_parameter(&"surface_ash_material_id",SURFACES.id(&"dry_clay"))
	_terrain_mat.set_shader_parameter(&"surface_dry_sand_id",SURFACES.id(&"rippled_sand"))
	_terrain_mat.set_shader_parameter(&"surface_wet_sand_id",SURFACES.id(&"wet_tidal_sand"))
	var region_slots := PackedInt32Array()
	# One flat and one rocky texture per existing ecological province.
	for key: StringName in [&"dry_clay", &"layered_rock", &"puddled_clay", &"sheared_sandstone",
		&"salt_pan", &"mud_rock", &"swamp_silt", &"shale_gravel",
		&"tar_shale", &"volcanic_scoria", &"wind_snow", &"snowy_rock"]:
		region_slots.append(SURFACES.id(key))
	_terrain_mat.set_shader_parameter(&"region_surface_ids",region_slots)
	_terrain_mat.set_shader_parameter(&"use_region_surfaces",true)
	_terrain_mat.set_shader_parameter(&"stone_albedo",STONE_ALBEDO)
	_terrain_mat.set_shader_parameter(&"ash_albedo",ASH_ALBEDO)
	for i in 2:
		var mesh := BoxMesh.new()
		var material := _mat(Color.WHITE,0.77)
		material.vertex_color_use_as_albedo = true
		if i == 1:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.material = material
		_land_meshes.append(mesh)
	var liner := ShaderMaterial.new()
	liner.shader = FIELD_FINISH
	liner.set_shader_parameter(&"exterior_cohesion",true)
	SURFACES.finish(liner,&"streaked_slabs",.38,.24)
	liner.set_shader_parameter(&"finish",2)
	liner.set_shader_parameter(&"instanced_color",true)
	_liner_mesh = BoxMesh.new()
	_liner_mesh.size = Vector3.ONE
	_liner_mesh.material = liner
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = preload("res://shaders/basin_water.gdshader")
	_water_mat.set_shader_parameter(&"coast_edge_x",-HALF)
	_water_mat.render_priority = -2

	_wood = _mat(Color("#6f5265"),0.95)
	_stone = _mat(Color("#55425b"),0.95)
	_roof = _mat(Color("#382c50"),0.84)
	_trim = _mat(Color("#a99590"),0.89)
	_lamp = _mat(Color("#ffd6a6"),0.7)
	_lamp.emission_enabled = true
	_lamp.emission = Color("#ffab74")
	_lamp.emission_energy_multiplier = 0.76
	_trail_mat = _mat(Color("#7f5876"),1.0)
	if yield_frames:
		print("CRACKSHOT WEB BOOT: Basin materials ready")
		await get_tree().process_frame
	_create_growth_meshes()
	if yield_frames:
		print("CRACKSHOT WEB BOOT: Basin plant meshes ready")
		await get_tree().process_frame
	for i in _growth_mesh.size():
		_growth_faces.append(_growth_mesh[i].get_faces() if i<6 else _flora_species.trunks[i-6])
	_build_boundaries()
	_build_offshore_water()
	base = MeridianBase.new()
	base.position = _world(HUB_MAP,height_at(HUB_MAP)+MeridianBase.FLIGHT_RISE)
	add_child(base)
	if stage_ship:
		await base.build(func() -> Array: return enemies,true)
	else:
		base.build(func() -> Array: return enemies)
	_settlement_party_beacons=preload("res://scripts/party_settlement_beacons.gd").new()
	_settlement_party_beacons.name="SettlementPartyBeacons"
	add_child(_settlement_party_beacons)
	var points:Array[Vector3]=[]
	if legacy_overworld_structures and windows_expansion_enabled():
		for site:Dictionary in preload("res://scripts/friendly_frontier.gd").sites():
			var point:Vector2=site["position"]
			points.append(_world(point,height_at(point)+6.0))
	var ship_launches:Array[Vector3]=[]
	var hub:Node3D=base._new_hub
	if is_instance_valid(hub):
		# Preserve the three distant roof lantern displays. The named
		# festival showpiece now rides the shared performance lift.
		for foot:Vector3 in [Vector3(-93,hub.PORT_ROOF_Y,-57),Vector3(91,22.64,-57),Vector3(-82,hub.PORT_ROOF_Y,56)]:
			var source:=_add_meridian_festival_lantern(hub,foot)
			ship_launches.append(_settlement_party_beacons.to_local(source.global_position))
	_settlement_party_beacons.build(points,ship_launches)
	initialized = true
	var mode := int(windows_expansion_enabled())
	var canopy_path := "res://generated/basin_canopy_%d.cslod" % mode
	if FileAccess.file_exists(canopy_path):
		var candidate := preload("res://scripts/basin_far_canopy.gd").new()
		if candidate.load_asset(canopy_path,mode):
			_far_canopy = candidate
	if yield_frames:
		print("CRACKSHOT WEB BOOT: Meridian base assembled")

func _add_meridian_festival_lantern(hub:Node3D,foot:Vector3) -> Node3D:
	var lantern:=Node3D.new()
	lantern.name="FestivalLantern"
	hub.add_child(lantern,true)
	lantern.position=foot
	var brass:=StandardMaterial3D.new()
	brass.albedo_color=Color("#b48555")
	brass.metallic=.48
	brass.roughness=.55
	var glow:=StandardMaterial3D.new()
	glow.albedo_color=Color("#ffdf9b")
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var plinth:=MeshInstance3D.new()
	plinth.name="LanternPlinth"
	var base_mesh:=BoxMesh.new()
	base_mesh.size=Vector3(1.25,.22,1.25)
	plinth.mesh=base_mesh
	plinth.material_override=brass
	lantern.add_child(plinth)
	plinth.position.y=.11
	var lantern_body:=MeshInstance3D.new()
	lantern_body.name="LanternGem"
	var gem:=PrismMesh.new()
	gem.size=Vector3(.75,1.30,.75)
	lantern_body.mesh=gem
	lantern_body.material_override=glow
	lantern_body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern.add_child(lantern_body)
	lantern_body.position.y=.87
	var wreath:=MeshInstance3D.new()
	wreath.name="LanternWreath"
	var ring:=TorusMesh.new()
	ring.inner_radius=.48
	ring.outer_radius=.56
	ring.rings=24
	ring.ring_segments=6
	wreath.mesh=ring
	wreath.material_override=brass
	lantern.add_child(wreath)
	wreath.position.y=1.42
	var origin:=Node3D.new()
	origin.name="CelebrationOrigin"
	lantern.add_child(origin)
	origin.position.y=1.65
	return origin

func sync_meridian_festival_origins() -> void:
	# The arena rotates the assembled station after world initialization.
	# Re-anchor decorative origins once the final station transform is set.
	if not is_instance_valid(_settlement_party_beacons) or not is_instance_valid(base):
		return
	var hub:Node3D=base._new_hub
	if not is_instance_valid(hub):
		return
	var lanterns:Array[Node]=hub.find_children("FestivalLantern*","Node3D",false,false)
	for i in mini(lanterns.size(),_settlement_party_beacons.meridian_celebrations.size()):
		var source:Node3D=lanterns[i].get_node("CelebrationOrigin")
		var at:Vector3=_settlement_party_beacons.to_local(source.global_position)
		_settlement_party_beacons._meridian_launches[i]=at
		_settlement_party_beacons.meridian_celebrations[i].position=at

func update_settlement_party_beacons(phase:float,strength:float,delta:float,clip:float,observer:=Vector3.INF) -> void:
	if is_instance_valid(_settlement_party_beacons):
		var local_observer:Vector3=_settlement_party_beacons.to_local(observer) if observer.is_finite() else Vector3.INF
		_settlement_party_beacons.tick(phase,strength,delta,clip,local_observer)
	if is_instance_valid(base) and is_instance_valid(base._new_hub):
		var hub:Node3D=base._new_hub
		_party_ship_show=strength>0.0 or hub._rainbow_active or hub._party_ball_rise>0.0 or hub._party_hatch_open>0.0

func spawn_at_base() -> Vector3:
	return base.to_global(MeridianBase.SPAWN_OFFSET)

func warm_base() -> void:
	if not OS.has_feature("web") or _focus!=_cell(_map(spawn_at_base())):
		update_view(spawn_at_base(),false)

func warm_web_spawn(at: Vector3) -> void:
	var center := _cell(_map(at))
	for y in range(-WALK_RADIUS,WALK_RADIUS+1):
		for x in range(-WALK_RADIUS,WALK_RADIUS+1):
			var key := center+Vector2i(x,y)
			if not _valid_cell(key):
				continue
			_ensure_chunk(key)
			_set_collision(key,true)
			_set_flora_collision(key,true)
			await get_tree().process_frame
	# The walking ring is already installed. Enqueue the rest without
	# streaming extra outside work ahead of the interactive title.
	_web_next_chunk = Time.get_ticks_msec()+150
	_web_next_coarse = Time.get_ticks_msec()+220
	update_view(at,false)

## Stage normal defender sockets while Continue or the atlas still covers
## the destination. Positions, IDs, active radius and counts remain unchanged.
func prewarm_fortress_checkpoint(at: Vector3, keep_going := Callable(), staged_guards: Array[String] = []) -> bool:
	if not legacy_overworld_structures:
		return true
	var mapped := _map(at)
	var center := _cell(mapped)
	var near_fort := false
	for y in range(-WALK_RADIUS,WALK_RADIUS+1):
		for x in range(-WALK_RADIUS,WALK_RADIUS+1):
			var key := center+Vector2i(x,y)
			if colliders.has(key) and int(_fort_tile_counts.get(key,0))>0:
				var origin := _origin(key)
				var closest := mapped.clamp(origin,origin+_cell_extent(key))
				if mapped.distance_squared_to(closest)<=FORT_PREWARM_RADIUS*FORT_PREWARM_RADIUS:
					near_fort = true
					break
		if near_fort:
			break
	if not near_fort:
		return true
	# Same 2+2+1 present-frame slices; up to the normal destination cap.
	for step in 28:
		await get_tree().process_frame
		if keep_going.is_valid() and not keep_going.call():
			return false
		if _stream_fort_garrison(at,center,true,staged_guards)==0:
			break
	return true


## Prebuild the destination walking ring while the atlas is still visible.
## The ordinary update immediately before relocation remains the authority
## for ownership, collision, and guards. Never move the rider onto an empty tile.
func prepare_travel_ground(at: Vector3, keep_going: Callable, include_defenders := false) -> bool:
	var center := _cell(_map(at))
	var pending: Array[Vector2i] = []
	for y in range(-WALK_RADIUS,WALK_RADIUS+1):
		for x in range(-WALK_RADIUS,WALK_RADIUS+1):
			var key := center+Vector2i(x,y)
			if _valid_cell(key) and (not chunks.has(key) or not colliders.has(key) or
				(not _flora_collision.has(key) and not chunks[key].get_meta(&"growth_collision",[]).is_empty())):
				pending.append(key)
	# Build the landing tile first, followed by the neighboring walk ring.
	pending.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return (a-center).length_squared()<(b-center).length_squared())
	var staged: Array[Vector2i] = []
	for key: Vector2i in pending:
		await get_tree().process_frame
		if not keep_going.call():
			_cancel_travel_staging(staged,[])
			return false
		if not chunks.has(key):
			staged.append(key)
		_ensure_chunk(key)
		_set_collision(key,true)
		_set_flora_collision(key,true)
	var staged_guards: Array[String] = []
	if include_defenders:
		if not await prewarm_fortress_checkpoint(at,keep_going,staged_guards) or \
				not await _prepare_atlas_horizon(center,keep_going):
			_cancel_travel_staging(staged,staged_guards)
			return false
	return true

## A distant Atlas jump releases many fine tiles together. Precompute
## the variants that will fill the old cutouts while the Atlas is still
## up, without changing the current meshes or the destination ready gate.
func _prepare_atlas_horizon(center: Vector2i,keep_going: Callable) -> bool:
	if not windows_expansion_enabled():
		return keep_going.call()
	const ATLAS_HORIZON_CELLS := COARSE_ALTERNATE_CAP+(VIEW_RADIUS*2+1)*(VIEW_RADIUS*2+1)
	var target_group := _coarse_key(center)
	var horizon := _effective_horizon_radius()
	var owned := {}
	var affected := _dirty_coarse.duplicate()
	for tile: Vector2i in chunks:
		var distance := (tile-center).abs()
		if maxi(distance.x,distance.y)<=VIEW_RADIUS+1 or tile in _optics_cells:
			owned[tile] = true
			continue
		for dy in range(-1,2):
			for dx in range(-1,2):
				var group := _coarse_key(tile+Vector2i(dx,dy))
				if _coarse.has(group):
					affected[group] = true
	var pending: Array[Vector3i] = []
	for group: Vector2i in affected:
		var offset := (group-target_group).abs()
		if maxi(offset.x,offset.y)>horizon or not _coarse.has(group):
			continue
		var existing: Dictionary = _coarse_cell_cache.get(group,{})
		var base_cell := group*COARSE_GROUP_SIZE
		for y in COARSE_GROUP_SIZE:
			for x in COARSE_GROUP_SIZE:
				var key := base_cell+Vector2i(x,y)
				if owned.has(key) or not _valid_cell(key):
					continue
				var mask := _coarse_ownership_mask(key,owned)
				var lookup := Vector3i(key.x,key.y,mask)
				var payload: Array = existing.get(key,[])
				if (payload.is_empty() or payload[0]!=mask) and not _coarse_alternate.has(lookup):
					pending.append(lookup)
	var cursor := 0
	var budget := mini(pending.size(),ATLAS_HORIZON_CELLS)
	var last_group := Vector2i(-999,-999)
	var samples: Dictionary = {}
	while cursor<budget:
		await get_tree().process_frame
		if not keep_going.call():
			return false
		var began := Time.get_ticks_usec()
		for _i in COARSE_BAKE_CELLS_PER_STEP:
			var lookup := pending[cursor]
			var key := Vector2i(lookup.x,lookup.y)
			var group := _coarse_key(key)
			if group!=last_group:
				last_group = group
				samples = {COARSE_ATLAS_OWNERSHIP:owned}
			var entry := _bake_coarse_cell(key,_origin(group*COARSE_GROUP_SIZE),lookup.z,samples)
			if chunks.has(key):
				# The fine tile still covers this cutout. Its unused slot
				# in the existing group's 64-cell cache can hold the
				# prepared variant without changing a visible surface.
				var cache: Dictionary = _coarse_cell_cache.get_or_add(group,{})
				cache[key] = entry
			else:
				# A visible coarse cell keeps its current cached variant.
				_remember_coarse_alternate(lookup,entry)
			cursor += 1
			if cursor>=budget or Time.get_ticks_usec()-began>=COARSE_BAKE_BUDGET_USEC:
				break
	return keep_going.call()

func _cancel_travel_staging(staged: Array[Vector2i], staged_guards: Array[String]) -> void:
	# Roll back only actors and tiles this uncommitted travel set up. A
	# pre-existing guard belongs to the old view and must not be recycled.
	for id: String in staged_guards:
		_drop_fort_guard(id,false)
	for key: Vector2i in staged:
		if chunks.has(key):
			_forget_chunk(key)


func _mat(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _world(pos: Vector2, h: float = 0.0) -> Vector3:
	return Vector3(pos.x, h, NORTH - pos.y)

func _map(at: Vector3) -> Vector2:
	return Vector2(at.x, NORTH - at.z)

## -1 uses the runtime platform; 0/1 explicitly select the size for headless tests.
## Select before initializing the map so caches and boundaries have one topology.
# Historical layouts remain callable only from explicitly invoked regression scripts.
# A normal game launch never enables this compatibility path.
var legacy_overworld_structures := _legacy_frontier_fixture_requested()
var expansion_mode := -1

static func _legacy_frontier_fixture_requested() -> bool:
	if OS.get_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")!="1":
		return false
	var args := OS.get_cmdline_args()
	for i in range(args.size()-1):
		if args[i] not in ["--script","-s"]:
			continue
		var path := args[i+1].replace("\\","/").simplify_path()
		var repository_test := path.begins_with("res://tests/") or path.contains("/tests/")
		# Native release runners may use a commit-verified fixture copied
		# outside the repository. Require their explicit test-only argument.
		var isolated_test := OS.get_cmdline_user_args().has("--crackshot-legacy-fixture")
		return path.ends_with(".gd") and (repository_test or isolated_test)
	return false

func overworld_site_visible(index: int) -> bool:
	return index>=0 and index<POIS.size() and (legacy_overworld_structures or index==HUB_SITE or POIS[index][2]=="anomaly")

# Use this only when migrating one pre-fortress save. Meridian, road-level
# saves and permanent terrain stay put; vanished high floors get dry footing.
func recover_retired_overworld_checkpoint(at: Vector3) -> Vector3:
	if legacy_overworld_structures or not contains_position(at):
		return at
	var mapped := _map(at)
	if mapped.distance_squared_to(HUB_MAP)<400.0*400.0:
		return at
	var ground := _rendered_height(mapped)
	if at.y-ground<2.75:
		return at
	return _world(mapped,ground+.10) if ground>WATER_LEVEL+.25 else spawn_at_base()


func windows_expansion_enabled() -> bool:
	return (OS.has_feature("windows") and not OS.has_feature("web")) if expansion_mode<0 else expansion_mode==1

## Legacy coordinates remain useful for old routes and freeform saves, but
## all physical landmarks and destination markers use the selected layout.
static func layout_site(index: int,expanded: bool) -> Vector2:
	var old: Vector2 = POIS[index][1]
	if not expanded or not WINDOWS_FORT_LAYOUT.has(index):
		return old
	if index==GHOSTLIGHT_SITE:
		return GHOSTLIGHT_WINDOWS_CENTER
	var target := HUB_MAP+(old-HUB_MAP)*WINDOWS_FORT_STRETCH
	return Vector2(_snap_layout_axis(old.x+HALF,target.x+HALF)-HALF,
		_snap_layout_axis(old.y,target.y))

# Translate by whole tiles (including the separately anchored east/south
# band) so local defender socket IDs retain their legacy tile-relative slots.
static func _snap_layout_axis(old: float,target: float) -> float:
	var origin := SIDE_METERS if target>SIDE_METERS else 0.0
	var phase := fposmod(old,CELL)
	return origin+roundf((target-origin-phase)/CELL)*CELL+phase

func site_map(index: int) -> Vector2:
	return layout_site(index,windows_expansion_enabled())

func _legacy_fort_at(p: Vector2) -> int:
	return _legacy_fort_in_cell(p,_cell(p)) if not _legacy_fort_bins.is_empty() else -1

func _legacy_fort_in_cell(p: Vector2,key: Vector2i) -> int:
	if _legacy_fort_bins.is_empty():
		return -1
	for index: int in _legacy_fort_bins.get(key,_empty):
		var offset: Vector2 = (p-Vector2(POIS[index][1])).abs()
		if maxf(offset.x,offset.y)<=FORT_HALF:
			return index
	return -1

## Previously valid saves on demolished roofs or walls now continue on the
## remaining terrain at the same X/Z. Saved positions outside retired
## footprints, including the live forts, never enter this migration.
func relocate_legacy_checkpoint(at: Vector3) -> Vector3:
	if not windows_expansion_enabled() or _legacy_fort_at(_map(at))<0:
		return at
	return _world(_map(at),_rendered_height(_map(at))+.08)

# Modern saves use absolute world positions. Recover only checkpoints
# in the retired Windows Ghostlight footprint; do not drop someone from
# an old deck or wall into air, or shift a freeform Basin pin.
func relocate_previous_ghostlight_checkpoint(at: Vector3) -> Vector3:
	if not windows_expansion_enabled():
		return at
	var mapped := _map(at)
	var offset := (mapped-GHOSTLIGHT_PREVIOUS_WINDOWS_CENTER).abs()
	if maxf(offset.x,offset.y)>FORT_HALF:
		return at
	var gate := route_endpoint(GHOSTLIGHT_SITE,HUB_MAP)
	var approach := gate+site_map(GHOSTLIGHT_SITE).direction_to(gate)*15.0
	return _world(approach,_rendered_height(approach)+.08)

func map_bounds() -> Rect2:
	return Rect2(-SIDE_METERS,-HALF,SIDE_METERS*2.0,SIDE_METERS*2.0) if windows_expansion_enabled() else Rect2(-HALF,0.0,SIDE_METERS,SIDE_METERS)

## Low-resolution survey of the actual playable map for the title globe.
## This samples the same terrain, water and pigment inputs used in gameplay;
## it does not instantiate or retain any additional terrain chunks.
const TITLE_SURVEY_RESOLUTION := 48
const TITLE_SURVEY_SLICE_USEC := 6000
var _title_survey: ImageTexture
var _title_survey_bounds: Rect2

func title_survey_texture() -> ImageTexture:
	var bounds := map_bounds()
	if _title_survey!=null and bounds==_title_survey_bounds:
		return _title_survey
	var image := Image.create_empty(TITLE_SURVEY_RESOLUTION,TITLE_SURVEY_RESOLUTION,false,Image.FORMAT_RGB8)
	for y in TITLE_SURVEY_RESOLUTION:
		_paint_title_survey_row(image,bounds,y)
	return _publish_title_survey(image,bounds)

func prewarm_title_survey() -> void:
	var bounds := map_bounds()
	if _title_survey!=null and bounds==_title_survey_bounds:
		return
	var image := Image.create_empty(TITLE_SURVEY_RESOLUTION,TITLE_SURVEY_RESOLUTION,false,Image.FORMAT_RGB8)
	var deadline := Time.get_ticks_usec()+TITLE_SURVEY_SLICE_USEC
	for y in TITLE_SURVEY_RESOLUTION:
		_paint_title_survey_row(image,bounds,y)
		if Time.get_ticks_usec()>=deadline:
			await get_tree().process_frame
			deadline = Time.get_ticks_usec()+TITLE_SURVEY_SLICE_USEC
	_publish_title_survey(image,bounds)

func _paint_title_survey_row(image: Image,bounds: Rect2,y: int) -> void:
	for x in TITLE_SURVEY_RESOLUTION:
		var pos := bounds.position+bounds.size*Vector2(float(x),float(y))/float(TITLE_SURVEY_RESOLUTION-1)
		var cell := _cell(pos)
		var height := _height_sample(pos,cell)
		var ground := _ground_color(pos,height,cell)
		ground.a = 1.0
		# High terrain cannot enter the water tint branch. Skip the
		# detailed depth lookup for those samples.
		if height<WATER_LEVEL+.25 and _water_depth(pos,cell)>0.0:
			ground = ground.lerp(Color("#416672"),.72)
		else:
			var a := height_at(pos+Vector2(110,-110))
			ground *= clampf(1.11+(height-a)*.003,.69,1.34)
		image.set_pixel(x,y,ground)

func _publish_title_survey(image: Image,bounds: Rect2) -> ImageTexture:
	# Publish all samples at once: the title never shows a partial map.
	_title_survey = ImageTexture.create_from_image(image)
	_title_survey_bounds = bounds
	return _title_survey

func map_area_sq_miles() -> int:
	return 160 if windows_expansion_enabled() else 40

const EXTENSION_CELLS := 40

func _grid_min() -> int:
	return -EXTENSION_CELLS if windows_expansion_enabled() else 0

func _grid_max() -> int:
	return CELLS-1+EXTENSION_CELLS if windows_expansion_enabled() else CELLS-1

func _axis_cell(from_core_start: float) -> int:
	if from_core_start>SIDE_METERS and windows_expansion_enabled():
		return mini(CELLS+floori((from_core_start-SIDE_METERS)/CELL),_grid_max())
	return clampi(floori(from_core_start/CELL),_grid_min(),CELLS-1)

func _cell(p: Vector2) -> Vector2i:
	return Vector2i(_axis_cell(p.x+HALF),_axis_cell(p.y))

func _core_cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(floori((p.x+HALF)/CELL),0,CELLS-1),clampi(floori(p.y/CELL),0,CELLS-1))

func _valid_cell(key: Vector2i) -> bool:
	var lo := _grid_min()
	var hi := _grid_max()
	return key.x>=lo and key.x<=hi and key.y>=lo and key.y<=hi

func _core_key(key: Vector2i) -> bool:
	return key.x>=0 and key.x<CELLS and key.y>=0 and key.y<CELLS

func _axis_origin(index: int) -> float:
	if index>=CELLS:
		return SIDE_METERS+(index-CELLS)*CELL
	return maxf(float(index)*CELL,-HALF) if windows_expansion_enabled() else float(index)*CELL

func _axis_end(index: int) -> float:
	if index<0:
		return float(index+1)*CELL
	if index<CELLS:
		return minf(float(index+1)*CELL,SIDE_METERS)
	return minf(SIDE_METERS+float(index-CELLS+1)*CELL,SIDE_METERS+HALF)

func _origin(key: Vector2i) -> Vector2:
	return Vector2(_axis_origin(key.x)-HALF,_axis_origin(key.y))

func _cell_extent(key: Vector2i) -> Vector2:
	return Vector2(_axis_end(key.x)-_axis_origin(key.x),_axis_end(key.y)-_axis_origin(key.y))

func contains_position(at: Vector3) -> bool:
	var p := _map(at)
	var bounds := map_bounds()
	return p.is_finite() and p.x>=bounds.position.x and p.x<=bounds.end.x and p.y>=bounds.position.y and p.y<=bounds.end.y

func _index_item(bins: Dictionary, lower: Vector2, upper: Vector2, value: Variant) -> void:
	var lo := _cell(lower)
	var hi := _cell(upper)
	for y in range(lo.y, hi.y+1):
		for x in range(lo.x, hi.x+1):
			var key := Vector2i(x,y)
			if not bins.has(key):
				bins[key] = []
			bins[key].append(value)

## The static road/fort index is identical to the native generator and
## contains no live enemies or save data. Runtime generation is a safe fallback
## for local editor launches where no browser package has been baked yet.
func bake_web_index(path: String) -> bool:
	var fields := {}
	for key: StringName in WEB_INDEX_FIELDS:
		fields[String(key)] = get(key)
	var bytes := var_to_bytes(fields)
	var packed := bytes.compress(FileAccess.COMPRESSION_DEFLATE)
	var out := FileAccess.open(path,FileAccess.WRITE)
	if out == null or packed.is_empty():
		return false
	out.store_32(WEB_INDEX_MAGIC)
	out.store_32(bytes.size())
	out.store_buffer(packed)
	out.flush()
	return out.get_error()==OK

func load_web_index(path: String=WEB_INDEX_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_32()!=WEB_INDEX_MAGIC:
		return false
	var length := file.get_32()
	if length<1 or length>24*1024*1024:
		return false
	var packed := file.get_buffer(file.get_length()-8)
	var raw := packed.decompress(length,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=length:
		return false
	var fields: Variant = bytes_to_var(raw)
	if not fields is Dictionary:
		return false
	for key: StringName in WEB_INDEX_FIELDS:
		if not fields.has(String(key)) or typeof(fields[String(key)])!=typeof(get(key)):
			return false
	if (fields["_site_heights"] as PackedFloat32Array).size()!=POIS.size():
		return false
	for key: StringName in WEB_INDEX_FIELDS:
		var value: Variant = fields[String(key)]
		match key:
			&"_tunnels": _tunnels.assign(value)
			&"_route_feature_positions": _route_feature_positions.assign(value)
			_: set(key,value)
	_relay_wayfinding_mode = -1
	return true

func _index_landscape(yield_frames: bool=false) -> void:
	var slice_start := Time.get_ticks_msec()
	for peak: Vector4 in PEAKS:
		var at := Vector2(peak.x, peak.y)
		_index_item(_peak_bins, at-Vector2.ONE*peak.z, at+Vector2.ONE*peak.z, peak)
	for basin: Vector4 in BASINS:
		var at := Vector2(basin.x, basin.y)
		var ext := Vector2(basin.z, basin.w) * 1.14
		_index_item(_basin_bins, at-ext, at+ext, basin)
	if windows_expansion_enabled():
		for peak: Vector4 in FRONTIER_PEAKS:
			var at := Vector2(peak.x,peak.y)
			_index_item(_peak_bins,at-Vector2.ONE*peak.z,at+Vector2.ONE*peak.z,peak)
		for basin: Vector4 in FRONTIER_BASINS:
			var at := Vector2(basin.x,basin.y)
			var ext := Vector2(basin.z,basin.w)*1.14
			_index_item(_basin_bins,at-ext,at+ext,basin)
	for i in POIS.size():
		var at: Vector2 = site_map(i)
		if i in WINDOWS_FORT_LAYOUT and windows_expansion_enabled():
			var legacy: Vector2 = POIS[i][1]
			_index_item(_legacy_fort_bins,legacy-Vector2.ONE*FORT_HALF,legacy+Vector2.ONE*FORT_HALF,i)
			var padding := Vector2.ONE*(FORT_HALF+FORT_MARGIN)
			_index_item(_legacy_fort_grade_bins,legacy-padding,legacy+padding,i)
			_legacy_fort_heights[i] = clampf(_base_height(legacy,_cell(legacy)),8.0,46.0)
		if i in FORT_IDS:
			_index_item(_fort_cells,at-Vector2.ONE*FORT_HALF,at+Vector2.ONE*FORT_HALF,i)
			_index_item(_fort_grade_bins,at-Vector2.ONE*(FORT_HALF+FORT_MARGIN),at+Vector2.ONE*(FORT_HALF+FORT_MARGIN),i)
			# From an overlook, the approach gates still read as architecture,
			# not small colored specks around a single center marker.
			for axis: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				_add_proxy(at+axis*FORT_HALF,i,5)
			for x: float in [-1.0,1.0]:
				for y: float in [-1.0,1.0]:
					_add_proxy(at+Vector2(x,y)*FORT_HALF,i,6)
		var key := _cell(at)
		if not _site_cells.has(key):
			_site_cells[key] = []
		_site_cells[key].append(i)
		var height := _base_height(at,key)
		if i in FORT_IDS:
			# Resist snapping the whole district to a peak; retain mild
			# terraces inside its walls and blend to natural terrain outside.
			height = clampf(height,8.0,46.0)
		_site_heights.append(maxf(WATER_LEVEL+2.0,height))
		var edge_radius := 223.0 if i == HUB_SITE else 111.0
		_index_item(_site_bins, at-Vector2.ONE*edge_radius, at+Vector2.ONE*edge_radius, i)
		_sign_links[i] = []
		_add_proxy(at,i,0)
	_index_trail(Vector2.ZERO,Vector2(0,78))
	_index_trail(HUB_MAP,HUB_MAP+EXCHANGE_STREET)
	# The floating station's ramp exits into a single ground boulevard.
	# Branch only beyond the promenade instead of painting lanes under its
	# columns or sending riders up the side of the hill beneath the deck.
	var hub_end := HUB_MAP+HUB_ROAD_OUTLET
	var hub_split := hub_end+Vector2(0.0,72.0)
	# The deck already connects the ramp to the promenade. Do not paint
	# the isolated road slice on the terrain underneath its apron.
	_index_route_road([hub_end,hub_split],false,false)
	var route_rows: Array = []
	for edge: Array in LINKS+HUB_LINKS:
		var site_a: Vector2 = POIS[edge[0]][1]
		var site_b: Vector2 = POIS[edge[1]][1]
		var a := route_endpoint(edge[0],site_b,true)
		var b := route_endpoint(edge[1],site_a,true)
		if a.distance_squared_to(b)<0.1:
			continue
		var lead_a := _route_throat(edge[0],a,true)
		var lead_b := _route_throat(edge[1],b,true)
		var hub_corner: Array = []
		if edge[0]==HUB_SITE:
			if site_b.y>hub_split.y+500.0 and absf(site_b.x)<123.0:
				a = hub_split
				lead_a = a+Vector2(0.0,100.0)
			else:
				a = hub_end
				var side := signf(site_b.x)
				if is_zero_approx(side):
					side = 1.0
				hub_corner.append(hub_split)
				if site_b.y<hub_split.y:
					hub_corner.append(hub_split+Vector2(side*195.0,94.0))
					lead_a = hub_split+Vector2(side*270.0,-12.0)
				else:
					lead_a = hub_split+Vector2(side*135.0,102.0)
		var leg := _avoid_road_forts(lead_a,lead_b,edge,true)
		var bend := lead_a.lerp(lead_b,0.5)+(lead_b-lead_a).orthogonal().normalized()*minf(43.0,(lead_b-lead_a).length()*0.07)
		var before: Array = [a]+hub_corner
		var after: Array = [b]
		if edge[0] in FORT_IDS:
			before.append(a+a.direction_to(lead_a)*31.0)
		if edge[1] in FORT_IDS:
			after.push_front(b+b.direction_to(lead_b)*31.0)
		var id := route_rows.size()
		route_rows.append([edge,a,b,before,after,leg,bend])
		var outer: Array = before+leg+after
		for i in outer.size()-1:
			_index_bore_keepout(outer[i],outer[i+1],id)
	for i in route_rows.size():
		var row: Array = route_rows[i]
		var edge: Array = row[0]
		var leg: Array = row[5]
		var bend: Vector2 = row[6]
		_bore_course_id = i
		var bored := false
		for k in leg.size()-1:
			bored = _plan_route_tunnels(leg[k],leg[k+1],edge[0]==HUB_SITE or edge[1]==HUB_SITE) or bored
		if leg.size()==2:
			if bored:
				bend = leg[0].lerp(leg[1],.5)
			leg.insert(1,bend)
		var points: Array = row[3]+leg+row[4]
		points = _round_road(points) if not bored else points
		_road_bends[Vector2i(edge[0],edge[1])] = bend
		_road_courseways[Vector2i(edge[0],edge[1])] = PackedVector2Array(points)
		row.append(points)
		_sign_links[edge[0]].append(edge[1])
		_sign_links[edge[1]].append(edge[0])
		if yield_frames and Time.get_ticks_msec()-slice_start>9:
			await get_tree().process_frame
			slice_start = Time.get_ticks_msec()
	_bore_keepouts.clear()
	for i in route_rows.size():
		var points: Array = route_rows[i][7]
		for j in points.size()-1:
			_index_bore_keepout(points[j],points[j+1],i)
	for i in route_rows.size():
		_bore_course_id = i
		var row: Array = route_rows[i]
		var link := Vector2i(row[0][0],row[0][1])
		if link==PRISM_BORE_LINK:
			_plan_surveyed_cut(row[7],PRISM_BORE_START,PRISM_BORE_END,PRISM_BORE_ELEVATIONS,Vector2(1.15,.81))
		elif link==SUNDROP_BORE_LINK:
			_plan_surveyed_cut(row[7],SUNDROP_BORE_START,SUNDROP_BORE_END,SUNDROP_BORE_ELEVATIONS,Vector2(.81,1.10))
		_index_route_road(row[7],row[0][0] in FORT_IDS,row[0][1] in FORT_IDS,Vector2i(row[0][0],row[0][1]) in EAST_RIDGE_LINKS)
		if yield_frames and Time.get_ticks_msec()-slice_start>9:
			await get_tree().process_frame
			slice_start = Time.get_ticks_msec()
	_bore_keepouts.clear()
	_index_legacy_roadside()
	if windows_expansion_enabled():
		if yield_frames:
			await _index_frontier_highways(true)
		else:
			_index_frontier_highways()
	_road_join_index.clear()
	if not legacy_overworld_structures:
		return
	for index: int in FORT_IDS:
		_index_fort_garrison(index)
		_index_fort_skyline(index)
		if yield_frames and Time.get_ticks_msec()-slice_start>9:
			await get_tree().process_frame
			slice_start = Time.get_ticks_msec()

func _index_frontier_highways(yield_frames: bool=false) -> void:
	var layout := Highways.layout(self)
	_frontier_highway_stops = layout.stops
	_frontier_legacy_split = layout.legacy_split
	_frontier_highway_node_count = Highways.START_JUNCTION_ID+layout.nodes.size()
	var routes: Array[Dictionary] = []
	var slice := Time.get_ticks_msec()
	var legacy_id := 0
	for course: PackedVector2Array in _road_courseways.values():
		for i in range(course.size()-1):
			_index_bore_keepout(course[i],course[i+1],legacy_id)
		legacy_id += 1
	for point: Vector2 in layout.pads.values():
		_add_frontier_grade_pad(point,layout.port_levels.get(point,_junction_datum(point)),Highways.PAD_RADIUS)
	for row: Dictionary in layout.rows:
		var points := _round_road(row.points)
		if points.size()<2:
			continue
		var key: Vector2i = row.id
		_road_courseways[key] = PackedVector2Array(points)
		_frontier_highway_road_ids[key] = true
		routes.append({"key":key,"points":points,"start_fort":row.start_fort,"end_fort":row.end_fort})
		for i in range(points.size()-1):
			_index_bore_keepout(points[i],points[i+1],routes.size()+10000)
		if yield_frames and Time.get_ticks_msec()-slice>9:
			await get_tree().process_frame
			slice = Time.get_ticks_msec()
	if yield_frames:
		await _index_highway_intersections(routes,true)
		slice = Time.get_ticks_msec()
	else:
		_index_highway_intersections(routes)
	_grading_highways = true
	for i in routes.size():
		var item: Dictionary = routes[i]
		var key: Vector2i = item.key
		_bore_course_id = i+10001
		_index_route_road(item.points,item.start_fort==key.x,item.end_fort==key.y)
		if yield_frames and Time.get_ticks_msec()-slice>9:
			await get_tree().process_frame
			slice = Time.get_ticks_msec()
	_grading_highways = false
	_bore_keepouts.clear()

func _add_frontier_grade_pad(at: Vector2,height: float,radius: float) -> void:
	var item := Vector4(at.x,at.y,height,radius)
	var extent := Vector2.ONE*radius
	_index_item(_frontier_highway_pads,at-extent,at+extent,item)

func _index_highway_intersections(routes: Array[Dictionary],yield_frames := false) -> void:
	var indexed := {}
	var slice := Time.get_ticks_msec()
	for i in routes.size():
		var points: Array = routes[i].points
		for j in range(points.size()-1):
			var a: Vector2 = points[j]
			var b: Vector2 = points[j+1]
			var visited := {}
			var checked := {}
			var steps := maxi(1,ceili(a.distance_to(b)/63.0))
			for step in steps+1:
				var key := _cell(a.lerp(b,float(step)/steps))
				if visited.has(key):
					continue
				visited[key] = true
				for other: Array in _bore_keepouts.get(key,_empty):
					var id: int = other[0]
					if id>=i+10001:
						continue
					var c: Vector2 = other[1]
					var d: Vector2 = other[2]
					var sig := Vector4(c.x,c.y,d.x,d.y)
					if checked.has(sig):
						continue
					checked[sig]=true
					var hit: Variant = Geometry2D.segment_intersects_segment(a,b,c,d)
					if hit==null:
						continue
					var at: Vector2 = hit
					# All samples on two crossing roads use one survey grade.
					# A legacy lane is authoritative if the junction touches it.
					var pad_key := Vector2i((at/27.0).round())
					if indexed.has(pad_key):
						continue
					indexed[pad_key]=true
					var grade := _height_sample(at,_cell(at)) if id<10000 else _junction_datum(at)
					_add_frontier_grade_pad(at,grade,116.0)
			if yield_frames and Time.get_ticks_msec()-slice>9:
				await get_tree().process_frame
				slice = Time.get_ticks_msec()

func highway_road_goal(waypoint: StringName) -> int:
	# The Atlas prefixes civil pin IDs to keep them distinct from relay
	# unlock IDs. They still select the same physical approach spur.
	var key := StringName(String(waypoint).trim_prefix("friendly_"))
	return _frontier_highway_stops.get(key,-1)

func road_network_inputs() -> Dictionary:
	if _frontier_highway_node_count==0:
		return {"roads":_road_courseways,"count":POIS.size()}
	var roads := {}
	for edge: Vector2i in _road_courseways:
		var key := edge
		if not _frontier_highway_road_ids.has(edge) and has_method(&"site_map"):
			# The preserved old core roads still meet at the *old* grounds.
			# Keep those junctions distinct from the relocated approach
			# roads, or guidance would silently jump across the frontier.
			if call(&"site_map",edge.x).distance_squared_to(POIS[edge.x][1])>1.0:
				key.x = _frontier_highway_node_count+edge.x
			if call(&"site_map",edge.y).distance_squared_to(POIS[edge.y][1])>1.0:
				key.y = _frontier_highway_node_count+edge.y
		var line: PackedVector2Array = _road_courseways[edge]
		if edge==_frontier_legacy_split.get("edge",Vector2i(-1,-1)):
			# This only joins the Atlas topology. The original lane stays
			# at its actual mesh and grade; do not recut it at the tee.
			var cut: int = _frontier_legacy_split.cut
			var split: Vector2 = _frontier_legacy_split.point
			var node: int = _frontier_legacy_split.node
			var before := line.slice(0,cut)
			before.append(split)
			var after := PackedVector2Array([split])
			after.append_array(line.slice(cut))
			roads[Vector2i(key.x,node)] = before
			roads[Vector2i(node,key.y)] = after
		else:
			roads[key] = line
	return {"roads":roads,"count":_frontier_highway_node_count+POIS.size()}

func fort_index_at(p: Vector2) -> int:
	return _fort_index_in_cell(p,_cell(p))

func _fort_index_in_cell(p: Vector2,key: Vector2i) -> int:
	for i: int in _fort_cells.get(key,_empty):
		var at: Vector2 = site_map(i)
		var d := (at-p).abs()
		if maxf(d.x,d.y)<=FORT_HALF:
			return i
	return -1

func route_endpoint(i: int,toward: Vector2,legacy := false) -> Vector2:
	var at: Vector2 = POIS[i][1] if legacy else site_map(i)
	if not i in FORT_IDS:
		return at
	var diff := toward-at
	return at+Vector2(signf(diff.x)*FORT_HALF,0) if absf(diff.x)>absf(diff.y) else at+Vector2(0,signf(diff.y)*FORT_HALF)

func _route_throat(site: int, gate: Vector2,legacy := false) -> Vector2:
	if not site in FORT_IDS:
		return gate
	var center: Vector2 = POIS[site][1] if legacy else site_map(site)
	return gate+(gate-center).normalized()*81.0

func fort_bounds(index: int) -> Rect2:
	var at: Vector2 = site_map(index)
	return Rect2(at-Vector2.ONE*FORT_HALF,Vector2.ONE*FORT_SIDE)

func _index_fort_skyline(index: int) -> void:
	var bounds := fort_bounds(index)
	var center: Vector2 = site_map(index)
	var lo := _cell(bounds.position)
	var hi := _cell(bounds.end)
	var ground := Callable(self,&"height_at")
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var origin := _origin(Vector2i(x,y))
			var tile_size := _cell_extent(Vector2i(x,y))
			for silhouette: Dictionary in FortDistrict.skyline_layout(origin,tile_size,center,index,ground):
				var at: Vector3 = silhouette.at
				var size: Vector3 = silhouette.size
				_add_proxy(Vector2(at.x,at.z),index,7,Vector4(size.x,size.y,size.z,0),silhouette.color,at.y)
	var tower_ground := height_at(center)
	_add_proxy(center,index,7,Vector4(38.0,8.0,41.0,0.0),Color("#344352"),tower_ground+COMMAND_TOWER_HEIGHT-9.02)
	_add_proxy(center,index,7,Vector4(13.0,COMMAND_TOWER_HEIGHT-8.0,15.0,0.0),Color("#334050"),tower_ground)
	# Tile-sized visual-only segments keep the walls recognizable from ridges.
	# Cardinal gates sit in closed silhouette at horizon range. Nearby
	# fine tiles replace them with the operational lift-door modules.
	for axis: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		var edge := center+axis*FORT_HALF
		var direction := axis.orthogonal()
		var span := FORT_HALF-8.6
		var pieces := ceili(span/36.0)
		var length := span/float(pieces)
		var yaw := PI*0.5 if absf(axis.x)>0.5 else 0.0
		_add_proxy(edge,index,8,Vector4(FortressWall.GATE_HALF*2.0+0.20,FortressWall.HEIGHT,1.38,yaw))
		for half: float in [-1.0,1.0]:
			for j in pieces:
				var at := edge+direction*half*(8.6+length*(j+0.5))
				_add_proxy(at,index,8,Vector4(length,FortressWall.HEIGHT,1.08,yaw))

func _fort_bounds_at(i: int,side: float,keepout: float=0.0) -> Rect2:
	var center: Vector2 = site_map(i)
	var dims := Vector2.ONE*(side-keepout*2.0)
	return Rect2(center-dims*0.5,dims)

func _index_fort_garrison(i: int) -> void:
	# FT13 reserved 4Ã¢â‚¬â€œ5 defenders per usable block, seven at headquarters.
	# Count that exact layout before multiplying, not a per-tile guess after
	# reducing the land area (which would effectively halve the request).
	var before := _fort_bounds_at(i,FORT13_SIDE,12.0)
	var lo := _cell(before.position)
	var hi := _cell(before.end)
	var center: Vector2 = site_map(i)
	var command := _cell(center)
	var old := 0
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key := Vector2i(x,y)
			var usable := before.intersection(Rect2(_origin(key),Vector2.ONE*CELL)).size
			if usable.x>=22.0 and usable.y>=22.0:
				old += 7 if key==command else (4+int(posmod(x*19+y*17,3)==0))
	var target := old * FORT_DEFENDER_MULTIPLIER
	_fort_original_counts[i] = old
	var new_area := _fort_bounds_at(i,FORT_SIDE,12.0)
	lo = _cell(new_area.position)
	hi = _cell(new_area.end)
	var rows := []
	var sum_weights := 0.0
	var count := 0
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key := Vector2i(x,y)
			var origin := _origin(key)
			var span := _cell_extent(key)
			var area := new_area.intersection(Rect2(origin,span))
			if area.size.x<14.0 or area.size.y<14.0:
				continue
			var capacity := FortDistrict.garrison_capacity(origin,span,center,i)
			if capacity==0:
				continue
			var weight := area.get_area()
			sum_weights += weight
			rows.append({"key":key,"capacity":capacity,"weight":weight,"remaining_weight":0.0})
	if sum_weights<=0.0:
		_fort_counts[i] = 0
		return
	for row: Dictionary in rows:
		var raw := float(row.weight)/sum_weights*target
		var reserve := mini(int(row.capacity),floori(raw))
		_fort_tile_counts[row.key] = reserve
		row.remaining_weight = raw-floorf(raw)
		count += reserve
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.remaining_weight>b.remaining_weight)
	# Small clipped blocks can be socket-limited. Redistribute their share
	# to neighboring playable blocks before making the roster visible.
	while count<target:
		var added := 0
		for row: Dictionary in rows:
			if int(_fort_tile_counts[row.key])<int(row.capacity):
				_fort_tile_counts[row.key] = int(_fort_tile_counts[row.key])+1
				added += 1
				count += 1
				if count>=target:
					break
		if added==0:
			break
	_fort_counts[i] = count

func fort_garrison_size(index: int) -> int:
	return int(_fort_counts.get(index,0))

func _fort_unit_id(i: int,key: Vector2i) -> int:
	var saved_key := key
	if i in WINDOWS_FORT_LAYOUT and windows_expansion_enabled():
		saved_key = key-_cell(site_map(i))+_cell(POIS[i][1])
	return FORT_GUARD_ID_START+i*CELLS*CELLS+saved_key.x*CELLS+saved_key.y

func _fort_slots(key: Vector2i,index: int) -> Array[Vector3]:
	if not _fort_sockets.has(key):
		var origin := _origin(key)
		var extent := _cell_extent(key)
		var reserve := int(_fort_tile_counts.get(key,0))
		_fort_sockets[key] = FortDistrict.reserved_garrison_sockets(
			origin,extent,site_map(index),index,Callable(self,&"_rendered_height"),reserve)
	return _fort_sockets[key]

func _keep_chase(guard: CharacterBody3D) -> bool:
	if not is_instance_valid(guard) or not guard.is_pursuing():
		return false
	var id: String = guard.get_meta(&"encounter_id","")
	if not id.is_empty():
		_retained_pursuers[id] = guard
	if guard.get_parent()!=self:
		guard.reparent(self,true)
	return true

func clear_pursuers() -> void:
	for enemy: CharacterBody3D in enemies:
		if is_instance_valid(enemy):
			enemy.clear_pursuit()

func _step_far_pursuit(enabled: bool) -> void:
	_far_pursuit_clock = posmod(_far_pursuit_clock+1,15)
	if not enabled or _far_pursuit_clock!=0:
		return
	for id: String in _retained_pursuers.keys():
		var e: CharacterBody3D = _retained_pursuers[id]
		if not is_instance_valid(e):
			_retained_pursuers.erase(id)
			continue
		if not e.enabled and e.visible:
			continue
		if e.enabled and not e.active:
			# Unloaded guards have no world ray. Time still passes, but they
			# never move toward coordinates they couldn't possibly have seen.
			e.age_hidden_pursuit(15.0/float(Engine.physics_ticks_per_second))
		if e.is_pursuing():
			continue
		if e==_commander or _fort_live.get(id)==e:
			_retained_pursuers.erase(id)
			continue
		var home := _cell(_map(e.spawn_pos))
		if e.enabled and not e.has_method(&"commander_engaged") and chunks.has(home):
			if not _encounter_keys.has(home):
				_encounter_keys[home] = []
			if e not in _encounter_keys[home]:
				_encounter_keys[home].append(e)
			e.reparent(chunks[home],true)
			_retained_pursuers.erase(id)
			continue
		if e.enabled and colliders.has(_cell(_map(e.global_position))):
			# Don't despawn a visible guard as the timer expires. Let it walk home.
			continue
		if e.enabled and e.has_method(&"commander_engaged"):
			_commander_hp[int(id.get_slice(":",0))-COMMANDER_ID] = e.health
		_retained_pursuers.erase(id)
		enemies.erase(e)
		e.queue_free()

func _drop_fort_guard(id: String, preserve: bool = true) -> void:
	if not _fort_live.has(id):
		return
	var guard: CharacterBody3D = _fort_live[id]
	if preserve and _keep_chase(guard):
		return
	_fort_live.erase(id)
	enemies.erase(guard)
	if is_instance_valid(guard):
		if guard.enabled and guard.health<guard.max_health:
			_fort_wounds[id] = guard.health
		guard.active = false
		guard.collision_layer = 0
		guard.queue_free()

func _stream_fort_garrison(at: Vector3,center: Vector2i,staging := false, staged_guards: Array[String] = []) -> int:
	# Building five guard rigs at once used to stack on the same frame as
	# terrain and collision. Keep five slots over three present frames,
	# without doubling the budget when the display falls behind physics.
	if Engine.is_in_physics_frame():
		var frame := Engine.get_process_frames()
		if frame==_fort_spawn_present_frame:
			return 0
		_fort_spawn_present_frame = frame
	var batch: int = FORT_PREWARM_BATCHES[_fort_spawn_tick]
	_fort_spawn_tick = posmod(_fort_spawn_tick+1,FORT_PREWARM_BATCHES.size())
	var farthest_d := -1.0
	var farthest_id := ""
	var current_count := 0
	for id: String in _fort_live.keys():
		var guard: CharacterBody3D = _fort_live[id]
		if not is_instance_valid(guard):
			_fort_live.erase(id)
			continue
		var d := guard.global_position.distance_squared_to(at)
		if not staging and d>FORT_RELEASE_RADIUS*FORT_RELEASE_RADIUS and not guard.is_pursuing() and id not in _optics_fort_guard.values():
			_drop_fort_guard(id)
		elif guard.enabled:
			if d>200.0*200.0:
				continue
			current_count += 1
			if d>farthest_d and not guard.is_pursuing():
				farthest_d = d
				farthest_id = id
		elif not staging and (not guard.visible or _fort_live.size()>FORT_VISIBLE_MAX-3):
			_drop_fort_guard(id)
	if current_count>=FORT_ACTIVE_MAX and farthest_d<=FORT_REBALANCE_RADIUS*FORT_REBALANCE_RADIUS:
		return 0
	var candidates := []
	var flat := _map(at)
	var spawn_clearance := FORT_SPAWN_CLEARANCE if staging else FORT_LIVE_SPAWN_CLEARANCE
	for dy in range(-SHOT_RADIUS,SHOT_RADIUS+1):
		for dx in range(-SHOT_RADIUS,SHOT_RADIUS+1):
			var key := center+Vector2i(dx,dy)
			var count := int(_fort_tile_counts.get(key,0))
			if count<=0 or not colliders.has(key):
				continue
			var origin := _origin(key)
			var closest := flat.clamp(origin,origin+Vector2.ONE*CELL)
			if flat.distance_squared_to(closest)>FORT_PREWARM_RADIUS*FORT_PREWARM_RADIUS:
				continue
			var fort: int = _fort_cells[key][0]
			var points := _fort_slots(key,fort)
			var unit_id := _fort_unit_id(fort,key)
			# The builder interleaves floors and street sockets. This is a
			# permanent deterministic selection, not a respawn near the player.
			for j in mini(count,points.size()):
				var p := points[j]
				var mark := Vector2(p.x,p.z)
				var d := _world(mark,p.y).distance_squared_to(at)
				# If the queue didn't warm a socket in time, wait until the
				# rider leaves its immediate area instead of materializing it
				# alongside the rider. Already loaded guards can still pursue.
				if d>FORT_PREWARM_RADIUS*FORT_PREWARM_RADIUS or flat.distance_squared_to(mark)<spawn_clearance*spawn_clearance:
					continue
				var id := "%d:%d"%[unit_id,j]
				if _fort_live.has(id) or _defeated.has(id):
					continue
				candidates.append({"id":id,"unit":unit_id,"slot":j,"key":key,"point":p,"distance":d})
	if candidates.is_empty():
		return 0
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a.distance)<float(b.distance))
	if not staging and current_count>=FORT_ACTIVE_MAX and not farthest_id.is_empty() and farthest_d>FORT_REBALANCE_RADIUS*FORT_REBALANCE_RADIUS and farthest_d>float(candidates[0].distance)+22.0*22.0:
		_drop_fort_guard(farthest_id)
		current_count -= 1
	var created := 0
	for n in mini(batch,mini(candidates.size(),mini(FORT_ACTIVE_MAX-current_count,FORT_VISIBLE_MAX-current_count))):
		var c: Dictionary = candidates[n]
		var key: Vector2i = c.key
		var p: Vector3 = c.point
		var added: Array[CharacterBody3D] = []
		var guard := _spawn_guard(chunks[key],c.unit,c.slot,Vector2(p.x,p.z),_origin(key),added,p.y)
		if is_instance_valid(guard):
			guard.health = float(_fort_wounds.get(c.id,guard.max_health))
			_fort_live[c.id] = guard
			created += 1
			if staging:
				staged_guards.append(String(c.id))
	return created

func road_bend(from_site: int,to_site: int,a: Vector2,b: Vector2) -> Vector2:
	return _road_bends.get(Vector2i(from_site,to_site),a.lerp(b,0.5))

func _raw_height(p: Vector2) -> float:
	return _uncut_height(p,_cell(p))

func _segment_enters_box(a: Vector2,b: Vector2,box: Rect2) -> bool:
	if box.has_point(a) or box.has_point(b):
		return true
	var corners := [box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]
	for j in 4:
		if Geometry2D.segment_intersects_segment(a,b,corners[j],corners[(j+1)%4])!=null:
			return true
	return false

func _avoid_road_forts(a: Vector2,b: Vector2,endpoints: Array,legacy := false) -> Array:
	var path: Array = [a,b]
	for site: int in FORT_IDS:
		if site in endpoints:
			continue
		var legacy_center: Vector2 = POIS[site][1]
		var bounds := Rect2(legacy_center-Vector2.ONE*FORT_HALF,Vector2.ONE*FORT_SIDE) if legacy else fort_bounds(site)
		var avoidance := bounds.grow(83.0)
		for n in range(path.size()-2,-1,-1):
			var p: Vector2 = path[n]
			var q: Vector2 = path[n+1]
			if not _segment_enters_box(p,q,avoidance) or avoidance.has_point(p) or avoidance.has_point(q):
				continue
			var ends := avoidance.grow(19.0)
			var options: Array = [[Vector2(ends.position.x,ends.position.y),Vector2(ends.end.x,ends.position.y)],
				[Vector2(ends.position.x,ends.end.y),Vector2(ends.end.x,ends.end.y)],
				[Vector2(ends.position.x,ends.position.y),Vector2(ends.position.x,ends.end.y)],
				[Vector2(ends.end.x,ends.position.y),Vector2(ends.end.x,ends.end.y)]]
			var chosen: Array = []
			var best := INF
			for pair: Array in options:
				for reverse: int in 2:
					var c: Vector2 = pair[reverse]
					var d: Vector2 = pair[1-reverse]
					if _segment_enters_box(p,c,avoidance) or _segment_enters_box(d,q,avoidance):
						continue
					var length := p.distance_to(c)+c.distance_to(d)+d.distance_to(q)
					if length<best:
						chosen = [c,d]
						best = length
			if not chosen.is_empty():
				path.insert(n+1,chosen[1])
				path.insert(n+1,chosen[0])
	return path

func _index_bore_keepout(a: Vector2,b: Vector2,course: int) -> void:
	if a.distance_squared_to(b)<.01:
		return
	var steps := maxi(1,ceili(a.distance_to(b)/48.0))
	var record := [course,a,b]
	var visited := {}
	for i in steps+1:
		var p := a.lerp(b,float(i)/steps)
		var lo := _cell(p-Vector2.ONE*106.0)
		var hi := _cell(p+Vector2.ONE*106.0)
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key := Vector2i(x,y)
				if not visited.has(key):
					visited[key] = true
					var entries: Array = _bore_keepouts.get_or_add(key,[])
					entries.append(record)

func _bore_interferes_with_road(p: Vector2,axis: Vector2) -> bool:
	for line: Array in _bore_keepouts.get(_cell(p),_empty):
		if line[0]==_bore_course_id:
			continue
		var a: Vector2 = line[1]
		var b: Vector2 = line[2]
		var heading := a.direction_to(b)
		var distance := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,b))
		# A shared tangent may reuse a straight bore, but no other corridor
		# may intersect its approach cut or cross the raised mountain liner.
		if absf(heading.dot(axis))>.9999 and absf((p-a).cross(axis))<.10:
			continue
		if distance<74.0*74.0:
			return true
	return false

func _plan_surveyed_cut(course: Array,start: Vector2,end: Vector2,elevations: Vector2,sign_projection: Vector2) -> void:
	for i in course.size()-1:
		var u: Vector2 = course[i]
		var v: Vector2 = course[i+1]
		var a := Geometry2D.get_closest_point_to_segment(start,u,v)
		var b := Geometry2D.get_closest_point_to_segment(end,u,v)
		if a.distance_squared_to(start)>.0001 or b.distance_squared_to(end)>.0001:
			continue
		var length := a.distance_to(b)
		if min(a.distance_to(u),a.distance_to(v),b.distance_to(u),b.distance_to(v))<Tunnel.APRON:
			return
		var axis := a.direction_to(b)
		for station in range(-60,ceili(length)+61,8):
			var point := a+axis*float(station)
			if fort_index_at(point)>=0 or _legacy_fort_at(point)>=0 or _in_tunnel(point,82.0) or _bore_interferes_with_road(point,axis):
				return
		var bore := Tunnel.make(a,b,elevations.x,elevations.y,Callable(self,&"_raw_height"))
		if not bore.is_empty():
			# Put each sign ahead of the sloped curb fascia without
			# moving its solid rib or hanging anything in the traffic lane.
			bore["entry_sign_projection"] = sign_projection.x
			bore["exit_sign_projection"] = sign_projection.y
			_register_tunnel(bore)
		return

func _plan_route_tunnels(a: Vector2,b: Vector2,hub_route: bool) -> bool:
	var built := false
	# Align the actual road to every bored segment, not just one summit.
	for _pass in 4:
		if not _plan_tunnel(a,b,18.0 if built or hub_route else 25.0):
			break
		built = true
	return built

func _plan_tunnel(a: Vector2,b: Vector2,min_relief: float=25.0) -> bool:
	# A crossing is chosen by the road's actual profile, not placed on top
	# of every decorative hill. Only low approaches on BOTH sides qualify.
	var distance := a.distance_to(b)
	if distance<152.0:
		return false
	var steps := ceili(distance/24.0)
	var stride := distance/float(steps)
	var heights := PackedFloat32Array()
	for n in steps+1:
		heights.append(_raw_height(a.lerp(b,float(n)/steps)))
	var chosen := Vector2i(-1,-1)
	var best := min_relief
	for peak in range(3,steps-2):
		if heights[peak]<45.0 or heights[peak]<heights[peak-1] or heights[peak]<heights[peak+1]:
			continue
		var left := peak-2
		var right := peak+2
		for n in range(maxi(1,peak-ceili(470.0/stride)),peak-1):
			if heights[n]<heights[left]:
				left = n
		for n in range(peak+2,mini(steps,peak+ceili(470.0/stride))):
			if heights[n]<heights[right]:
				right = n
		var length := float(right-left)*stride
		if length<110.0 or length>950.0 or minf(heights[left],heights[right])<WATER_LEVEL+1.1 or absf(heights[left]-heights[right])/length>0.18:
			continue
		var ridge := heights[peak]-maxf(heights[left],heights[right])
		if ridge>best:
			var safe := true
			for n in range(maxi(0,left-2),mini(steps,right+2)+1):
				var p := a.lerp(b,float(n)/steps)
				if fort_index_at(p)>=0 or _legacy_fort_at(p)>=0 or p.distance_to(HUB_MAP)<167.0 or _in_tunnel(p,42.0) or _bore_interferes_with_road(p,a.direction_to(b)):
					safe = false
					break
			if safe:
				chosen = Vector2i(left,right)
				best = ridge
	if chosen.x<0:
		return false
	var start := a.lerp(b,float(chosen.x)/steps)
	var end := a.lerp(b,float(chosen.y)/steps)
	var data := Tunnel.make(start,end,heights[chosen.x],heights[chosen.y],Callable(self,&"_raw_height"))
	if data.is_empty():
		return false
	_register_tunnel(data)
	return true

func _in_tunnel(p: Vector2, half_width: float = 16.0) -> bool:
	for id: int in _tunnel_bins.get(_cell(p),_empty):
		var data := _tunnels[id]
		var local := Tunnel.coordinates(data,p)
		if absf(local.y)<half_width and local.x>-Tunnel.APRON and local.x<float(data.length)+Tunnel.APRON:
			return true
	return false

## The acoustic cavity belongs only to the covered road liner, not the
## wider topographic cut, open portals, or terrain above the roof.
func listener_under_bore_roof(at: Vector3) -> bool:
	var p := _map(at)
	for id: int in _tunnel_bins.get(_cell(p),_empty):
		var bore: Dictionary = _tunnels[id]
		var local := Tunnel.coordinates(bore,p)
		if absf(local.y)>=Tunnel.WIDTH*.5 or local.x<float(bore.roof_first) or local.x>float(bore.roof_last):
			continue
		var height := at.y-Tunnel.deck(bore,local.x)
		if height>=0.0 and height<Tunnel.ROOF_HEIGHT:
			return true
	return false

func _register_tunnel(data: Dictionary) -> void:
	var id := _tunnels.size()
	_tunnels.append(data)
	var points: PackedFloat32Array = PackedFloat32Array([-Tunnel.DECK_EXTENSION,0.0,data.roof_first,data.roof_last,data.length,float(data.length)+Tunnel.DECK_EXTENSION])
	var ordinal := 0
	var seen := {}
	for zone in points.size()-1:
		var length: float = points[zone+1]-points[zone]
		var samples := maxi(1,ceili(length/Tunnel.STEP))
		for j in samples:
			var lo := lerpf(points[zone],points[zone+1],float(j)/samples)
			var hi := lerpf(points[zone],points[zone+1],float(j+1)/samples)
			var mid: Vector2 = data.a+data.dir*((lo+hi)*0.5)
			var key := _cell(mid)
			if not _tunnel_segments.has(key):
				_tunnel_segments[key] = []
			_tunnel_segments[key].append([id,lo,hi,ordinal])
			ordinal += 1
			var padding := Vector2.ONE*(Tunnel.CUT_EDGE+Tunnel.STEP+14.0)
			var lower := _cell(mid-padding)
			var upper := _cell(mid+padding)
			for y in range(lower.y,upper.y+1):
				for x in range(lower.x,upper.x+1):
					var possible := Vector2i(x,y)
					if not seen.has(possible):
						seen[possible] = true
						if not _tunnel_bins.has(possible):
							_tunnel_bins[possible] = []
						_tunnel_bins[possible].append(id)

func _tunnel_works(holder: Node3D,key: Vector2i,origin: Vector2) -> void:
	var runs: Array = _tunnel_segments.get(key,_empty)
	if runs.is_empty():
		return
	var pieces := FrontierLand.new()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_cap := false
	# Cap triangles share their vertices, but SurfaceTool receives them
	# per face. Reuse the terrain-grid interpolation and tint at shared
	# coordinates for all strips in this tile instead of resampling the
	# noise and route/fort indices six times.
	var raw_points: Dictionary = {}
	var cast_points: Dictionary = {}
	var raw_grid: Dictionary = {}
	var tones: Dictionary = {}
	var raw := func(p: Vector2) -> float:
		if not raw_points.has(p):
			raw_points[p] = _raw_height(p)
		return raw_points[p]
	var ground := func(p: Vector2) -> float:
		if not cast_points.has(p):
			cast_points[p] = _interpolated_height(p,SUBDIVISIONS,false,raw_grid)
		return cast_points[p]
	var tint := func(p: Vector2,h: float) -> Color:
		var pos := Vector3(p.x,h,p.y)
		if not tones.has(pos):
			tones[pos] = _ground_color(p,h,_cell(p))
		return tones[pos]
	for run: Array in runs:
		var data := _tunnels[int(run[0])]
		Tunnel.append_segment(pieces,surface,origin,data,run[1],run[2],raw,run[3],ground,road,tint)
		has_cap = has_cap or (float(run[1])>=float(data.roof_first)-0.01 and float(run[2])<=float(data.roof_last)+0.01)
		# Each sign belongs to the same covered span as its steel fascia,
		# including when the final portal lies on a detail-tile boundary.
		if is_equal_approx(float(run[1]),float(data.roof_first)):
			_tunnel_sign(holder,pieces,origin,data,float(data.roof_first),1.0)
		if is_equal_approx(float(run[2]),float(data.roof_last)):
			_tunnel_sign(holder,pieces,origin,data,float(data.roof_last),-1.0)
	_flush_landscape(holder,pieces,"MountainBore",true)
	holder.add_child(Road.mesh_instance(road,"BoreRoadway"))
	if not has_cap:
		return
	surface.index()
	var mesh := surface.commit()
	if is_instance_valid(mesh) and mesh.get_surface_count()>0:
		var visual := MeshInstance3D.new()
		visual.name = "BoreMountainCap"
		visual.mesh = mesh
		visual.material_override = _terrain_mat
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(visual)
		var body := StaticBody3D.new()
		body.name = "BoreMountainCollisions"
		body.collision_layer = 1
		body.collision_mask = 0
		holder.add_child(body)
		var fitted := mesh.create_trimesh_shape()
		fitted.backface_collision = true
		_add_prop_collider(body,fitted,Vector3.ZERO)

func _tunnel_sign(holder: Node3D, pieces: RefCounted, origin: Vector2, data: Dictionary, mark: float, facing: float) -> void:
	var p: Vector2 = data.a+data.dir*mark-origin
	var center := Vector3(p.x,Tunnel.deck(data,mark)+Tunnel.ROOF_HEIGHT-.68,-p.y)
	var yaw := atan2(-data.dir.x,data.dir.y)+(PI if facing<0.0 else 0.0)
	var face := Basis(Vector3.UP,yaw)
	var outward := face.z
	var sign := Label3D.new()
	sign.name = "TransitBoreSign"
	sign.double_sided = false
	sign.no_depth_test = false
	sign.text = "ASHFALL  /  TRANSIT BORE"
	sign.font_size = 42
	sign.pixel_size = 0.016
	sign.modulate = Color("#b1fff0")
	sign.outline_size = 7
	sign.rotation.y = yaw
	# The header rib projects .575 m past the mouth and used to crop
	# the lettering's top edge. Mount the face ahead of it, with a
	# thin backplate tied into the rib; do not hang physics in the lane.
	var projection: float = data.get("entry_sign_projection" if facing>0.0 else "exit_sign_projection",.81)
	sign.position = center+outward*projection
	var width := ThemeDB.fallback_font.get_string_size(sign.text,HORIZONTAL_ALIGNMENT_LEFT,-1,sign.font_size).x*sign.pixel_size
	var panel_size := Vector2(width+.50,.94)
	# Keep the existing fascia dimensions and collision-free mounting;
	# fit the outlined glyphs inside its face with an explicit border.
	SignFit.fit(sign,panel_size-Vector2(.20,.10))
	pieces.put(center+outward*(projection-.20),Vector3(panel_size.x,panel_size.y,.36),face,Color("#26343a"),false,false)
	holder.add_child(sign,true)


func _round_road(raw: Array) -> Array:
	var points: Array[Vector2] = []
	for p: Vector2 in raw:
		if points.is_empty() or not p.is_equal_approx(points[-1]):
			points.append(p)
	if points.size()<3:
		return points
	var result: Array[Vector2] = [points[0]]
	for i in range(1,points.size()-1):
		var p := points[i]
		var into := points[i-1].direction_to(p)
		var out := p.direction_to(points[i+1])
		if into.dot(out)>.999:
			result.append(p)
			continue
		var trim := minf(77.0,minf(p.distance_to(points[i-1]),p.distance_to(points[i+1]))*.43)
		var a := p-into*trim
		var b := p+out*trim
		var steps := maxi(4,ceili(trim*.24))
		for j in steps+1:
			var t := float(j)/steps
			result.append(a.lerp(p,t).lerp(p.lerp(b,t),t))
	result.append(points[-1])
	return result

func _index_route_road(raw_points: Array,starts_at_fort: bool=false,ends_at_fort: bool=false,east_ridge: bool=false) -> void:
	_relay_wayfinding_mode = -1
	var points: Array[Vector2] = []
	for p: Vector2 in raw_points:
		if points.is_empty() or not p.is_equal_approx(points[-1]):
			points.append(p)
	if points.size()<2:
		return
	var normals: Array[Vector2] = []
	for i in points.size()-1:
		normals.append((points[i+1]-points[i]).normalized().orthogonal())
	var station := points[0].dot((points[1]-points[0]).normalized())
	var scale := 1.0
	if ends_at_fort:
		# Match the municipal axial dash phase at the far gate too. Spread
		# the at-most-half-dash adjustment invisibly over the whole road.
		var total := 0.0
		for i in normals.size():
			total += points[i].distance_to(points[i+1])
		var end_phase := points[-1].dot(points[-2].direction_to(points[-1]))
		var adjust := fposmod(end_phase-station-total+Road.PAINT_PERIOD*.5,Road.PAINT_PERIOD)-Road.PAINT_PERIOD*.5
		scale = (total+adjust)/maxf(total,.001)
	var pieces: Array = []
	for i in normals.size():
		var n0 := Road.miter(normals[i],normals[i-1]) if i>0 else normals[i]
		var n1 := Road.miter(normals[i],normals[i+1]) if i+1<normals.size() else normals[i]
		_index_trail(points[i],points[i+1])
		var at_gate := (starts_at_fort and i==0) or (ends_at_fort and i==normals.size()-1)
		pieces.append_array(_road_pieces(points[i],points[i+1],n0,n1,station,scale,at_gate))
		station += points[i].distance_to(points[i+1])*scale
	_grade_and_store_road(pieces,east_ridge)

func _road_pieces(a: Vector2,b: Vector2,start_cross: Vector2,end_cross: Vector2,station: float,scale: float,at_gate: bool) -> Array:
	var length := a.distance_to(b)
	var n := maxi(1,ceili(length/16.0))
	var direction := (b-a)/length
	var cross := direction.orthogonal()
	var splits: Array[float] = []
	for i in n+1:
		splits.append(length*float(i)/float(n))
	var bores: Array[Vector2] = []
	for data: Dictionary in _tunnels:
		if absf(Vector2(data.dir).dot(direction))<.9999 or absf((Vector2(data.a)-a).cross(direction))>.1:
			continue
		var tunnel_dir: Vector2 = data.dir
		var u := (Vector2(data.a)-tunnel_dir*Tunnel.DECK_EXTENSION-a).dot(direction)
		var v := (Vector2(data.b)+tunnel_dir*Tunnel.DECK_EXTENSION-a).dot(direction)
		var limits := Vector2(minf(u,v),maxf(u,v))
		if limits.y<-1.0 or limits.x>length+1.0:
			continue
		data["road_station"] = station+(Vector2(data.a)-a).dot(direction)*scale
		data["road_sign"] = signf(tunnel_dir.dot(direction))*scale
		bores.append(limits)
		for cursor: float in [limits.x-(32.0-Tunnel.DECK_EXTENSION),limits.x,limits.y,limits.y+(32.0-Tunnel.DECK_EXTENSION)]:
			if cursor>0.0 and cursor<length:
				splits.append(cursor)
	splits.sort()
	var pieces: Array = []
	for i in splits.size()-1:
		var d0 := splits[i]
		var d1 := splits[i+1]
		if d1-d0<.001:
			continue
		var start := a+direction*d0
		var end := a+direction*d1
		var mid_d := (d0+d1)*.5
		var mid := a+direction*mid_d
		var inside := false
		for limits: Vector2 in bores:
			inside = inside or (mid_d>limits.x and mid_d<limits.y)
		# A boring deck takes ownership only at its exact welded ends.
		# Elsewhere the engineered surface stays continuous across water
		# and side slopes rather than dropping the pavement on steep spans.
		var visible := not inside and fort_index_at(mid)<0
		if visible and not at_gate:
			for site_id: int in _site_bins.get(_cell(mid),_empty):
				var center: Vector2 = site_map(site_id)
				var buffer := 42.0 if POIS[site_id][2]=="village" else 19.0
				if site_id!=HUB_SITE and not site_id in FORT_IDS and mid.distance_squared_to(center)<buffer*buffer:
					visible = false
					break
		pieces.append([[start,end,start_cross if i==0 else cross,end_cross if i==splits.size()-2 else cross,station+d0*scale,at_gate,scale],visible])
	return pieces

func _road_crossing_distance(p: Vector2) -> float:
	var nearest := 112.0*112.0
	for line: Array in _bore_keepouts.get(_cell(p),_empty):
		if line[0]==_bore_course_id:
			continue
		var a: Vector2 = line[1]
		var b: Vector2 = line[2]
		nearest = minf(nearest,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,b)))
	return sqrt(nearest)

func _junction_datum(p: Vector2) -> float:
	# A common world-space grade around overlapping corridors. It uses
	# a broad cross instead of the direction of whichever route was baked
	# first; different axes meet the same smooth ground at a junction.
	var height := _raw_height(p)*.1
	for offset: Vector2 in [Vector2(-43,0),Vector2(43,0),Vector2(0,-43),Vector2(0,43),
			Vector2(-50,-50),Vector2(50,-50),Vector2(-50,50),Vector2(50,50)]:
		height += _raw_height(p+offset)*.1125
	return maxf(WATER_LEVEL+1.1,height)

func _road_anchor(p: Vector2) -> Vector2:
	var h := _raw_height(p)
	if _grading_highways:
		var best := 1.0
		var fixed_h := h
		for pad: Vector4 in _frontier_highway_pads.get(_cell(p),_empty):
			var distance := p.distance_to(Vector2(pad.x,pad.y))
			var amount := distance/pad.w
			if amount<best:
				best=amount
				fixed_h=pad.z
		if best<1.0:
			return Vector2(lerpf(fixed_h,h,smoothstep(.11,1.0,best)),1.0 if best<=.11 else 0.0)
	for id: int in _tunnel_bins.get(_cell(p),_empty):
		var data: Dictionary = _tunnels[id]
		var at := Tunnel.coordinates(data,p)
		if absf(at.y)<0.12 and at.x>=-32.05 and at.x<=float(data.length)+32.05:
			return Vector2(Tunnel.deck(data,at.x),1.0)
	# The two marked Basin roads used independent heights at their crossing,
	# so the meshed lane abruptly dropped from the high leg to the low one.
	# Give both routes the same local datum and grade back into each approach.
	var crossing_dist := p.distance_to(BASIN_CROSSING)
	if crossing_dist<BASIN_CROSSING_BLEND:
		var blend := smoothstep(BASIN_CROSSING_PAD,BASIN_CROSSING_BLEND,crossing_dist)
		return Vector2(lerpf(BASIN_CROSSING_HEIGHT,h,blend),1.0 if crossing_dist<=BASIN_CROSSING_PAD else 0.0)
	var ledge_dist := p.distance_to(EAST_LEDGE_CROSSING)
	if ledge_dist<EAST_LEDGE_BLEND:
		# Keep the eastern fork's two routes level where they meet, then grade
		# the descent over the approach instead of a single road segment.
		var blend := smoothstep(EAST_LEDGE_PAD,EAST_LEDGE_BLEND,ledge_dist)
		return Vector2(lerpf(EAST_LEDGE_HEIGHT,h,blend),1.0 if ledge_dist<=EAST_LEDGE_PAD else 0.0)
	var fork_dist := p.distance_to(MERIDIAN_EAST_FORK)
	if fork_dist<EAST_FORK_GRADE_ZONE:
		# Both legs must start on the same plane; otherwise the high leg can
		# pull the lower one into a blocked slope at their shallow split.
		var shelf := 150.0+(p.y-5322.0)*.135
		var blend := smoothstep(EAST_FORK_SHELF_RADIUS,EAST_FORK_GRADE_ZONE,fork_dist)
		return Vector2(lerpf(shelf,h,blend),1.0 if fork_dist<=EAST_FORK_SHELF_RADIUS else 0.0)
	if p.distance_squared_to(HUB_MAP)<190.0*190.0:
		return Vector2(maxf(WATER_LEVEL+1.1,h),1.0)
	return Vector2(maxf(WATER_LEVEL+1.1,h),0.0)

func _grade_and_store_road(pieces: Array,east_ridge: bool) -> void:
	if pieces.is_empty():
		return
	var samples: Array[Vector2] = []
	for item: Array in pieces:
		samples.append(item[0][0])
	samples.append(pieces[-1][0][1])
	var grades := PackedFloat32Array()
	var locked := PackedByteArray()
	for i in samples.size():
		var anchor := _road_anchor(samples[i])
		var gate: bool = pieces[mini(i,pieces.size()-1)][0][5] or (i>0 and pieces[i-1][0][5])
		var is_gate_end := _grading_highways and gate and (i==0 or i==samples.size()-1)
		grades.append(_raw_height(samples[i]) if is_gate_end else anchor.x)
		# The outside highway grade is constrained at the exact gate, but
		# not across its entire 81 m throat: locking every raw sample
		# would preserve large native slopes immediately beyond a new fort.
		locked.append(int(anchor.y>0.5 or (gate and not _grading_highways) or i==0 or i==samples.size()-1))
	# Dampen short terrain ripples before solving long grades. The tube
	# floors and axial gate throat retain their authored entry elevations.
	for iteration in 3:
		var filtered := grades.duplicate()
		for i in range(1,grades.size()-1):
			if locked[i]:
				continue
			var left := samples[i].distance_to(samples[i-1])
			var right := samples[i].distance_to(samples[i+1])
			var projected := lerpf(grades[i-1],grades[i+1],left/maxf(left+right,.001))
			filtered[i] = maxf(WATER_LEVEL+1.1,lerpf(grades[i],projected,.70))
		grades = filtered
	# Intersecting cuts use the same datum instead of letting a low
	# engineered grade cross a high bank at a near-vertical seam.
	for i in samples.size():
		if locked[i] or samples[i].distance_squared_to(MERIDIAN_EAST_FORK)<EAST_FORK_GRADE_ZONE*EAST_FORK_GRADE_ZONE \
				or samples[i].distance_squared_to(BASIN_CROSSING)<BASIN_CROSSING_BLEND*BASIN_CROSSING_BLEND \
				or samples[i].distance_squared_to(EAST_LEDGE_CROSSING)<EAST_LEDGE_BLEND*EAST_LEDGE_BLEND:
			continue
		var distance := 112.0 if _grading_highways else _road_crossing_distance(samples[i])
		if distance<82.0:
			var pull := 1.0-smoothstep(9.0,82.0,distance)
			var shared := _junction_datum(samples[i])
			grades[i] = lerpf(grades[i],shared,pull)
			if distance<5.0:
				locked[i] = 1
	# Limit road grade in both directions, retaining immovable bore/site
	# heights and cutting the land around the roadway itself.
	for iteration in 3:
		for direction: int in [1,-1]:
			for step in range(1,samples.size()):
				var i := step if direction>0 else samples.size()-1-step
				var neighbor := i-direction
				if not locked[i]:
					var center := samples[i].lerp(samples[neighbor],.5)
					var local_grade := EAST_LEDGE_MAX_GRADE if center.distance_squared_to(EAST_LEDGE_CROSSING)<EAST_LEDGE_BLEND*EAST_LEDGE_BLEND else ROAD_MAX_GRADE
					var grade_range := samples[i].distance_to(samples[neighbor])*local_grade
					grades[i] = clampf(grades[i],grades[neighbor]-grade_range,grades[neighbor]+grade_range)
	if east_ridge:
		_grade_east_ridge(samples,grades)
	var run: Array = []
	for i in pieces.size():
		if not pieces[i][1]:
			continue
		var line: Array = pieces[i][0]
		line.append(grades[i])
		line.append(grades[i+1])
		run.append(line)
	_store_road_run(run)

func _east_ridge_deck(p: Vector2) -> float:
	var offset := p-EAST_RIDGE_CROSSING
	return 121.0-.17*offset.x+.14*offset.y

func _grade_east_ridge(samples: Array[Vector2],grades: PackedFloat32Array) -> void:
	# Two crossing centerlines used independently locked elevations.
	# Share one datum and taper to the original lane elevations at the
	# ends of the cut. Other road links, ends and gate grades stay fixed.
	var start := -1
	var end := -1
	var first_pad := -1
	var last_pad := -1
	var station := PackedFloat32Array([0.0])
	for i in samples.size():
		if i>0:
			station.append(station[-1]+samples[i-1].distance_to(samples[i]))
		var d2 := samples[i].distance_squared_to(EAST_RIDGE_CROSSING)
		if d2<EAST_RIDGE_BLEND*EAST_RIDGE_BLEND:
			if start<0:
				start=i
			end=i
		if d2<EAST_RIDGE_PAD*EAST_RIDGE_PAD:
			if first_pad<0:
				first_pad=i
			last_pad=i
	if start<=0 or end>=samples.size()-1 or first_pad<0:
		return
	var before := start-1
	var after := end+1
	var base_before := grades[before]
	var base_after := grades[after]
	var deck_before := _east_ridge_deck(samples[first_pad])
	var deck_after := _east_ridge_deck(samples[last_pad])
	for i in range(start,end+1):
		if i<first_pad:
			grades[i] = lerpf(base_before,deck_before,(station[i]-station[before])/maxf(.01,station[first_pad]-station[before]))
		elif i>last_pad:
			grades[i] = lerpf(deck_after,base_after,(station[i]-station[last_pad])/maxf(.01,station[after]-station[last_pad]))
		else:
			grades[i] = _east_ridge_deck(samples[i])

func _store_road_run(run: Array) -> void:
	for line: Array in run:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var reverse := a.x>b.x or (is_equal_approx(a.x,b.x) and a.y>b.y)
		var first_key := b if reverse else a
		var last_key := a if reverse else b
		var signature := Vector4i(roundi(first_key.x*100.0),roundi(first_key.y*100.0),
			roundi(last_key.x*100.0),roundi(last_key.y*100.0))
		var frames: Array = _road_join_index.get(signature,[])
		var n0 := -Vector2(line[3]) if reverse else Vector2(line[2])
		var n1 := -Vector2(line[2]) if reverse else Vector2(line[3])
		var duplicate := false
		for frame: Array in frames:
			if n0.distance_squared_to(frame[0])<.000001 and n1.distance_squared_to(frame[1])<.000001:
				duplicate = true
				break
		if duplicate:
			continue
		frames.append([n0,n1])
		_road_join_index[signature] = frames
		var strip := Road.footprint(line)
		_index_item(_roads,Vector2(strip.lower)-Vector2.ONE*.02,Vector2(strip.upper)+Vector2.ONE*.02,line)
		var lo := Vector2i(((a.min(b)-Vector2.ONE*ROAD_GRADE_EDGE)/ROAD_GRADE_BIN).floor())
		var hi := Vector2i(((a.max(b)+Vector2.ONE*ROAD_GRADE_EDGE)/ROAD_GRADE_BIN).floor())
		# Compact sample records keep a nearest-segment query local.
		var slope := Vector4(a.x,a.y,b.x,b.y)
		var levels := Vector2(line[7],line[8])
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key := Vector2i(x,y)
				var local: Array = _road_grades.get_or_add(key,[])
				local.append([slope,levels])

func _index_legacy_roadside() -> void:
	# The old route index used the list ordinal in stable guard IDs.
	# Preserve those IDs and landmarks when engineering the new roadbed.
	for row: Array in LegacyRoadside.ROWS:
		var at := Vector2(row[0],row[1])
		var dir := Vector2(row[2],row[3])
		var kind: int = row[4]
		var id := _route_feature_positions.size()
		if JUNCTION_ROADSIDE_POSES.has(id):
			var pose: Vector4 = JUNCTION_ROADSIDE_POSES[id]
			at = Vector2(pose.x,pose.y)
			dir = Vector2(pose.z,pose.w).normalized()
		elif id in REALIGNED_ROADSIDE_IDS:
			var pose := _realign_roadside(at,dir)
			at = Vector2(pose.x,pose.y)
			dir = Vector2(pose.z,pose.w)
		var key := _cell(at)
		_route_feature_positions.append(at)
		var bin: Array = _route_feature_bins.get_or_add(key,[])
		bin.append([at,dir,kind,id])
		_index_item(_route_bins,at-Vector2.ONE*35.0,at+Vector2.ONE*35.0,at)
		_add_proxy(at,id,kind+1)

static func _roadside_marker_shoulder(id: int) -> float:
	# The marker lights at the east/low Basin pump sit farther off the
	# pavement than the standard shoulder bollards.
	if id==BASIN_PUMP_WIDER_SHOULDER_ID:
		return 9.0
	# At this legacy corridor hook, the newly solid short housings land
	# on the paved edge. Move that marker row only, retaining each solid.
	if id==BASIN_EDGE_BOLLARD_ROW_ID:
		return 8.25
	return 6.3

func _realign_roadside(at: Vector2,dir: Vector2) -> Vector4:
	var center := _cell(at)
	var nearest := ROADSIDE_ALIGNMENT_LIMIT*ROADSIDE_ALIGNMENT_LIMIT
	var aligned := Vector4(at.x,at.y,dir.x,dir.y)
	for y in range(-1,2):
		for x in range(-1,2):
			# Only published pavement spans, not raw route centerlines that
			# continue through tunnels, villages or fortress interiors.
			for line: Array in _roads.get(center+Vector2i(x,y),_empty):
				var a: Vector2 = line[0]
				var b: Vector2 = line[1]
				var tangent := a.direction_to(b)
				var heading := tangent.dot(dir)
				if absf(heading)<.90:
					continue
				var point := Geometry2D.get_closest_point_to_segment(at,a,b)
				var distance := at.distance_squared_to(point)
				if distance>=nearest or _in_tunnel(point,38.0):
					continue
				nearest = distance
				if heading<0.0:
					tangent = -tangent
				aligned = Vector4(point.x,point.y,tangent.x,tangent.y)
	return aligned

# Static Web indexes may still contain rows for the old map. Retire them once,
# before either nearby or distant geometry streams, while preserving baked roads.
func _hide_retired_skyline() -> void:
	for key: Vector2i in _proxy_bins.keys():
		var carrier_rows: Array = []
		for row: Array in _proxy_bins[key]:
			if int(row[1])==HUB_SITE and int(row[2])==0:
				carrier_rows.append(row)
		if carrier_rows.is_empty():
			_proxy_bins.erase(key)
		else:
			_proxy_bins[key] = carrier_rows

func _add_proxy(at: Vector2,index: int,kind: int, dimensions: Vector4=Vector4.ZERO, color: Color=Color.WHITE, y: float=INF) -> void:
	var key := _coarse_key(_cell(at))
	if not _proxy_bins.has(key):
		_proxy_bins[key] = []
	_proxy_bins[key].append([at,index,kind,dimensions,color,y])

func _index_trail(a: Vector2,b: Vector2) -> void:
	# Walk the segment through the bins rather than indexing its entire
	# rectangular hull; long diagonal routes remain a constant local query.
	var samples := maxi(1,ceili(a.distance_to(b)/40.0))
	var visited := {}
	var segment := Vector4(a.x,a.y,b.x,b.y)
	for i in range(samples+1):
		var at := a.lerp(b,float(i)/samples)
		var lo := _cell(at-Vector2.ONE*37.0)
		var hi := _cell(at+Vector2.ONE*37.0)
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key := Vector2i(x,y)
				if visited.has(key):
					continue
				visited[key] = true
				if not _trail_bins.has(key):
					_trail_bins[key] = []
				_trail_bins[key].append(segment)

func _trail_distance(p: Vector2, key: Vector2i, nearby: Variant=null) -> float:
	var distance_sq := 4096.0
	var segments: Array = _trail_bins.get(key,_empty) if nearby==null else nearby
	for edge: Vector4 in segments:
		var a := Vector2(edge.x,edge.y)
		var delta := Vector2(edge.z,edge.w)-a
		var nearest := a+delta*clampf((p-a).dot(delta)/delta.length_squared(),0.0,1.0)
		distance_sq = minf(distance_sq,p.distance_squared_to(nearest))
	return sqrt(distance_sq)

func _west_shelf_depth(p: Vector2) -> float:
	var shore_distance := p.x+HALF
	if shore_distance>WEST_SHELF_DEPTH_RANGE or p.y<0.0 or p.y>WEST_SHELF_END:
		return 0.0
	# Retain the authored island size and collision fail-safe. The reported
	# stretch approaches a curved shore and deep water, not a dry dead end.
	var taper := smoothstep(0.0,184.0,p.y)*(1.0-smoothstep(1050.0,WEST_SHELF_END,p.y))
	var coast := (101.0 + sin((p.y-WEST_SHELF_CENTER)*.015)*15.0 + sin(p.y*.042)*4.4)*taper
	return maxf(0.0,(coast-maxf(0.0,shore_distance))*.42)*taper

func _water_depth(p: Vector2, key: Vector2i) -> float:
	var depth := _west_shelf_depth(p)*smoothstep(-440.0,-8.0,p.x+HALF) if windows_expansion_enabled() else _west_shelf_depth(p)
	for basin: Vector4 in _basin_bins.get(key,_empty):
		var q := (p-Vector2(basin.x,basin.y))/Vector2(basin.z,basin.w)
		var r := q.length()+_noise.get_noise_2d(p.x*1.24+81.0,p.y*1.24)*0.12
		depth = maxf(depth,(1.0-r)*27.0)
	if p.y > 590.0 and p.y < 3100.0:
		var river_x := 115.0+sin(p.y/194.0)*96.0-maxf(0.0,p.y-1460.0)*0.36
		depth = maxf(depth,9.5-absf(p.x-river_x)*0.50)
	return depth

func _base_height(p: Vector2,key: Vector2i,relocate_meridian_peak:=false) -> float:
	if windows_expansion_enabled() and not _core_key(key):
		var edge := p.clamp(Vector2(-HALF,0.0),Vector2(HALF,SIDE_METERS))
		var distance := edge.distance_to(p)
		var transition := smoothstep(0.0,1200.0,distance)
		var broad := _noise.get_noise_2d(p.x*.19+1700.0,p.y*.19-910.0)
		var ridges := _noise.get_noise_2d(p.x*.38-730.0,p.y*.38+420.0)
		var detail := _noise.get_noise_2d(p.x*1.4,p.y*1.4)
		var upland := WATER_LEVEL+21.0+broad*46.0+pow(absf(ridges),1.4)*88.0+detail*4.0
		# Compact quadratic profiles taper to zero before their indexed edge.
		# The normal elevation sampler feeds road grading, collision, horizon
		# streaming and the miniature survey; there is no separate fake relief.
		var summits := 0.0
		for peak: Vector4 in _peak_bins.get(key,_empty):
			var fraction := maxf(0.0,1.0-p.distance_to(Vector2(peak.x,peak.y))/peak.z)
			summits += fraction*fraction*peak.w
		return lerpf(_base_height(edge,_core_cell(edge),relocate_meridian_peak),upland+summits,transition)
	var peaks := 0.0
	for peak: Vector4 in _peak_bins.get(key,_empty):
		var fraction := maxf(0.0,1.0-p.distance_to(Vector2(peak.x,peak.y))/peak.z)
		peaks += fraction*fraction*peak.w
	if relocate_meridian_peak and p.x>-330.0 and p.x<2160.0 and p.y>4650.0 and p.y<6440.0:
		var old_center:=Vector2(MERIDIAN_SURVEY_PEAK.x,MERIDIAN_SURVEY_PEAK.y)
		var old:=maxf(0.0,1.0-p.distance_to(old_center)/MERIDIAN_SURVEY_PEAK.z)
		var moved:=maxf(0.0,1.0-p.distance_to(MERIDIAN_VISIBLE_PEAK)/MERIDIAN_SURVEY_PEAK.z)
		var preserve_hub:=smoothstep(200.0,410.0,p.distance_to(HUB_MAP))
		peaks+=MERIDIAN_SURVEY_PEAK.w*(moved*moved-old*old*preserve_hub)
	var broad := _noise.get_noise_2d(p.x*0.34,p.y*0.34)
	var grit := _noise.get_noise_2d(p.x,p.y)
	var wear := 0.74 + broad*0.32 + absf(grit)*0.19
	var ribbing := sin(p.x*0.027 + p.y*0.010 + broad*4.3) * absf(grit) * 6.8
	var plate := _noise.get_noise_2d(p.x*0.49+310.0,p.y*0.47-740.0)
	var escarp := smoothstep(0.19,0.38,plate) * (18.0+8.0*grit)
	return peaks*wear+broad*41.0+grit*10.0+ribbing+11.0+escarp

func height_at(p: Vector2) -> float:
	return _height_sample(p,_cell(p))

# Use the same basin and waterline as the visible game water. A shallow
# ford, dry valley below sea level, or a deck above the lake isn't deep.
func motorcycle_deep_water_at(feet: Vector3) -> bool:
	if not initialized or not feet.is_finite() or feet.y>=WATER_LEVEL-MOTORCYCLE_WADING_DEPTH or not contains_position(feet):
		return false
	var p := _map(feet)
	return _water_depth(p,_cell(p))>0.0 and _rendered_height(p)<WATER_LEVEL-MOTORCYCLE_WADING_DEPTH \
		and not _in_tunnel(p,18.0)

## Authoritative pedestrian waterline. A dry below-sea valley, elevated
## bridge or tunnel is not water, even when its numeric height is low.
func pedestrian_water_surface_at(feet: Vector3,swimming: bool=false) -> float:
	if not initialized or not feet.is_finite() or feet.y>WATER_LEVEL-(.08 if swimming else .31) or not contains_position(feet):
		return INF
	var p := _map(feet)
	var cell := _cell(p)
	if _water_depth(p,cell)<=0.0 or _in_tunnel(p,18.0):
		return INF
	var minimum_depth := .88 if swimming else 1.22
	return WATER_LEVEL if WATER_LEVEL-_rendered_height(p)>=minimum_depth else INF

func record_wilderness_print(point:Vector3,direction:Vector3,left:bool,gait:StringName,clock:float) -> bool:
	if not initialized or not point.is_finite() or not contains_position(point):
		return false
	var map_at:=_map(point)
	var k:=_cell(map_at)
	if _wilderness_exclusion.has_point(map_at) or _trail_distance(map_at,k)<13.0 or _in_tunnel(map_at,7.0):
		return false
	if water_disturbance_contact_at(point) or absf(point.y-_rendered_height(map_at))>.46:
		return false
	var planar:=Vector2(direction.x,direction.z)
	if planar.length_squared()<.10:
		return false
	_wilderness_prints.record(_terrain_mat,Vector2(point.x,point.z),planar.normalized(),left,gait,clock)
	return true

func update_water_disturbance(delta: float, feet: Vector3, riding: bool, active: bool) -> void:
	if initialized:
		_water_disturbance.wake(self,delta,feet,riding,active)

## Draw a ring only for already-reported effects at the real water plane.
## The contact is read-only: no new collision, physics query or game response.
func emit_water_effect_ripple(point: Vector3) -> bool:
	if not initialized or not point.is_finite() or point.y<WATER_LEVEL-.48 or not water_disturbance_contact_at(point):
		return false
	return _water_disturbance.effect(point)

func water_disturbance_contact_at(feet: Vector3) -> bool:
	if not contains_position(feet) or feet.y>WATER_LEVEL+.12:
		return false
	var q := _map(feet)
	return _water_depth(q,_cell(q))>0.0 and _rendered_height(q)<WATER_LEVEL-.018 \
		and not _in_tunnel(q,18.0)

func road_supports_travel(at: Vector3) -> bool:
	if not initialized or not contains_position(at):
		return false
	if is_instance_valid(base) and is_instance_valid(base._new_hub):
		if base._new_hub.arrival_supports_travel(at):
			return true
	var p := _map(at)
	var radius := Road.HALF_WIDTH+.40
	for record: Array in _road_grades.get(Vector2i((p/ROAD_GRADE_BIN).floor()),_empty):
		var span: Vector4 = record[0]
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,Vector2(span.x,span.y),Vector2(span.z,span.w)))<radius*radius:
			# Read the already-streamed terrain lattice when possible. A
			# roof over the same map coordinates is not the paved surface.
			return absf(at.y-_rendered_height(p))<=1.7
	for id: int in _tunnel_bins.get(_cell(p),_empty):
		var data: Dictionary = _tunnels[id]
		var q := Tunnel.coordinates(data,p)
		if absf(q.y)<=radius and q.x>=-Tunnel.DECK_EXTENSION and q.x<=float(data.length)+Tunnel.DECK_EXTENSION:
			return absf(at.y-Tunnel.deck(data,q.x))<=1.7
	return false

# Atlas routes are two-dimensional; their on-screen local guidance is not.
# A tube's centerline belongs to its deck, not the roof at the same X/Z.
func road_guidance_matches_height(p: Vector2,feet_y: float) -> bool:
	if not initialized or not p.is_finite() or not is_finite(feet_y) or not contains_position(_world(p)):
		return false
	for id: int in _tunnel_bins.get(_cell(p),_empty):
		var bore: Dictionary = _tunnels[id]
		var at := Tunnel.coordinates(bore,p)
		if absf(at.y)<=Tunnel.WIDTH*.5 and at.x>=-Tunnel.DECK_EXTENSION and at.x<=float(bore.length)+Tunnel.DECK_EXTENSION:
			return absf(feet_y-Tunnel.deck(bore,at.x))<=4.5
	# Keep the cue through normal jumps and uneven shoulders, not across
	# an entire storey or canyon wall above/below the road projection.
	return absf(feet_y-_rendered_height(p))<=8.0

func _roadbed_height(p: Vector2,h: float) -> float:
	var records: Array = _road_grades.get(Vector2i((p/ROAD_GRADE_BIN).floor()),_empty)
	if records.is_empty():
		return h
	var samples := PackedVector2Array()
	var best := ROAD_GRADE_EDGE*ROAD_GRADE_EDGE
	for record: Array in records:
		var span: Vector4 = record[0]
		var a := Vector2(span.x,span.y)
		var delta := Vector2(span.z,span.w)-a
		var t := clampf((p-a).dot(delta)/maxf(delta.length_squared(),.00001),0.0,1.0)
		var dist := p.distance_squared_to(a+delta*t)
		if dist>=ROAD_GRADE_EDGE*ROAD_GRADE_EDGE:
			continue
		var heights: Vector2 = record[1]
		samples.append(Vector2(sqrt(dist),lerpf(heights.x,heights.y,t)))
		best = minf(best,dist)
	if samples.is_empty():
		return h
	var nearest := sqrt(best)
	var sum := 0.0
	var levels := 0.0
	for item: Vector2 in samples:
		# Crossroads may share a graded pad; blending neighboring profiles
		# avoids a discontinuity wherever their nearest segments exchange.
		var weight := (1.0-smoothstep(0.0,20.0,item.x-nearest))*(1.0-smoothstep(ROAD_GRADE_CORE,ROAD_GRADE_EDGE,item.x))
		sum += weight
		levels += item.y*weight
	var road_height := levels/maxf(sum,.00001)
	# Several routes share the station's junction before splitting. Sample
	# the same engineered surface at the actual terrain mesh vertex rather
	# than averaging mismatched route profiles in this small junction.
	var local := p-HUB_MAP
	var bank := smoothstep(9.0,38.0,local.x)*(1.0-smoothstep(110.0,225.0,local.x))
	var approach := smoothstep(176.0,189.0,local.y)*(1.0-smoothstep(318.0,453.0,local.y))*bank
	if approach>0.0:
		var deck := float(_site_heights[HUB_SITE])+5.0+maxf(0.0,local.y-261.0)*.14+maxf(0.0,local.x-13.0)*.33
		road_height = lerpf(road_height,deck,approach)
	# The three Molten Observatory approaches share a narrow southern
	# throat. Preserve the fort terrace at the gate and ease the climb
	# along their common approach; the overlapping raw grades otherwise
	# put a near-vertical lip immediately outside the wall.
	var molten: Vector2 = POIS[19][1]
	var distance_from_gate := molten.y-FORT_HALF-p.y
	if distance_from_gate>0.0 and distance_from_gate<340.0 and absf(p.x-molten.x)<130.0:
		var gate := Vector2(molten.x,molten.y-FORT_HALF)
		var run := distance_from_gate-8.0
		var start := .5*(run+sqrt(run*run+10.0))
		var deck := _raw_height(gate)+.43*start
		var join := smoothstep(162.0,340.0,distance_from_gate)
		road_height = lerpf(deck,road_height,join)
	var grade := lerpf(road_height,h,smoothstep(ROAD_GRADE_CORE,ROAD_GRADE_EDGE,nearest))
	# The three closely spaced Meridian legs have different elevations.
	# Share a shallow plane at the merge, feathering into each existing
	# approach before reaching its independent grade. This is sampled by
	# the existing pavement, terrain and collision without changing lanes.
	if absf(p.x)<72.0 and p.y>5302.0 and p.y<5450.0:
		var blend := (1.0-smoothstep(20.0,72.0,absf(p.x))) * smoothstep(5302.0,5341.0,p.y) \
			* (1.0-smoothstep(5389.0,5450.0,p.y))
		var local_split := p-MERIDIAN_SPLIT_GRADE
		var deck := 93.3+.075*local_split.y+.032*local_split.x
		grade = lerpf(grade,deck,blend)
	return grade

func _height_sample(p: Vector2,key: Vector2i) -> float:
	if windows_expansion_enabled() and not _core_key(key):
		var edge := p.clamp(Vector2(-HALF,0.0),Vector2(HALF,SIDE_METERS))
		var expanded_ground := lerpf(_height_sample(edge,_core_cell(edge)),_uncut_height(p,key),
			smoothstep(0.0,160.0,p.distance_to(edge)))
		# Outer-band routes must grade the same surface used by the streamed
		# visibility lattice and terrain collision, not only draw asphalt.
		return _roadbed_height(p,expanded_ground) if _fort_index_in_cell(p,key)<0 else expanded_ground
	var h := _uncut_height(p,key,true)
	if _fort_index_in_cell(p,key)<0 and _legacy_fort_in_cell(p,key)<0:
		h = _roadbed_height(p,h)
	var strength := 0.0
	var best: Dictionary = {}
	var sample := Vector2.ZERO
	# Choose one grade from the original ground. Applying two cuts in
	# succession allowed the feather of one approach to raise the middle
	# of another into its pavement where broad excavation bounds overlap.
	for id: int in _tunnel_bins.get(key,_empty):
		var bore: Dictionary = _tunnels[id]
		var q := Tunnel.coordinates(bore,p)
		var cut := Tunnel.cut_weight(bore,q)
		if cut>strength+.00001 or (cut>.9999 and strength>.9999 and absf(q.y)<absf(sample.y)):
			strength=cut
			sample=q
			best=bore
	var ground := Tunnel.cut_sample(best,sample,h,strength) if strength>0.0 else h
	return _surveyed_approach_grade(p,ground)

# Arena rotates the authored station by PI. The Basin map also reverses
# world Z. Resolve both conventions here, before any terrain is streamed.
# Return port-lane-relative X and authored hub-local Z.
static func _port_ramp_map_local(p:Vector2) -> Vector2:
	var local:=p-HUB_MAP
	var offset:Vector3=MeridianBase.NEW_HUB_OFFSET
	return Vector2(-local.x-offset.x+91.0,local.y-offset.z)

func _surveyed_approach_grade(p: Vector2, h: float) -> float:
	# Axiom's two neighboring grades used to blend together while they
	# still overlapped. Share a shelf through the fork, then let the uphill
	# east road climb gradually toward its original elevation.
	var y := p.y-7596.0
	if y>-95.0 and y<275.0 and p.x>3160.0 and p.x<3520.0:
		var middle := 3244.0+y*.212
		var lateral := p.x-middle
		var footprint := smoothstep(-36.0,-9.0,lateral)*(1.0-smoothstep(162.0,245.0,lateral))
		var influence := smoothstep(-95.0,-46.0,y)*(1.0-smoothstep(140.0,275.0,y))*footprint
		if influence>0.0:
			var ramp := 86.8+y*.171+maxf(0.0,lateral-2.0)*.54
			h = lerpf(h,ramp,influence)
	# Glass Eye: the cut used to release a nearly level bore into a
	# lowered roadbed in just 20m. Grade away from the actual deck plane
	# after its weld, with a long, confined cut to the anomaly approach.
	var dist := p.y-7478.571
	if dist>19.0 and dist<130.0 and p.x>804.0 and p.x<891.0:
		var center := 855.5357-dist*.10984
		var crossfall := 1.0-smoothstep(13.0,36.0,absf(p.x-center))
		var influence := smoothstep(29.0,35.0,dist)*(1.0-smoothstep(99.0,130.0,dist))*crossfall
		if influence>0.0:
			var lead := maxf(0.0,dist-27.0)
			var descent := .466*(lead-4.0*(1.0-exp(-lead*.25)))
			h = lerpf(h,59.83717-descent,influence)
	# The fixed Meridian apron already meets the indexed boulevard in
	# plan. In the marked stretch, the terrain rose above its deck and
	# concealed a section of asphalt. Use the original plaza datum in
	# the lane and fade into the existing paved grade after the join.
	var local := p-HUB_MAP
	if local.y>156.0 and local.y<229.0 and absf(local.x)<27.0 and _site_heights.size()>HUB_SITE:
		var shoulder := 1.0-smoothstep(8.0,27.0,absf(local.x))
		var approach := smoothstep(156.0,166.0,local.y) * (1.0-smoothstep(196.0,229.0,local.y))
		h = lerpf(h,minf(h,_site_heights[HUB_SITE]),shoulder*approach)
	# Keep the terrain lattice below the final descending lane, then
	# blend directly into the graded Basin soil. The 8m vertex grid needs
	# clearance beyond the 11m paved width and beyond both seam vertices.
	var port:=_port_ramp_map_local(p)
	if _site_heights.size()>HUB_SITE and absf(port.x)<42.0 and port.y>118.0 and port.y<230.0:
		var lateral:=1.0-smoothstep(17.0,42.0,absf(port.x))
		var z:=port.y
		var lengthwise:=smoothstep(118.0,138.0,z)*(1.0-smoothstep(198.0,230.0,z))
		var datum:=float(_site_heights[HUB_SITE])
		var rise:=11.0+MeridianBase.RIDGE_CLEARANCE_RISE
		var ramp_grade:=datum+rise*(1.0-clampf((z-96.0)/70.0,0.0,1.0))
		var shelf:=datum-.09
		var clearance_grade:=ramp_grade-1.15
		# Finish the cut before the apron rather than introducing an
		# uphill terrain face at the paved-to-dirt join.
		var target:=lerpf(minf(h,clearance_grade),shelf,smoothstep(156.0,164.0,z))
		h=lerpf(h,target,lateral*lengthwise)
	return _ash_ravine_escape_grade(p,_cinder_crossing_grade(p,h))

# Field report 2fdcac34: the ravine floor is walkable lengthwise, but the
# steep triangular walls and a trunk narrowed the recorded exit.
# Follow the measured southward exit with a blended dirt shelf; keep the
# surrounding ravine and the next hillside intact.
func _ash_ravine_escape_grade(p: Vector2,h: float) -> float:
	if p.y<=5737.0 or p.y>=5800.0 or p.x<=32.0 or p.x>=91.0:
		return h
	var north := p.y-5780.0
	var across := _ash_ravine_escape_lateral(p)
	var blend := (1.0-smoothstep(9.0,24.0,across))*smoothstep(5737.0,5752.0,p.y) \
		*(1.0-smoothstep(5786.0,5800.0,p.y))
	return lerpf(h,0.8-north*.32,blend)

func _ash_ravine_escape_lateral(p: Vector2) -> float:
	return absf(p.x-(59.5-(p.y-5780.0)*.20))

func _cinder_crossing_grade(p: Vector2, h: float) -> float:
	# The Breathing Stones road descends from the village plateau. Blend
	# that descent over the actual approach, not the one cell where road
	# grades change ownership outside the raised terrain.
	if p.x>-355.0 and p.x<-36.0 and p.y>4870.0 and p.y<5130.0:
		var west := p-Vector2(-161.34,4983.15)
		var axis := Vector2(-.845803,.533496)
		var along := west.dot(axis)
		var across := absf(west.cross(axis))
		var influence := (1.0-smoothstep(16.0,46.0,across)) * smoothstep(-131.0,-80.0,along) \
			* (1.0-smoothstep(64.0,134.0,along))
		if influence>0.0:
			var terrace := 87.95-clampf(along+80.0,0.0,130.0)*.26-maxf(0.0,along-50.0)*.17
			h = lerpf(h,terrace,influence)
	# A separate eastern crossing used the high Shivering Gate shelf
	# immediately at a low Red Perch junction. Keep the intersection on
	# one datum and earn the climb only after the roads have split apart.
	if p.x>430.0 and p.x<820.0 and p.y>4770.0 and p.y<5240.0:
		var local := p-Vector2(637.0,4944.0)
		var east := Vector2(.880382,.474266)
		var north := Vector2(-.5402,.84155)
		var e := local.dot(east)
		var n := local.dot(north)
		var e_side := absf(local.cross(east))
		var n_side := absf(local.cross(north))
		var red := (1.0-smoothstep(13.0,37.0,e_side))*smoothstep(-105.0,-57.0,e)*(1.0-smoothstep(56.0,115.0,e))
		var steep := (1.0-smoothstep(19.0,46.0,n_side))*smoothstep(-114.0,-57.0,n)*(1.0-smoothstep(156.0,217.0,n))
		var blend := maxf(red,steep)
		if blend>0.0:
			var east_grade := 34.0-.105*e
			var north_grade := 34.0+n*.171+maxf(0.0,n)*.24*smoothstep(0.0,38.0,n)
			var red_w := red*(1.0-smoothstep(0.0,18.0,e_side-n_side))
			var north_w := steep*(1.0-smoothstep(0.0,18.0,n_side-e_side))
			var terrace := (east_grade*red_w+north_grade*north_w)/maxf(red_w+north_w,.00001)
			h = lerpf(h,terrace,blend)
	return h

const MERIDIAN_GRADE_INNER:=190.0
const MERIDIAN_GRADE_OUTER:=300.0

static func meridian_grade_weight(distance:float) -> float:
	return smoothstep(MERIDIAN_GRADE_INNER,MERIDIAN_GRADE_OUTER,distance)

static func meridian_terrain_weight(p:Vector2) -> float:
	var offset:=p-HUB_MAP
	var distance:=offset.length()
	# Preserve the established promenade, central road grade and the
	# recorded low-canopy contact on its shoulder. Feather laterally
	# into the wider landscape instead of shifting those fixtures.
	var corridor:float=(1.0-smoothstep(40.0,105.0,absf(offset.x)))*smoothstep(140.0,180.0,offset.y)
	var original:=smoothstep(MERIDIAN_GRADE_INNER,225.0,distance)
	return lerpf(meridian_grade_weight(distance),original,corridor)

func _uncut_height(p: Vector2,key: Vector2i,relocate_meridian_peak:=false) -> float:
	var h := _base_height(p,key,relocate_meridian_peak)
	var depth := _water_depth(p,key)
	if depth>0.0:
		h = lerpf(h,WATER_LEVEL-depth*0.38,smoothstep(0.0,7.0,depth))
	for index: int in _fort_grade_bins.get(key,_empty):
		var center: Vector2 = site_map(index)
		var d := (p-center).abs()
		var edge := maxf(d.x,d.y)
		if edge<FORT_HALF+FORT_MARGIN:
			var terrace := 3.6*sin((p.x-center.x)*0.005)*cos((p.y-center.y)*0.004)
			var grade := terrace+_noise.get_noise_2d(p.x*0.31,p.y*0.31)*1.9
			h = lerpf(_site_heights[index]+grade,h,smoothstep(FORT_HALF+8.0,FORT_HALF+FORT_MARGIN,edge))
	# Leave the retired pads and surveyed core roads as navigable terrain.
	for index: int in _legacy_fort_grade_bins.get(key,_empty):
		var center: Vector2 = POIS[index][1]
		var d := (p-center).abs()
		var edge := maxf(d.x,d.y)
		if edge<FORT_HALF+FORT_MARGIN:
			var terrace := 3.6*sin((p.x-center.x)*0.005)*cos((p.y-center.y)*0.004)
			var grade := terrace+_noise.get_noise_2d(p.x*0.31,p.y*0.31)*1.9
			h = lerpf(float(_legacy_fort_heights[index])+grade,h,smoothstep(FORT_HALF+8.0,FORT_HALF+FORT_MARGIN,edge))
	# The original 35m transition from a perfectly flat carrier pad to
	# the native hills formed a steep artificial ring. Use a wider
	# continuous apron outside the unchanged 190m support area.
	# Apply explicitly so it also works with the existing baked site bins.
	if _site_heights.size()>HUB_SITE:
		var hub_distance:=p.distance_to(HUB_MAP)
		if hub_distance<MERIDIAN_GRADE_OUTER:
			h=lerpf(float(_site_heights[HUB_SITE]),h,meridian_terrain_weight(p))
	for i: int in _site_bins.get(key,_empty):
		if i==HUB_SITE:
			continue
		var poi: Array = POIS[i]
		var q: Vector2 = site_map(i)
		var radius := 21.0 if poi[2]=="anomaly" else 57.0
		var distance := p.distance_to(q)
		if not i in FORT_IDS and distance < radius+35.0:
			h = lerpf(_site_heights[i],h,smoothstep(radius,radius+35.0,distance))
	if p.y<145.0 and (p.y>=0.0 or not windows_expansion_enabled()):
		var near_entry := 1.0-smoothstep(30.0,118.0,absf(p.x))
		var entry_blend := (1.0-smoothstep(108.0,145.0,p.y))*near_entry
		var approach := ENTRY_HEIGHT + 3.4*smoothstep(20.0,55.0,p.y)
		h = lerpf(h,approach,entry_blend*(1.0-smoothstep(20.0,54.0,p.y)))
	return h

func biome_at(p: Vector2) -> int:
	return _biome_from_warped_y(p.y+sin(p.x*0.0022)*240.0)

static func _biome_from_warped_y(warped_y: float) -> int:
	if warped_y > 8500.0:
		return 5
	if warped_y > 6500.0:
		return 4
	if warped_y > 4240.0:
		return 3
	if warped_y > 2290.0:
		return 2
	if warped_y > 600.0:
		return 1
	return 0

func _ground_color(p: Vector2, h: float, key: Vector2i, _near: bool=true) -> Color:
	# Use one color field for both the close and horizon meshes. Habitat
	# still picks gameplay species discretely, but adjacent soil provinces
	# feather over several hundred meters with a natural irregular boundary.
	var mottled := _noise.get_noise_2d(p.x*1.45,p.y*1.45)*0.5+0.5
	var drift := _noise.get_noise_2d(p.x*0.32+37.0,p.y*0.37-148.0)*0.5+0.5
	var shade := clampf(0.35+drift*0.22+mottled*0.075+smoothstep(95.0,420.0,h)*0.09,0.0,1.0)
	var warped_y := p.y+sin(p.x*.0022)*240.0
	var province := _biome_from_warped_y(warped_y)
	var color: Color = BIOME_BASE[province].lerp(BIOME_HIGH[province],shade)
	const EDGES := [600.0,2290.0,4240.0,6500.0,8500.0]
	for j in EDGES.size():
		if absf(warped_y-EDGES[j])<190.0:
			var low: Color = BIOME_BASE[j].lerp(BIOME_HIGH[j],shade)
			var high: Color = BIOME_BASE[j+1].lerp(BIOME_HIGH[j+1],shade)
			color = low.lerp(high,smoothstep(EDGES[j]-185.0,EDGES[j]+185.0,warped_y))
			break
	if (p.y>590.0 and p.y<1870.0) or (p.y>=4320.0 and p.y<=6030.0):
		color = GEOLOGY.route_exposure_tone(color,p,h,drift)
	if p.x>3240.0 and p.y>8080.0:
		color = GEOLOGY.halo_apron_tone(color,p,h,drift)
	elif p.x>1030.0 and p.x<2890.0 and p.y>6360.0 and p.y<8240.0:
		color = GEOLOGY.blistered_alluvium_tone(color,p,h,drift)
	for fort: int in _fort_grade_bins.get(key,_empty):
		var delta: Vector2 = (p-Vector2(site_map(fort))).abs()
		var falloff := 1.0-smoothstep(FORT_HALF-14.0,FORT_HALF+64.0,maxf(delta.x,delta.y))
		color = color.lerp(Color("#77746d"),falloff*.42)
	var water_influence := smoothstep(0.0,3.0,_water_depth(p,key))
	var water_strength := water_influence*(1.0-smoothstep(WATER_LEVEL+0.22,WATER_LEVEL+3.0,h))
	var wet: Color = Color("#497579").lerp(Color("#8d9b8a"),mottled*.36)
	color = color.lerp(wet,water_strength*.74)
	var route_distance := _trail_distance(p,key)
	var shoulder := 1.0-smoothstep(3.6,13.0,route_distance)
	color = color.lerp(Color("#84796c"), shoulder*.28*(1.0-water_strength))
	var packed_path := _relay_footpath_tone(p)
	if packed_path>0.0 and h>WATER_LEVEL+.75:
		color = color.lerp(Color("#94816b"),packed_path*.64*(1.0-water_strength))

	if MeridianMosaic.contains(p) and h>WATER_LEVEL+1.08 and route_distance>9.5:
		# A dry litter bed under the mesh plants keeps long views coherent and
		# still lets the original soil show through. Neutral shoulder is intact.
		var rooted := MeridianMosaic.coverage(p)*smoothstep(9.5,19.0,route_distance)
		color = color.lerp(Color("#715257").lerp(Color("#96735f"),drift),rooted*.70)
	var mineral := _noise.get_noise_2d(p.x*1.19-77.0,p.y*1.07+85.0)
	var finish := color.lerp(Color("#3e4648"),smoothstep(0.21,0.52,mineral)*.12)
	# Basin ground shader consumes alpha only as a wet optical mask. It
	# never writes fragment transparency on the terrain pass.
	var sediment_bank := water_influence*(1.0-smoothstep(WATER_LEVEL+.35,WATER_LEVEL+6.2,h))
	finish.a = sediment_bank if sediment_bank>0.0 and not _in_tunnel(p,18.0) else 0.0
	return finish

func _update_party_ship_visibility(distance_squared:float) -> void:
	var range_m:=MERIDIAN_PARTY_VIEW_METERS if _party_ship_show else 1700.0
	var show_ship := distance_squared<range_m*range_m
	if base.visible!=show_ship:
		# The real carrier and its low-detail skyline are mutually exclusive,
		# even while the underlying terrain cell is still coarse.
		base.visible=show_ship
		_dirty_proxy_groups[_coarse_key(_cell(HUB_MAP))]=true

func update_view(player_position: Vector3, ai_enabled: bool, landing_only := false) -> void:
	if legacy_overworld_structures:
		_update_outpost_lift_near(player_position)
	if outpost_lift_carrying():
		return
	if command_arena_active():
		var inside := _command_arena.contains_feet(player_position)
		if _command_tower and not inside and player_position.y<_command_arena.global_position.y-10.0:
			# A cleared roof is open to the sky. Gliding off it must return
			# control to the normal streaming world, not leave a duel latched.
			close_command_arena()
		else:
			for enemy: CharacterBody3D in enemies:
				if is_instance_valid(enemy):
					enemy.active = enemy == _commander and inside and ai_enabled and enemy.enabled
			return
	var mapped := _map(player_position)
	if is_instance_valid(base):
		_update_party_ship_visibility(mapped.distance_squared_to(HUB_MAP))
		if is_instance_valid(base._new_hub):
			base._new_hub.set_party_observer_distance(player_position.distance_to(base._new_hub.global_position))
		base.set_defense_active(ai_enabled and mapped.distance_squared_to(HUB_MAP) < 135.0*135.0)
	if not windows_expansion_enabled() and mapped.y < -15.0:
		for id: String in _fort_live.keys():
			_drop_fort_guard(id)
		for enemy: CharacterBody3D in enemies:
			if is_instance_valid(enemy):
				enemy.active = false
		return
	var center := _cell(mapped)
	var cold_walk_handoff := false
	# Non-solid cover normally finishes outside its fade range. If a
	# relocation or fast ride brings an unfinished tile close, finish it
	# here before it can be seen, without adding background work that frame.
	if not _field_cover_job.is_empty() and _field_cover_distance_squared(mapped,_field_cover_job.key)<=FIELD_COVER_FINISH_DISTANCE*FIELD_COVER_FINISH_DISTANCE:
		_finish_field_cover_job()
		cold_walk_handoff = true
	if center != _focus:
		_focus = center
		if _far_canopy!=null:
			_far_canopy.set_view(self,_origin(center)+_cell_extent(center)*.5,_far_canopy_allowed)
		if landing_only:
			_prune_coarse(_coarse_key(center),_effective_horizon_radius())
		_stream_queue.clear()
		for key: Vector2i in chunks.keys():
			var diff: Vector2i = (key - center).abs()
			if maxi(diff.x, diff.y) > VIEW_RADIUS + 1 and key not in _optics_cells:
				_forget_chunk(key)
		# Make the walkable ring safe immediately, then stream distant ray
		# blockers and guards as a separate budget. The 2-tile radius covers
		# the 231 m rifle special even right at a chunk border.
		for y in range(-WALK_RADIUS,WALK_RADIUS+1):
			for x in range(-WALK_RADIUS,WALK_RADIUS+1):
				var key := center+Vector2i(x,y)
				if _valid_cell(key):
					if not chunks.has(key):
						cold_walk_handoff = true
					_ensure_chunk(key)
					_set_collision(key,true)
					var may_bake_growth := not _flora_collision.has(key) and not _dormant_flora.has(key)
					_set_flora_collision(key,true)
					if may_bake_growth and _flora_collision.has(key):
						cold_walk_handoff = true
		for key: Vector2i in _flora_collision.keys():
			var diff: Vector2i = (key-center).abs()
			if maxi(diff.x,diff.y)>WALK_RADIUS:
				_set_flora_collision(key,false)
		for key: Vector2i in _encounter_keys.keys():
			var diff: Vector2i = (key-center).abs()
			if _fort_cells.has(key) and maxi(diff.x,diff.y)>SHOT_RADIUS:
				_drop_encounters(key)
		for key: Vector2i in colliders.keys():
			var diff: Vector2i = (key-center).abs()
			if maxi(diff.x,diff.y)>SHOT_RADIUS and key not in _optics_cells:
				_set_collision(key,false)
		for radius in range(WALK_RADIUS+1,VIEW_RADIUS+1):
			for y in range(-radius,radius+1):
				for x in range(-radius,radius+1):
					var key := center+Vector2i(x,y)
					if maxi(absi(x),absi(y))==radius and _valid_cell(key) and (not chunks.has(key) or (radius<=SHOT_RADIUS and not colliders.has(key))):
						_stream_queue.append(key)
		if center==_cell(HUB_MAP):
			_prioritize_meridian_window_terrain()
		_refresh_proxies(center)
		_dirty_proxy_groups.clear()
	# A hitch can trigger up to eight physics ticks before the next idle
	# frame. Don't compound it by baking distant scenery on each catch-up
	# tick. Footing and the fine/coarse handoff above/below stay synchronous.
	var background_step := not landing_only
	if background_step and Engine.is_in_physics_frame():
		var frame := Engine.get_process_frames()
		# Required walking terrain and a first-time foliage collider already
		# spent the present frame's streaming budget. Do not stack a distant
		# fine tile and horizon bake on top; same-frame catch-up still cannot
		# run them, while already-visible ownership below remains atomic.
		background_step = frame != _background_stream_frame and not cold_walk_handoff
		_background_stream_frame = frame
	# Web also retains its wall-clock limits for the shared main thread.
	var web := OS.has_feature("web")
	var now := Time.get_ticks_msec()
	if background_step and not _field_cover_job.is_empty():
		if _sample_field_cover(_field_cover_job,Time.get_ticks_usec()+FIELD_COVER_SLICE_US):
			_finish_field_cover_job()
	elif background_step and not _stream_queue.is_empty() and (not web or now >= _web_next_chunk):
		if web:
			_web_next_chunk = now+85
		var key: Vector2i = _stream_queue.pop_front()
		# Cover beyond the fade margin can use the same sliced path on
		# compact and expanded desktops. Terrain and collision still
		# arrive together; web keeps its existing wall-clock cadence.
		_background_field_cover = not web and _field_cover_distance_squared(mapped,key)>FIELD_COVER_STAGE_DISTANCE*FIELD_COVER_STAGE_DISTANCE
		_ensure_chunk(key)
		_background_field_cover = false
		var diff: Vector2i = (key-center).abs()
		if maxi(diff.x,diff.y)<=SHOT_RADIUS:
			_set_collision(key,true)
		if web:
			_web_next_coarse = maxi(_web_next_coarse,now+35)
	# Publish a fine tile with its matching horizon cutouts in the same frame.
	# Otherwise scopes can show old/coarse and new/fine terrain simultaneously.
	_flush_detail_transitions()
	# A newly streamed building/gate takes ownership in the same frame.
	# Leaving proxy swaps on the horizon cadence drew both for part of a
	# second, or dropped the distant model before the detailed one loaded.
	if not _dirty_proxy_groups.is_empty():
		_refresh_proxies(center,_dirty_proxy_groups)
		_dirty_proxy_groups.clear()
	if background_step and (not web or now >= _web_next_coarse):
		if web:
			_web_next_coarse = now+36
		_step_coarse(center)
	# Stream visual trees with a separate small budget, never during
	# landing or a multi-tick catch-up after foreground terrain work.
	if background_step and _far_canopy!=null:
		_far_canopy.step(self)
	if legacy_overworld_structures and not landing_only:
		_stream_fort_garrison(player_position,center)
	_step_far_pursuit(ai_enabled)
	var fort := fort_index_at(mapped) if legacy_overworld_structures else -1
	_near_site = fort if fort>=0 else nearest_site(mapped,88.0)
	for enemy: CharacterBody3D in enemies:
		if is_instance_valid(enemy):
			var dif := enemy.global_position - player_position
			var radius := 156.0 if enemy==_commander else PATROL_APPEARANCE_RADIUS
			var chasing: bool = enemy.is_pursuing()
			var has_footing := colliders.has(_cell(_map(enemy.global_position)))
			enemy.active = ai_enabled and has_footing and (chasing or enemy.has_combat_reaction() or dif.length_squared()<radius*radius)
			if chasing and not has_footing:
				_keep_chase(enemy)

func _prioritize_meridian_window_terrain() -> void:
	# The north gallery windows face the actual terrace and escarpment:
	# load the foot of the ridge and its rising shoulder before terrain
	# behind the player. Reorder the existing budget; never grow the queue,
	# draw radius or synchronous collision ring for a room view.
	var insert_at := 0
	for lead: Vector2 in [Vector2(134.0,244.0),Vector2(183.0,253.0)]:
		var tile := _cell(HUB_MAP+lead)
		var pending := _stream_queue.find(tile)
		if pending>=insert_at:
			_stream_queue.remove_at(pending)
			_stream_queue.insert(insert_at,tile)
			insert_at += 1

func long_range_obstruction(start: Vector3,end: Vector3) -> Vector3:
	if not contains_position(start):
		return end
	var run := start.distance_to(end)
	var count := ceili(run/4.0)
	for i in range(1,count+1):
		var point := start.lerp(end,float(i)/count)
		var p := _map(point)
		if not contains_position(point):
			return point
		# Exact ray collision owns already loaded terrain, including tunnels.
		if colliders.has(_cell(p)):
			continue
		var h := _rendered_height(p)
		if point.y < h-0.12:
			return point
	return end

func warm_optics(at: Vector3, direction: Vector3, scoped: bool) -> void:
	var wanted: Array[Vector2i] = []
	if scoped and contains_position(at):
		for distance: float in [240.0,370.0,520.0,710.0,940.0,1200.0,1510.0,1840.0,2160.0,2550.0,2900.0,3300.0]:
			var point := at+direction*distance
			if not contains_position(point):
				break
			var p := _map(point)
			if point.y < _rendered_height(p)-1.0:
				break
			var key := _cell(p)
			if key not in wanted:
				wanted.append(key)
	for key: Vector2i in _optics_cells:
		if key in wanted:
			continue
		var d := (key-_focus).abs()
		if chunks.has(key) and maxi(d.x,d.y)>VIEW_RADIUS:
			_forget_chunk(key)
		elif maxi(d.x,d.y)>SHOT_RADIUS:
			_set_collision(key,false)
		_optics_fort_guard.erase(key)
	_optics_cells = wanted
	# One cell per optics tick, even on a high overlook. Native fine collision
	# and one slot from the real garrison allow distant scope kills.
	for key: Vector2i in wanted:
		if not colliders.has(key):
			_ensure_chunk(key)
			_set_collision(key,true)
			_warm_far_garrison(key)
			break
	_flush_detail_transitions()
	if _valid_cell(_focus) and not _dirty_proxy_groups.is_empty():
		_refresh_proxies(_focus,_dirty_proxy_groups)
		_dirty_proxy_groups.clear()

func _warm_far_garrison(key: Vector2i) -> void:
	var count := int(_fort_tile_counts.get(key,0))
	if count<=0 or _optics_fort_guard.has(key):
		return
	var site: int = _fort_cells[key][0]
	var unit := _fort_unit_id(site,key)
	var positions := _fort_slots(key,site)
	for slot in mini(count,positions.size()):
		var id := "%d:%d"%[unit,slot]
		if _fort_live.has(id) or _defeated.has(id):
			continue
		var p := positions[slot]
		var loose: Array[CharacterBody3D] = []
		var g := _spawn_guard(chunks[key],unit,slot,Vector2(p.x,p.z),_origin(key),loose,p.y)
		if is_instance_valid(g):
			g.health = float(_fort_wounds.get(id,g.max_health))
			_fort_live[id] = g
			_optics_fort_guard[key] = id
			break

func _coarse_key(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x)/COARSE_GROUP_SIZE),floori(float(cell.y)/COARSE_GROUP_SIZE))

static func horizon_group_radius(native_windows: bool) -> int:
	return WINDOWS_COARSE_RADIUS if native_windows else COARSE_RADIUS

func _effective_horizon_radius() -> int:
	return _graphics_horizon if _graphics_horizon>0 else horizon_group_radius(OS.has_feature("windows") and not OS.has_feature("web"))

func set_graphics_horizon(groups: int) -> void:
	var next := clampi(groups,1,WINDOWS_COARSE_RADIUS)
	if next==_graphics_horizon:
		return
	_graphics_horizon = next
	if _focus!=Vector2i(-999,-999):
		_prune_coarse(_coarse_key(_focus),_graphics_horizon)
	_coarse_queue.clear()
	_coarse_bake_samples.clear()
	_coarse_focus = Vector2i(-999,-999)

func set_far_canopy_allowed(allowed: bool) -> void:
	_far_canopy_allowed = allowed
	if _far_canopy!=null and _valid_cell(_focus):
		_far_canopy.set_view(self,_origin(_focus)+_cell_extent(_focus)*.5,allowed)

func _prune_coarse(group: Vector2i,horizon_radius: int) -> void:
	for key: Vector2i in _coarse.keys():
		var d: Vector2i = (key-group).abs()
		if maxi(d.x,d.y)>horizon_radius:
			var old: MeshInstance3D = _coarse[key]
			old.queue_free()
			_coarse.erase(key)
			if _far_canopy!=null:
				_far_canopy.drop(key)
			_coarse_cell_cache.erase(key)
			_coarse_road_cache.erase(key)
	for key: Vector2i in _coarse_pending_steps.keys():
		var d: Vector2i = (key-group).abs()
		if maxi(d.x,d.y)>horizon_radius:
			_coarse_cell_cache.erase(key)
			_coarse_road_cache.erase(key)
			_coarse_pending_steps.erase(key)
	for key: Vector2i in _horizon_height_cache.keys():
		# Normal taps can sample one group across the visible horizon edge.
		var d := (key-group).abs()
		if maxi(d.x,d.y)>horizon_radius+1:
			_horizon_height_cache.erase(key)

func _valid_coarse_group(key: Vector2i) -> bool:
	var low := _coarse_key(Vector2i.ONE*_grid_min())
	var high := _coarse_key(Vector2i.ONE*_grid_max())
	return key.x>=low.x and key.x<=high.x and key.y>=low.y and key.y<=high.y

func _step_coarse(center: Vector2i) -> void:
	var horizon_radius := _effective_horizon_radius()
	var group := _coarse_key(center)
	var changed_group := group!=_coarse_focus
	if changed_group:
		_coarse_focus = group
		_prune_coarse(group,horizon_radius)
		_coarse_queue.clear()
		for radius in range(horizon_radius+1):
			for y in range(-radius,radius+1):
				for x in range(-radius,radius+1):
					var key := group + Vector2i(x,y)
					if maxi(absi(x),absi(y)) == radius and _valid_coarse_group(key) and not _coarse.has(key):
						_coarse_queue.append(key)

	# Keep the original nearest-ring order, but fill the visible side of
	# each ring first after a camera hop. Finish any partially baked group
	# instead of thrashing it when the view crosses an octant.
	var tile_center := _origin(center)+_cell_extent(center)*.5
	if wilderness_front_horizon and not legacy_overworld_structures and _coarse_queue.size()>3 \
			and _wilderness_exclusion.has_area() and not _wilderness_exclusion.has_point(tile_center):
		var now := Time.get_ticks_msec()
		if now>=_coarse_look_retick or changed_group:
			_coarse_look_retick=now+360
			var viewport := get_viewport()
			var camera := viewport.get_camera_3d() if is_instance_valid(viewport) else null
			if is_instance_valid(camera):
				var aim := -camera.global_basis.z
				var planar := Vector2(aim.x,-aim.z)
				if planar.length_squared()>.04:
					var bucket := posmod(roundi(planar.angle()*4.0/PI),8)
					if bucket!=_coarse_look_octant or changed_group:
						_coarse_look_octant=bucket
						_prioritize_visible_horizon(group,Vector2.RIGHT.rotated(bucket*PI*.25))
	# Bake distant horizon cells first and publish the whole draw batch only
	# when ready. Existing fine/coarse ownership swaps below stay atomic.
	if not _coarse_queue.is_empty():
		var pending: Vector2i = _coarse_queue.front()
		if _prepare_coarse(pending):
			_coarse_queue.pop_front()
			_coarse_pending_steps.erase(pending)
			_build_coarse(pending)

func _prioritize_visible_horizon(center: Vector2i,look: Vector2) -> void:
	var active: Vector2i=_coarse_queue.front()
	var keep_active := int(_coarse_pending_steps.get(active,0))>0
	if keep_active:
		_coarse_queue.pop_front()
	_coarse_queue.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:
		var ar := a-center
		var br := b-center
		var radius_a := maxi(absi(ar.x),absi(ar.y))
		var radius_b := maxi(absi(br.x),absi(br.y))
		if radius_a!=radius_b:
			return radius_a<radius_b
		var view_a := Vector2(ar).dot(look)
		var view_b := Vector2(br).dot(look)
		if not is_equal_approx(view_a,view_b):
			return view_a>view_b
		return ar.y<br.y if ar.y!=br.y else ar.x<br.x)
	if keep_active:
		_coarse_queue.push_front(active)

func _prepare_coarse(key: Vector2i) -> bool:
	var begin := Time.get_ticks_usec()
	var cursor := int(_coarse_pending_steps.get(key,0))
	var base_cell := key*COARSE_GROUP_SIZE
	var start := _origin(base_cell)
	var cache: Dictionary = _coarse_cell_cache.get_or_add(key,{})
	if _coarse_bake_group!=key or _coarse_bake_samples.is_empty():
		_coarse_bake_group = key
		_coarse_bake_samples.clear()
		var isolated := true
		# A gradient tap is at most 32 m outside the group. One fine
		# cell of padding covers the tap and the shared-edge tolerance.
		for detailed: Vector2i in chunks:
			var local := detailed-base_cell
			if local.x>=-1 and local.y>=-1 and local.x<=COARSE_GROUP_SIZE and local.y<=COARSE_GROUP_SIZE:
				isolated = false
				break
		_coarse_bake_samples[COARSE_ISOLATED_GROUP] = isolated
	for batch in COARSE_BAKE_CELLS_PER_STEP:
		@warning_ignore("integer_division")
		var cell := base_cell+Vector2i(cursor%COARSE_GROUP_SIZE,cursor/COARSE_GROUP_SIZE)
		if _valid_cell(cell) and not chunks.has(cell):
			_cached_coarse_cell(cache,cell,start,_coarse_bake_samples)
		cursor += 1
		if cursor>=COARSE_GROUP_SIZE*COARSE_GROUP_SIZE:
			_coarse_bake_samples.clear()
			return true
		if Time.get_ticks_usec()-begin>=COARSE_BAKE_BUDGET_USEC:
			break
	_coarse_pending_steps[key] = cursor
	return false

func _flush_detail_transitions() -> void:
	if _dirty_coarse.is_empty():
		return
	var keys := _dirty_coarse.keys()
	_dirty_coarse.clear()
	# All groups here share the same detailed-cell ownership snapshot.
	# Drop the samples after this swap, before the next frame can move it.
	var bake_cache: Dictionary = {}
	for key: Vector2i in keys:
		if _coarse.has(key):
			_build_coarse(key,bake_cache)

func _build_coarse(key: Vector2i,bake_cache: Dictionary={}) -> void:
	var node: MeshInstance3D
	if _coarse.has(key):
		node = _coarse[key]
	else:
		node = MeshInstance3D.new()
		node.name = "FrontierHorizon_%d_%d" % [key.x,key.y]
		node.material_override = _terrain_mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_coarse[key] = node
	var start := _origin(key*COARSE_GROUP_SIZE)
	node.position = _world(start)
	var cache: Dictionary = _coarse_cell_cache.get_or_add(key,{})
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var deck_positions := PackedVector3Array()
	var deck_normals := PackedVector3Array()
	var deck_colors := PackedColorArray()
	var deck_uv := PackedVector2Array()
	var deck_uv2 := PackedVector2Array()
	var owned: Dictionary = {}
	for ky in COARSE_GROUP_SIZE:
		for kx in COARSE_GROUP_SIZE:
			var cell := key*COARSE_GROUP_SIZE + Vector2i(kx,ky)
			if not _valid_cell(cell) or chunks.has(cell):
				continue
			var entry := _cached_coarse_cell(cache,cell,start,bake_cache)
			if _far_canopy!=null:
				owned[cell] = entry
			var data: Array = entry[1]
			var vertex_base := positions.size()
			positions.append_array(data[Mesh.ARRAY_VERTEX])
			normals.append_array(data[Mesh.ARRAY_NORMAL])
			colors.append_array(data[Mesh.ARRAY_COLOR])
			var cell_indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var index_base := indices.size()
			indices.resize(index_base+cell_indices.size())
			for i in cell_indices.size():
				indices[index_base+i] = vertex_base+cell_indices[i]
			var road: Array = entry[2]
			if not road.is_empty():
				deck_positions.append_array(road[Mesh.ARRAY_VERTEX])
				deck_normals.append_array(road[Mesh.ARRAY_NORMAL])
				deck_colors.append_array(road[Mesh.ARRAY_COLOR])
				deck_uv.append_array(road[Mesh.ARRAY_TEX_UV])
				deck_uv2.append_array(road[Mesh.ARRAY_TEX_UV2])
	var deck := node.get_node_or_null(^"HorizonRoadways") as MeshInstance3D
	if deck_positions.is_empty():
		if is_instance_valid(deck):
			node.remove_child(deck)
			deck.queue_free()
	else:
		if not is_instance_valid(deck):
			deck = MeshInstance3D.new()
			deck.name = "HorizonRoadways"
			deck.material_override = Road.material()
			deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(deck)
		deck.mesh = _coarse_mesh([deck_positions,deck_normals,deck_colors,deck_uv,deck_uv2],true)
	node.mesh = null if positions.is_empty() else _coarse_mesh([positions,normals,colors,indices],false)
	if _far_canopy!=null:
		_far_canopy.sync_group(self,key,node,owned)

func _coarse_ownership_mask(cell: Vector2i,fine: Dictionary) -> int:
	var mask := 0
	for y in range(-1,2):
		for x in range(-1,2):
			if fine.has(cell+Vector2i(x,y)):
				mask |= 1 << ((y+1)*3+x+1)
	return mask

func _cached_coarse_cell(cache: Dictionary,cell: Vector2i,start: Vector2,bake_cache: Dictionary) -> Array:
	# Base terrain is immutable. Only a nearby detail ownership change
	# can alter a coarse cell's samples, contours or road clipping.
	var mask := _coarse_ownership_mask(cell,chunks)
	var entry: Array = cache.get(cell,[])
	if entry.is_empty() or entry[0]!=mask:
		var alternate_key := Vector3i(cell.x,cell.y,mask)
		var next: Array = []
		if _coarse_alternate.has(alternate_key):
			var bank: Array = _coarse_alternate[alternate_key]
			next = bank[0]
			_coarse_alternate_bytes -= int(bank[1])
			_coarse_alternate.erase(alternate_key)
		else:
			next = _bake_coarse_cell(cell,start,mask,bake_cache)
		if not entry.is_empty():
			_remember_coarse_alternate(Vector3i(cell.x,cell.y,int(entry[0])),entry)
		entry = next
		cache[cell] = entry
	return entry

func _remember_coarse_alternate(key: Vector3i, entry: Array) -> void:
	# Count exact packed payload plus a fixed allowance for the two wrappers.
	# Never serialize or duplicate data just to decide whether it can stay.
	var bytes := 512
	for i in [1,2]:
		for packed: Variant in entry[i]:
			match typeof(packed):
				TYPE_PACKED_VECTOR3_ARRAY: bytes += packed.size()*12
				TYPE_PACKED_VECTOR2_ARRAY: bytes += packed.size()*8
				TYPE_PACKED_COLOR_ARRAY: bytes += packed.size()*16
				TYPE_PACKED_INT32_ARRAY: bytes += packed.size()*4
	if bytes>COARSE_ALTERNATE_BYTES:
		return
	if _coarse_alternate.has(key):
		_coarse_alternate_bytes -= int(_coarse_alternate[key][1])
		_coarse_alternate.erase(key)
	while _coarse_alternate.size()>=COARSE_ALTERNATE_CAP or _coarse_alternate_bytes+bytes>COARSE_ALTERNATE_BYTES:
		var oldest: Vector3i = _coarse_alternate.keys()[0]
		_coarse_alternate_bytes -= int(_coarse_alternate[oldest][1])
		_coarse_alternate.erase(oldest)
	_coarse_alternate[key] = [entry,bytes]
	_coarse_alternate_bytes += bytes

func _coarse_mesh(data: Array, road: bool) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data[0]
	arrays[Mesh.ARRAY_NORMAL] = data[1]
	arrays[Mesh.ARRAY_COLOR] = data[2]
	arrays[Mesh.ARRAY_TEX_UV if road else Mesh.ARRAY_INDEX] = data[3]
	if road:
		arrays[Mesh.ARRAY_TEX_UV2] = data[4]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static var _regular_coarse_indices := PackedInt32Array()

static func _coarse_indices() -> PackedInt32Array:
	if _regular_coarse_indices.is_empty():
		const STRIDE := COARSE_RESOLUTION+1
		_regular_coarse_indices.resize(COARSE_RESOLUTION*COARSE_RESOLUTION*6)
		var cursor := 0
		for y in COARSE_RESOLUTION:
			for x in COARSE_RESOLUTION:
				var a := y*STRIDE+x
				for index: int in [0,STRIDE,1,STRIDE,STRIDE+1,1]:
					_regular_coarse_indices[cursor] = a+index
					cursor += 1
	return _regular_coarse_indices

func _bake_coarse_cell(cell: Vector2i,start: Vector2,mask: int,bake_cache: Dictionary) -> Array:
	var origin := _origin(cell)
	var step := _cell_extent(cell)/COARSE_RESOLUTION
	var borders := [bool(mask & (1 << 3)),bool(mask & (1 << 5)),
		bool(mask & (1 << 1)),bool(mask & (1 << 7))]
	var strips := _coarse_road_strips(cell)
	var roads: SurfaceTool
	if not strips.is_empty():
		roads = SurfaceTool.new()
		roads.begin(Mesh.PRIMITIVE_TRIANGLES)
	var road_count := [0]
	var terrain := []
	if true in borders:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var emit_road := Callable()
		if roads!=null:
			var edge_flags := _road_edge_flags(cell,strips)
			emit_road = func(points: PackedVector2Array,levels: Vector3) -> void:
				road_count[0] += _stitch_road_triangle(roads,strips,points,levels,start,edge_flags)
		_stitch_coarse_cell(surface,origin,start,step,borders,0,bake_cache,emit_road)
		terrain = surface.commit_to_arrays()
	else:
		# Ordinary coarse tiles share one immutable index lattice. Write
		# each vertex attribute once instead of staging through SurfaceTool.
		var local := origin-start
		const STRIDE := COARSE_RESOLUTION+1
		var positions := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		positions.resize(STRIDE*STRIDE)
		normals.resize(STRIDE*STRIDE)
		colors.resize(STRIDE*STRIDE)
		for y in STRIDE:
			for x in STRIDE:
				var idx := y*STRIDE+x
				var delta := Vector2(x,y)*step
				var q := origin+delta
				var h := _baked_height(q,bake_cache)
				var tint := _ground_color(q,h,cell,false)
				if h<=WATER_LEVEL:
					var water := smoothstep(0.03,2.80,WATER_LEVEL-_raw_height(q))
					tint = tint.lerp(Color("#487b88"),water*.70)
				colors[idx] = tint
				normals[idx] = _horizon_normal(q,bake_cache)
				positions[idx] = Vector3(local.x+delta.x,h,-local.y-delta.y)
		terrain.resize(Mesh.ARRAY_MAX)
		terrain[Mesh.ARRAY_VERTEX] = positions
		terrain[Mesh.ARRAY_NORMAL] = normals
		terrain[Mesh.ARRAY_COLOR] = colors
		terrain[Mesh.ARRAY_INDEX] = _coarse_indices()
		if roads!=null:
			road_count[0] = _road_on_regular_cell(roads,cell,origin,start,strips,COARSE_RESOLUTION,true,bake_cache)
	var road_arrays := []
	if road_count[0]>0:
		roads.generate_normals()
		road_arrays = roads.commit_to_arrays()
	return [mask,terrain,road_arrays]

# Stitch the full fine edge into the adjacent coarse tile instead of
# covering gaps with a vertical curtain. Shared positions use the real terrain,
# including road/tunnel cuts, never interpolation through the fine shoreline.
# At most sixteen immutable layouts (one per combination of matching
# west/east/south/north edges). Only positions, grade and tint vary by cell.
static var _stitch_layouts: Dictionary[int, Array] = {}

static func _stitch_layout(borders: Array) -> Array:
	var key := 0
	for i in 4:
		if borders[i]:
			key |= 1 << i
	if _stitch_layouts.has(key):
		return _stitch_layouts[key]
	var points := PackedVector2Array()
	var indices := PackedInt32Array()
	var used: Dictionary[Vector2, int] = {}
	@warning_ignore("integer_division")
	var ratio := SUBDIVISIONS / COARSE_RESOLUTION
	for y in COARSE_RESOLUTION:
		for x in COARSE_RESOLUTION:
			var tile := Vector2(x,y)
			var corners := [tile,tile+Vector2.DOWN,tile+Vector2.ONE,tile+Vector2.RIGHT]
			var shares := [borders[0] and x==0,borders[3] and y==COARSE_RESOLUTION-1,
				borders[1] and x==COARSE_RESOLUTION-1,borders[2] and y==0]
			var triangles: Array[Vector2] = []
			if true in shares:
				var rim: Array[Vector2] = []
				for i in 4:
					var count: int = ratio if shares[i] else 1
					for j in count:
						rim.append((corners[i] as Vector2).lerp(corners[(i+1)%4],float(j)/float(count)))
				for i in rim.size():
					triangles.append_array([tile+Vector2(0.5,0.5),rim[i],rim[(i+1)%rim.size()]])
			else:
				triangles.assign([corners[0],corners[1],corners[3],corners[1],corners[2],corners[3]])
			for at: Vector2 in triangles:
				if not used.has(at):
					used[at] = points.size()
					points.append(at)
				indices.append(used[at])
	var layout := [points,indices]
	_stitch_layouts[key] = layout
	return layout

func _stitch_coarse_cell(surface: SurfaceTool,origin: Vector2,start: Vector2,step: Vector2,
		borders: Array,first: int,bake_cache: Dictionary={},emit_road: Callable=Callable()) -> int:
	var layout := _stitch_layout(borders)
	var points: PackedVector2Array = layout[0]
	var indices: PackedInt32Array = layout[1]
	var emit := emit_road.is_valid()
	var world_points := PackedVector2Array()
	var height_samples := PackedFloat64Array()
	if emit:
		world_points.resize(points.size())
		height_samples.resize(points.size())
	var extent := float(COARSE_RESOLUTION)
	for i in points.size():
		var p := points[i]
		var q := origin+p*step
		var shared: bool = (is_zero_approx(p.x) and borders[0]) or (is_equal_approx(p.x,extent) and borders[1]) \
				or (is_zero_approx(p.y) and borders[2]) or (is_equal_approx(p.y,extent) and borders[3])
		var cell := _cell(q)
		var h := _baked_height(q,bake_cache,shared)
		var offset := q-start
		surface.set_color(_ground_color(q,h,cell,shared))
		surface.set_normal(_horizon_normal(q,bake_cache,shared))
		surface.add_vertex(Vector3(offset.x,h,-offset.y))
		if emit:
			world_points[i] = q
			height_samples[i] = h
	for index: int in indices:
		surface.add_index(first+index)
	if emit:
		# Preserve original triangle order and the exact pre-mesh terrain
		# samples consumed by the existing road clipping callback.
		for i in range(0,indices.size(),3):
			var a := indices[i]
			var b := indices[i+1]
			var c := indices[i+2]
			emit_road.call(PackedVector2Array([world_points[a],world_points[b],world_points[c]]),
				Vector3(height_samples[a],height_samples[b],height_samples[c]))
	return points.size()

func _horizon_normal(p: Vector2, cache: Dictionary, fine := false) -> Vector3:
	# World-space gradients are identical across separately streamed group
	# edges. At the mixed edge take the same taps as the actual fine tile.
	var sample_key := Vector3(p.x,p.y,1.0 if fine else 0.0)
	if cache.has(sample_key):
		return cache[sample_key]
	var d := CELL/SUBDIVISIONS if fine else CELL/COARSE_RESOLUTION
	var x := Vector2(d,0)
	var z := Vector2(0,d)
	var dx := _baked_height(p+x,cache,fine)-_baked_height(p-x,cache,fine)
	var dz := _baked_height(p+z,cache,fine)-_baked_height(p-z,cache,fine)
	var normal := Vector3(-dx,2.0*d,dz).normalized()
	if cache.size()<COARSE_BAKE_SAMPLE_CAP:
		cache[sample_key] = normal
	return normal

# A chunk can affect the T-junctions in a neighboring coarse group,
# especially when optics asks for one remote tile outside the walking ring.
func _baked_height(p: Vector2,cache: Dictionary,fine := false) -> float:
	# 0/1 belong to normals; 2/3 distinguish coarse and exact fine heights.
	# Positions and source sampling are identical to the uncached path.
	var sample_key := Vector3(p.x,p.y,3.0 if fine else 2.0)
	if cache.has(sample_key):
		return cache[sample_key]
	# Only the choice of lattice changes with chunk ownership. Each source
	# sample is immutable, and is safe to reuse across horizon-tile rebuilds.
	var cell := _cell(p)
	var use_fine := fine or (not bool(cache.get(COARSE_ISOLATED_GROUP,false)) and \
		_horizon_shared_for(p,cache.get(COARSE_ATLAS_OWNERSHIP,chunks)))
	var source_key := Vector3(p.x,p.y,1.0 if use_fine else 0.0)
	var group := _coarse_key(cell)
	var history: Dictionary = _horizon_height_cache.get_or_add(group,{})
	var height: float
	if history.has(source_key):
		height = history[source_key]
	else:
		height = height_at(p) if use_fine else maxf(_roadbed_height(p,_uncut_height(p,cell,true)),WATER_LEVEL)
		if history.size()<HORIZON_HEIGHTS_PER_GROUP:
			history[source_key] = height
	if cache.size()<COARSE_BAKE_SAMPLE_CAP:
		cache[sample_key] = height
	return height

func _invalidate_detail_lod(key: Vector2i) -> void:
	var local := key-_coarse_bake_group*COARSE_GROUP_SIZE
	if local.x>=-1 and local.y>=-1 and local.x<=COARSE_GROUP_SIZE and local.y<=COARSE_GROUP_SIZE:
		# Drop only transient samples. Completed cells still check the
		# fine-neighbor mask and ownership before they can be published.
		_coarse_bake_samples.clear()
	for y in range(-1,2):
		for x in range(-1,2):
			var group := _coarse_key(key+Vector2i(x,y))
			if _coarse.has(group):
				_dirty_coarse[group] = true
	var own := _coarse_key(key)
	if _proxy_bins.has(own):
		_dirty_proxy_groups[own] = true

func _horizon_shared(q: Vector2) -> bool:
	return _horizon_shared_for(q,chunks)

func _horizon_shared_for(q: Vector2,fine: Dictionary) -> bool:
	# Four taps, but usually all taps are in a single cell. Cell coordinates
	# are separable, so the two extreme keys also encode both mixed corners.
	const TAP := Vector2(.14,.14)
	var low := _cell(q-TAP)
	if fine.has(low):
		return true
	var high := _cell(q+TAP)
	if low == high:
		return false
	if fine.has(high):
		return true
	return low.x!=high.x and low.y!=high.y and (fine.has(Vector2i(low.x,high.y)) or fine.has(Vector2i(high.x,low.y)))

func _horizon_height(q: Vector2) -> float:
	return height_at(q) if _horizon_shared(q) else maxf(_roadbed_height(q,_uncut_height(q,_cell(q),true)),WATER_LEVEL)

# Reuse the four neighbors already baked for normals. Rain collects on
# a shallow valley floor or saddle with a contained rim, not on a flat
# plain, crest, or a surface that can drain downhill on one side.
static func rain_hollow_strength(h:float, west:float, east:float, north:float, south:float) -> float:
	var cross_rise := (west+east)*.5-h
	var along_rise := (north+south)*.5-h
	var relief := maxf(cross_rise,along_rise)*.78+maxf(0.0,minf(cross_rise,along_rise))*.22
	var escape := maxf(0.0,h-minf(minf(west,east),minf(north,south)))
	return smoothstep(.065,.46,relief)*(1.0-smoothstep(.11,.74,escape))

static var _fine_index_cache := PackedInt32Array()

static func _fine_terrain_indices() -> PackedInt32Array:
	if _fine_index_cache.is_empty():
		_fine_index_cache.resize(SUBDIVISIONS*SUBDIVISIONS*6)
		var r := SUBDIVISIONS+1
		for y in SUBDIVISIONS:
			for x in SUBDIVISIONS:
				var v := y*r+x
				var i := (y*SUBDIVISIONS+x)*6
				_fine_index_cache[i] = v
				_fine_index_cache[i+1] = v+r
				_fine_index_cache[i+2] = v+1
				_fine_index_cache[i+3] = v+r
				_fine_index_cache[i+4] = v+r+1
				_fine_index_cache[i+5] = v+1
	return _fine_index_cache

func _recent_fine_edge_height_bin(key: Vector2i) -> Dictionary:
	if _fine_edge_heights.has(key):
		var previous: Dictionary = _fine_edge_heights[key]
		_fine_edge_heights.erase(key)
		_fine_edge_heights[key] = previous
		return previous
	if _fine_edge_heights.size()>=FINE_EDGE_CACHE_TILES:
		_fine_edge_heights.erase(_fine_edge_heights.keys()[0])
	var bin: Dictionary = {}
	_fine_edge_heights[key] = bin
	return bin

func _reuse_fine_edge_height(point: Vector2,neighbors: Array[Dictionary]) -> float:
	for other: Dictionary in neighbors:
		if other.has(point):
			return other[point]
	return NAN

func _ensure_chunk(key: Vector2i) -> void:
	if chunks.has(key):
		return
	_invalidate_detail_lod(key)
	var holder := Node3D.new()
	holder.name = "Frontier_%d_%d" % [key.x, key.y]
	add_child(holder)
	var p := _origin(key)
	holder.position = _world(p)
	chunks[key] = holder
	var r := SUBDIVISIONS + 1
	var extent := _cell_extent(key)
	var step_x := extent.x / SUBDIVISIONS
	var step_y := extent.y / SUBDIVISIONS
	var contains_water := false
	var tile_heights := PackedFloat32Array()
	tile_heights.resize(r*r)
	var wet_samples := PackedByteArray()
	wet_samples.resize(r*r)
	# Include one sample beyond the border, so normals agree when adjacent
	# chunks are generated at different times or in different order.
	# Fine terrain shares the same regular triangle topology across
	# every tile. Populate typed arrays directly to avoid multiple
	# SurfaceTool calls on each vertex of a cold streaming tile.
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var moisture := PackedVector2Array()
	points.resize(r*r)
	normals.resize(r*r)
	colors.resize(r*r)
	moisture.resize(r*r)
	var denominator_x := maxf(step_x*2.0,.001)
	var denominator_y := maxf(step_y*2.0,.001)
	var padded_width := r+2
	var padded := PackedFloat32Array()
	padded.resize(padded_width*padded_width)
	var edge_heights: Dictionary = _recent_fine_edge_height_bin(key)
	# A neighboring tile can already own any overlapping padded sample.
	# Test these fixed neighbors once per tile, not every lattice point.
	var neighbors: Array[Dictionary] = []
	for dy in range(-1,2):
		for dx in range(-1,2):
			if dx==0 and dy==0:
				continue
			var near := key+Vector2i(dx,dy)
			if _fine_edge_heights.has(near):
				neighbors.append(_fine_edge_heights[near])
	# Cell axes are separable. Preserve the same Vector2 rounding used by
	# the samples, including clipped extension tiles and padded borders.
	var x_cells := PackedInt32Array()
	var y_cells := PackedInt32Array()
	for i in padded_width:
		var axis := p+Vector2((i-1)*step_x,(i-1)*step_y)
		x_cells.append(_axis_cell(axis.x+HALF))
		y_cells.append(_axis_cell(axis.y))
	for z in padded_width:
		for x in padded_width:
			var sample := p+Vector2((x-1)*step_x,(z-1)*step_y)
			var edge := x<3 or z<3 or x>=padded_width-3 or z>=padded_width-3
			var height := NAN
			if edge:
				height = edge_heights.get(sample,NAN)
				if is_nan(height):
					height = _reuse_fine_edge_height(sample,neighbors)
			if is_nan(height):
				height = _height_sample(sample,Vector2i(x_cells[x],y_cells[z]))
			# Retain the original float evaluation. The eventual terrain
			# grid still rounds every sample exactly once when stored.
			if edge:
				edge_heights[sample] = height
			padded[z*padded_width+x] = height
	for y in r:
		for x in r:
			var delta := Vector2(x * step_x, y * step_y)
			var q := p + delta
			var center := (y+1)*padded_width+x+1
			var h := padded[center]
			tile_heights[y*r+x] = h
			var cell := Vector2i(x_cells[x+1],y_cells[y+1])
			if h < WATER_LEVEL and _water_depth(q,cell) > 0.0 and not _in_tunnel(q,18.0):
				contains_water = true
				wet_samples[y*r+x] = 1
			var dx := (padded[center+1]-padded[center-1])/denominator_x
			var dy := (padded[center+padded_width]-padded[center-padded_width])/denominator_y
			var vertex := y*r+x
			normals[vertex] = Vector3(-dx,1.0,dy).normalized()
			colors[vertex] = _ground_color(q,h,cell)
			var hollow := rain_hollow_strength(h,padded[center-1],padded[center+1],padded[center-padded_width],padded[center+padded_width])
			# UV2 carries rain hollows; the sentinel excludes separate
			# cliff, coarse and architectural batches using this shader.
			moisture[vertex] = Vector2(0.0 if wet_samples[vertex]>0 else hollow,-7.25)
			points[vertex] = Vector3(delta.x,h,-delta.y)
	var packed := []
	packed.resize(Mesh.ARRAY_MAX)
	packed[Mesh.ARRAY_VERTEX] = points
	packed[Mesh.ARRAY_NORMAL] = normals
	packed[Mesh.ARRAY_COLOR] = colors
	packed[Mesh.ARRAY_TEX_UV2] = moisture
	packed[Mesh.ARRAY_INDEX] = _fine_terrain_indices()
	var ground_mesh := ArrayMesh.new()
	var visual := MeshInstance3D.new()
	visual.name = "Terrain"
	visual.material_override = _terrain_mat
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(visual)
	_terrain_samples[key] = tile_heights
	if not legacy_overworld_structures:
		holder.set_meta(&"needs_wilderness_imprint",true)
	# Authored shore dressing, not a replacement for the existing clear water.
	var brine := preload("res://scripts/shore_brine_ice.gd")
	if key==_cell(brine.ANCHOR):
		brine.build(holder,p,Callable(self,&"_rendered_height"))
	_foliage(holder, key, p)
	var imprint: PackedVector2Array=holder.get_meta(&"wilderness_ground_imprint",PackedVector2Array())
	if not imprint.is_empty():
		packed[Mesh.ARRAY_TEX_UV]=imprint
	ground_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,packed)
	visual.mesh=ground_mesh
	if key.y==_grid_min():
		_add_north_cliff_apron(holder,visual.mesh as ArrayMesh)
	if key.y==_grid_max():
		_add_outer_apron(holder,visual.mesh as ArrayMesh,Vector3.FORWARD,"SouthCliffApron")
	if key.x==_grid_max():
		_add_outer_apron(holder,visual.mesh as ArrayMesh,Vector3.RIGHT,"EastCliffApron")
	if key.x==_grid_min():
		_add_outer_apron(holder,visual.mesh as ArrayMesh,Vector3.LEFT,"WestCliffApron")
	if contains_water:
		var water := MeshInstance3D.new()
		water.name = "WaterSurface"
		water.mesh = _water_depth_mesh(tile_heights,wet_samples,step_x,step_y)
		water.position.y = WATER_LEVEL
		water.material_override = _water_mat
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(water)
	_meridian_meadow(holder,p,Vector2(step_x,step_y)*SUBDIVISIONS)
	_build_corridor(holder,key,p)
	_tunnel_works(holder,key,p)
	if legacy_overworld_structures:
		_build_farlight_arrival(holder,key,p)
		_build_relay_road_wayfinding(holder,key,p)
		if windows_expansion_enabled():
			preload("res://scripts/friendly_frontier.gd").build_chunk(holder,p,extent,Callable(self,&"_rendered_height"))
			if key==_cell(FOREST_SCOUT_MARKER):
				_build_forest_survey(holder,p)
		for fort: int in _fort_cells.get(key,_empty):
			var center: Vector2 = site_map(fort)
			var ground := Callable(self,&"_rendered_height")
			FortDistrict.new().build(holder,p,extent,center,fort,ground,true)
			FortressWall.new().build(holder,p,extent,center,fort,ground,_fort_damage)
	for i: int in _site_cells.get(key,_empty):
		if overworld_site_visible(i):
			_landmark(holder,p,i)

	_stream_erosion(holder,key,p)

func _water_depth_mesh(heights: PackedFloat32Array,wet: PackedByteArray,dx: float,dz: float) -> ArrayMesh:
	# Same planar x/z footprint and diagonals as the existing terrain
	# mesh. UV.x holds signed metres, not a texture coordinate. No new
	# sample/physics work, depth texture or per-tile material allocation.
	var r := SUBDIVISIONS+1
	var vertices := PackedVector3Array()
	var depths := PackedVector2Array()
	var triangles := PackedInt32Array()
	vertices.resize(r*r)
	depths.resize(r*r)
	for y in r:
		for x in r:
			var i := y*r+x
			vertices[i] = Vector3(x*dx,0.0,-y*dz)
			depths[i] = Vector2(WATER_LEVEL-heights[i],0.0)
	for y in SUBDIVISIONS:
		for x in SUBDIVISIONS:
			var a := y*r+x
			var b := a+1
			var c := a+r
			var d := c+1
			# A clipped coastline still shares the existing ground z-test.
			# Do not rasterize wholly dry triangles elsewhere in the tile.
			if wet[a]!=0 or wet[b]!=0 or wet[c]!=0:
				triangles.append(a)
				triangles.append(c)
				triangles.append(b)
			if wet[c]!=0 or wet[d]!=0 or wet[b]!=0:
				triangles.append(c)
				triangles.append(d)
				triangles.append(b)
	var packed := []
	packed.resize(Mesh.ARRAY_MAX)
	packed[Mesh.ARRAY_VERTEX] = vertices
	packed[Mesh.ARRAY_TEX_UV] = depths
	packed[Mesh.ARRAY_INDEX] = triangles
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,packed)
	return result

func _stream_erosion(holder: Node3D,key: Vector2i,origin: Vector2) -> void:
	for i in EROSION_LANDMARKS.size():
		var data: Array = EROSION_LANDMARKS[i]
		var at: Vector2 = data[0]
		if i==0:
			at += HUB_MAP
		if _cell(at)!=key:
			continue
		var span: float = data[1]
		var bearing: float = data[3]
		var axis := Vector2(cos(bearing),sin(bearing))
		var floor_height := _rendered_height(at)
		var left := _rendered_height(at-axis*span*.50)-floor_height-float(data[4])*.27
		var right := _rendered_height(at+axis*span*.50)-floor_height-float(data[4])*.27
		var strata: Color = BIOME_HIGH[biome_at(at)].lerp(Color("#bd8d71"),0.61)
		var mesh := GEOLOGY.arch(span,data[2],data[4],left,right,7393+i*97,strata)
		var body := StaticBody3D.new()
		body.name = "ErosionArch%02d"%i
		body.set_meta(&"crackshot_surface_id",SURFACES.id(&"layered_rock"))
		body.position = Vector3(at.x-origin.x,floor_height,origin.y-at.y)
		body.rotation.y = bearing
		body.collision_layer = 1
		body.collision_mask = 0
		holder.add_child(body)
		var view := MeshInstance3D.new()
		view.mesh = mesh
		var wilderness := _wilderness_exclusion.has_area() and not _wilderness_exclusion.has_point(at)
		view.material_override = GEOLOGY.wilderness_finish() if wilderness else GEOLOGY.finish()
		body.add_child(view)
		var collision := CollisionShape3D.new()
		var fitted := mesh.create_trimesh_shape()
		# Thin detail is baked into both tracks; no box across the opening.
		fitted.backface_collision = true
		collision.shape = fitted
		body.add_child(collision)
		if i==3:
			# Four narrow outcrops crown this single route landmark. They
			# stay visual, above the original fitted road arch.
			var crown := MeshInstance3D.new()
			crown.name = "FaultCrown"
			crown.mesh = GEOLOGY.fault_crown(mesh)
			crown.material_override = GEOLOGY.crown_finish()
			crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(crown)


# Preserve the real terrain and impassable boundary. Beyond the exact
# rim, render a geological drop without creating playable terrain.
func _add_north_cliff_apron(holder: Node3D,terrain_mesh: ArrayMesh) -> void:
	const REACH := [0.0,12.0,39.0,105.0,255.0]
	const FALL := [0.0,15.5,26.0,38.0,51.0]
	const FOLD := [0.0,1.8,4.4,8.2,11.6]
	const ROCK := Color("#65727b")
	var data := terrain_mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var stride := SUBDIVISIONS+1
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in REACH.size():
		for i in stride:
			# The near mesh emits its exact north rim as the first row.
			var at := vertices[i]
			var easting := holder.position.x+at.x
			var strata := sin(easting*.016)+.39*sin(easting*.041+1.7)
			at.z = REACH[row]
			at.y += strata*FOLD[row]-FALL[row]
			var rim := normals[i]
			var n := rim if row==0 else Vector3(rim.x,.80,1.16/(.56+float(row))).normalized()
			var tint := colors[i] if row==0 else colors[i].lerp(ROCK,.26+float(row)*.085)
			surface.set_normal(n)
			surface.set_color(tint)
			surface.add_vertex(at)
	for row in REACH.size()-1:
		for i in SUBDIVISIONS:
			var a := row*stride+i
			var b := a+stride
			for idx: int in [a,a+1,b,b,a+1,b+1]:
				surface.add_index(idx)
	var apron := MeshInstance3D.new()
	apron.name = "NorthCliffApron"
	apron.mesh = surface.commit()
	apron.material_override = _terrain_mat
	apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(apron)


# Extend the non-playable scenery outside the eastern, western and southern rims.
# The first row is identical to the streamed terrain. No new physics body.
func _add_outer_apron(holder: Node3D,terrain_mesh: ArrayMesh,outward: Vector3,label: String) -> void:
	const REACH := [0.0,18.0,70.0,190.0,460.0,1050.0]
	const FALL := [0.0,12.0,26.0,46.0,70.0,110.0]
	var data := terrain_mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var stride := SUBDIVISIONS+1
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in REACH.size():
		for i in stride:
			var index := SUBDIVISIONS*stride+i
			if outward==Vector3.RIGHT:
				index=i*stride+SUBDIVISIONS
			elif outward==Vector3.LEFT:
				index=i*stride
			var at := vertices[index]
			var world_at := holder.position+at
			var cross_axis := world_at.z if not is_zero_approx(outward.x) else world_at.x
			var fold := sin(cross_axis*.013)+.35*sin(cross_axis*.043+1.7)
			at+=outward*REACH[row]
			at.y+=fold*float(row)*3.4-FALL[row]
			# At the original western shelf, keep decorative seabed below
			# the continuous offshore surface after the exact welded rim.
			if outward==Vector3.LEFT and row>0 and vertices[index].y<WATER_LEVEL:
				at.y=minf(at.y,WATER_LEVEL-.5)
			var n := normals[index] if row==0 else (Vector3.UP+outward*.46).normalized()
			var tint := colors[index] if row==0 else colors[index].lerp(Color("#65727b"),minf(.76,.13*row))
			surface.set_normal(n)
			surface.set_color(tint)
			surface.add_vertex(at)
	for row in REACH.size()-1:
		for i in SUBDIVISIONS:
			var a := row*stride+i
			var b := a+stride
			var order := [a,a+1,b,b,a+1,b+1] if outward==Vector3.RIGHT else [a,b,a+1,b,b+1,a+1]
			for index: int in order:
				surface.add_index(index)
	var apron := MeshInstance3D.new()
	apron.name=label
	apron.mesh=surface.commit()
	apron.material_override=_terrain_mat
	apron.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(apron)

func _set_collision(key: Vector2i, enabled: bool) -> void:
	if chunks.has(key) and _fort_cells.has(key):
		var tile: Node3D = chunks[key]
		var district := tile.get_node_or_null("FortressDistrict") as Node3D
		if is_instance_valid(district):
			FortDistrict.set_solid(district,enabled)
	if not enabled:
		if colliders.has(key):
			var body: StaticBody3D = colliders[key]
			body.collision_layer = 0
			var fitted := (body.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D
			_dormant_terrain.erase(key)
			if fitted!=null:
				if _dormant_terrain.size()>=DORMANT_TERRAIN_TILE_LIMIT:
					_dormant_terrain.erase(_dormant_terrain.keys()[0])
				_dormant_terrain[key] = fitted
			body.queue_free()
			colliders.erase(key)
		return
	if colliders.has(key):
		if not _encounter_keys.has(key):
			_populate_encounters(key)
		return
	var holder: Node3D = chunks[key]
	var visual: MeshInstance3D = holder.get_node("Terrain")
	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var fitted: ConcavePolygonShape3D = _dormant_terrain.get(key)
	if fitted==null:
		fitted = visual.mesh.create_trimesh_shape()
	else:
		_dormant_terrain.erase(key)
	shape.shape = fitted
	body.add_child(shape)

	holder.add_child(body)
	colliders[key] = body
	if not _encounter_keys.has(key):
		_populate_encounters(key)

func _set_flora_collision(key: Vector2i,enabled: bool) -> void:
	if not enabled:
		if _flora_collision.has(key):
			var old: StaticBody3D = _flora_collision[key]
			old.collision_layer = 0
			var collider := old.get_child(0) as CollisionShape3D
			_remember_dormant_flora(key,collider.shape as ConcavePolygonShape3D,int(old.get_meta(&"fitted_face_bytes")))
			old.queue_free()
			_flora_collision.erase(key)
		return
	if _flora_collision.has(key):
		return
	var holder: Node3D = chunks[key]
	var data_list: Array = holder.get_meta(&"growth_collision",[])
	if data_list.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "GrowthCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var fitted: ConcavePolygonShape3D
	var face_bytes := 0
	if _dormant_flora.has(key):
		var stored: Array = _dormant_flora[key]
		fitted = stored[0]
		face_bytes = stored[1]
		_forget_dormant_flora(key)
	else:
		var faces := _growth_collision_faces(data_list)
		fitted = ConcavePolygonShape3D.new()
		# Set the final sidedness before loading faces to avoid baking twice.
		fitted.backface_collision = true
		fitted.set_faces(faces)
		face_bytes = faces.size() * 12
	body.set_meta(&"fitted_face_bytes",face_bytes)
	_add_prop_collider(body,fitted,Vector3.ZERO)
	holder.add_child(body)
	_flora_collision[key] = body

func _remember_dormant_flora(key: Vector2i, fitted: ConcavePolygonShape3D, face_bytes: int) -> void:
	_forget_dormant_flora(key)
	if face_bytes <= 0 or face_bytes > FLORA_DORMANT_FACE_BYTES:
		return
	while _dormant_flora.size() >= FLORA_DORMANT_TILE_LIMIT or _dormant_flora_face_bytes + face_bytes > FLORA_DORMANT_FACE_BYTES:
		# Dictionary iteration is insertion-ordered; retain the most recent tiles.
		_forget_dormant_flora(_dormant_flora.keys()[0])
	_dormant_flora[key] = [fitted,face_bytes]
	_dormant_flora_face_bytes += face_bytes

func _forget_dormant_flora(key: Vector2i) -> void:
	if not _dormant_flora.has(key):
		return
	_dormant_flora_face_bytes -= int(_dormant_flora[key][1])
	_dormant_flora.erase(key)

func _growth_collision_faces(data_list: Array) -> PackedVector3Array:
	var grown := PackedVector3Array()
	for data: Array in data_list:
		var form: int = data[0]
		var placement: Transform3D = data[1]
		var dims: Vector3 = data[2]
		# Apply the original scale and placement in the same order to
		# packed arrays, without iterating individual triangle vertices.
		var model_scale := Transform3D(Basis.from_scale(dims),Vector3.ZERO)
		grown.append_array(placement*(model_scale*_growth_faces[form]))
	return grown


func _add_prop_collider(body: StaticBody3D, bounds: Shape3D, at: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = bounds
	collision.position = at
	body.add_child(collision)

func _forget_chunk(key: Vector2i) -> void:
	if not _field_cover_job.is_empty() and _field_cover_job.key==key:
		_field_cover_job = {}
	_invalidate_detail_lod(key)
	var holder: Node3D = chunks[key]
	_drop_encounters(key)
	_fort_sockets.erase(key)
	for id: String in _fort_live.keys():
		var guard: CharacterBody3D = _fort_live[id]
		if is_instance_valid(guard) and guard.get_parent()==holder:
			_drop_fort_guard(id)
	colliders.erase(key)
	_dormant_terrain.erase(key)
	_flora_collision.erase(key)
	_forget_dormant_flora(key)
	_terrain_samples.erase(key)
	chunks.erase(key)
	holder.hide()
	holder.queue_free()

func _drop_encounters(key: Vector2i) -> void:
	if not _encounter_keys.has(key):
		return
	for enemy: CharacterBody3D in _encounter_keys[key]:
		if _keep_chase(enemy):
			continue
		enemies.erase(enemy)
		if is_instance_valid(enemy):
			enemy.active = false
			enemy.collision_layer = 0
			enemy.queue_free()
	_encounter_keys.erase(key)

func _finish_growth(surface: SurfaceTool,mat: Material) -> Mesh:
	surface.generate_normals()
	var mesh := surface.commit()
	mesh.surface_set_material(0,mat)
	return mesh

func _ring_point(center: Vector3, radius: float, index: int, sides: int, yaw: float) -> Vector3:
	var angle := TAU*(index%sides)/sides+yaw
	return center+Vector3(cos(angle)*radius,0,sin(angle)*radius)

func _growth_rings(surface: SurfaceTool, centers: Array[Vector3], radii: PackedFloat32Array, colors: PackedColorArray, sides: int, twist: float=0.0) -> void:
	for level in range(centers.size()-1):
		for i in sides:
			var a := _ring_point(centers[level],radii[level],i,sides,twist*level)
			var b := _ring_point(centers[level],radii[level],i+1,sides,twist*level)
			var c := _ring_point(centers[level+1],radii[level+1],i,sides,twist*(level+1))
			var d := _ring_point(centers[level+1],radii[level+1],i+1,sides,twist*(level+1))
			for pair: Array in [[a,level],[b,level],[c,level+1],[b,level],[d,level+1],[c,level+1]]:
				surface.set_color(colors[pair[1]])
				surface.add_vertex(pair[0])
	# Seal ends using exactly the same rim vertices. A branch or crystal can
	# be inspected from above, below and on slopes without seeing through it.
	var top := centers.size()-1
	for level: int in [0,top]:
		for i in sides:
			var a := _ring_point(centers[level],radii[level],i,sides,twist*level)
			var b := _ring_point(centers[level],radii[level],i+1,sides,twist*level)
			for point: Vector3 in ([centers[level],a,b] if level==top else [centers[level],b,a]):
				surface.set_color(colors[level])
				surface.add_vertex(point)

func _create_growth_meshes() -> void:
	_growth_mat = _mat(Color.WHITE,0.88)
	_growth_mat.vertex_color_use_as_albedo = true
	_growth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var stem := Color("#63476b")
	var plate := Color("#a684a9")
	var fleshy := Color("#c4a4c1")
	var ridge := Color("#ffe6e9")
	var dark := Color("#413345")

	# Ribbed umbellas split from a bent stem and show a bright scalloped gill.
	var umbrella := SurfaceTool.new()
	umbrella.begin(Mesh.PRIMITIVE_TRIANGLES)
	_growth_rings(umbrella,[Vector3.ZERO,Vector3(0.08,0.34,0),Vector3(0.02,0.76,0)],[0.14,0.13,0.065],[dark,stem,fleshy],6,0.1)
	_growth_rings(umbrella,[Vector3(0.02,0.76,0),Vector3(0.05,0.71,0),Vector3(0.05,0.79,0),Vector3(0.12,0.91,0),Vector3(0.15,1.00,0)],[0.065,0.48,0.42,0.30,0.008],[stem,ridge,plate,fleshy,stem],8,0.075)
	_growth_rings(umbrella,[Vector3(0,0.32,0.01),Vector3(-0.22,0.49,0.06),Vector3(-0.26,0.58,0.07),Vector3(-0.26,0.66,0.09)],[0.066,0.30,0.24,0.009],[dark,ridge,plate,fleshy],6)
	_growth_mesh.append(_finish_growth(umbrella,_growth_mat))

	# Reef antlers formed by tapering, branching mineralized chimneys.
	var coral := SurfaceTool.new()
	coral.begin(Mesh.PRIMITIVE_TRIANGLES)
	_growth_rings(coral,[Vector3.ZERO,Vector3(0,0.22,0),Vector3(0.04,0.58,0),Vector3(0.16,0.95,0)],[0.24,0.19,0.14,0.015],[dark,plate,stem,ridge],6,0.12)
	for j in 4:
		var angle := TAU*j/4.0
		var dir := Vector3(cos(angle),0,sin(angle))
		_growth_rings(coral,[Vector3(0,0.12,0),dir*0.18+Vector3.UP*0.30,dir*0.36+Vector3.UP*(0.55+0.03*j),dir*0.42+Vector3.UP*(0.69+0.03*j)],[0.14,0.10,0.08,0.009],[dark,plate,fleshy,ridge],5,0.13)
	_growth_mesh.append(_finish_growth(coral,_growth_mat))

	# Fractured crystal growth: three glassy angled faces and a shard cap.
	var crystals := SurfaceTool.new()
	crystals.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 3:
		var off := Vector3(0.0,0.0,0.0) if j==0 else Vector3((-1.0 if j==1 else 1.0)*0.23,0,-0.09)
		var reach := 1.0-float(j)*0.19
		_growth_rings(crystals,[off,off*1.43+Vector3.UP*reach*0.27,off*2.01+Vector3.UP*reach*0.76,off*2.6+Vector3.UP*reach],[0.18,0.19,0.135,0.005],[dark,stem,ridge,fleshy],5,0.06)
	_growth_mesh.append(_finish_growth(crystals,_growth_mat))

	# Tubular bloom with a pale interior, folded mantle and swollen cysts.
	var bloom := SurfaceTool.new()
	bloom.begin(Mesh.PRIMITIVE_TRIANGLES)
	_growth_rings(bloom,[Vector3(0,-0.075,0),Vector3(0.03,0.28,0),Vector3(0.04,0.49,0),Vector3(0.04,0.61,0),Vector3(0.04,0.73,0),Vector3(0.04,0.81,0),Vector3(0.04,0.84,0),Vector3(0.04,0.80,0),Vector3(0.04,0.62,0)],
		[0.29,0.205,0.185,0.23,0.34,0.405,0.375,0.32,0.008],
		[dark,stem,fleshy,plate,fleshy,ridge,plate,dark,dark],12,0.052)
	for side in [-1.0,1.0]:
		var off := Vector3(side*0.22,0,0.09)
		_growth_rings(bloom,[off,off+Vector3.UP*0.25,off*1.4+Vector3.UP*0.42,off*1.5+Vector3.UP*0.53],[0.10,0.17,0.14,0.010],[dark,stem,plate,ridge],5,0.09)
	_growth_mesh.append(_finish_growth(bloom,_growth_mat))
	# Eroded tilted basalt fins and rounded copper pillows read as large
	# geology rather than a repeating set of plants from a ridge viewpoint.
	var fins := SurfaceTool.new()
	fins.begin(Mesh.PRIMITIVE_TRIANGLES)
	var basalt := Color("#3b4144")
	var rust := Color("#9a6855")
	for j in 3:
		var x := (j-1)*0.30
		var peak := 1.0-float(j)*0.18
		_growth_rings(fins,[Vector3(x,0,0),Vector3(x-0.08,peak*0.34,0),Vector3(x-0.18,peak*0.76,0.02),Vector3(x-0.23,peak,0.04)],[0.26,0.26,0.20,0.08],[basalt,basalt,rust,rust],5,0.21)
	_growth_mesh.append(_finish_growth(fins,_growth_mat))
	var pumice := SurfaceTool.new()
	pumice.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ochre := Color("#b28255")
	for j in 3:
		var shift := Vector3((j-1)*0.47,0,-0.085*j)
		_growth_rings(pumice,[shift-Vector3.UP*0.08,shift+Vector3.UP*0.16,shift+Vector3.UP*(0.36+0.12*j),shift+Vector3.UP*(0.52+0.12*j)],[0.36,0.49,0.43,0.06],[basalt,rust,ochre,rust],6,0.31+0.14*j)
	_growth_mesh.append(_finish_growth(pumice,_growth_mat))
	var understory := ShaderMaterial.new()
	understory.shader = UNDERSTORY_SHADER
	var canopy_motion := preload("res://materials/basin_canopy_bark.tres").duplicate() as ShaderMaterial
	canopy_motion.set_shader_parameter(&"use_environment_clock",true)
	for biome in BIOME_BASE.size():
		_growth_mesh.append(_flora_species.canopy(biome,canopy_motion,true))
		_undergrowth_mesh.append(_flora_species.understory(biome,understory,true))
		_field_cover_meshes.append(_flora_species.field_cover(biome,understory,true))
	for kind in range(BasinFlora.ORIGINAL_GROUND_COUNT,BasinFlora.GROUND_NAMES.size()):
		_undergrowth_mesh.append(_flora_species.understory(kind,understory,true))
	var glow_mat := _mat(Color.WHITE,0.47)
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("#d2a4f3")
	glow_mat.emission_energy_multiplier = 0.34
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pin := SphereMesh.new()
	pin.radial_segments = 6
	pin.rings = 2
	pin.material = glow_mat
	_glow_pin_mesh = pin


func _batch(holder: Node3D, label: String, mesh: Mesh, instances: Array, colors: Array = []) -> void:
	if instances.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = not colors.is_empty()
	multi.mesh = mesh
	multi.instance_count = instances.size()
	for i in instances.size():
		multi.set_instance_transform(i,instances[i])
		if multi.use_colors:
			multi.set_instance_color(i,colors[i])
	var vis := MultiMeshInstance3D.new()
	vis.name = label
	vis.multimesh = multi
	# Apply the finish only when emitting a real draw. The export canopy
	# collector overrides _batch and deliberately never creates rocks.
	if label in ["AlienFormation4","AlienFormation5"]:
		vis.material_override = Nature.world_finish()
	vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(vis)

func _add_natural_formation(holder: Node3D,origin: Vector2,at: Vector2,height: float,kind: int) -> void:
	var mesh := Nature.mesh(kind)
	var bounds := mesh.get_aabb()
	var body := StaticBody3D.new()
	body.name = "NaturalFormation%02d"%kind
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta(&"crackshot_surface_id",SURFACES.id(&"layered_rock"))
	var center := bounds.get_center()
	body.position = Vector3(at.x-origin.x-center.x,height-bounds.position.y-.12,origin.y-at.y-center.z)
	holder.add_child(body)
	var model := MeshInstance3D.new()
	model.mesh=mesh
	model.material_override=Nature.world_finish()
	model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(model)
	var shape := CollisionShape3D.new()
	shape.shape=Nature.collision_shape(kind)
	body.add_child(shape)

func _growth_clearance(q: Vector2, clearance: float) -> bool:
	return _growth_clearance_in_cell(q,clearance,_cell(q))

func _growth_clearance_in_cell(q: Vector2,clearance: float,key: Vector2i,local_trails: Variant=null) -> bool:
	# The port ramp extends beyond the original station vegetation
	# exclusion circle. Reserve the lane and its dirt runout, including
	# the maximum footprint of the sampled tree or rock.
	var port:=_port_ramp_map_local(q)
	if absf(port.x)<7.5+clearance and port.y>=96.0-clearance and port.y<=190.0+clearance:
		return false
	if (q.y<22.0 and absf(q.x)<29.0) or _fort_index_in_cell(q,key)>=0 \
			or (_tunnel_bins.has(key) and _in_tunnel(q,clearance+9.0)):
		return false
	if windows_expansion_enabled() and not _core_key(key) and (
		not preload("res://scripts/frontier_waypoints.gd").clears_foundation(q) or
		not preload("res://scripts/friendly_frontier.gd").clears_foundation(q)):
		return false
	if _trail_distance(q,key,local_trails)<clearance:
		return false
	for index: int in _site_bins.get(key,_empty):
		var site: Vector2 = site_map(index)
		var exclusion := 192.0 if index==HUB_SITE else (34.0 if POIS[index][2]=="anomaly" else 58.0)
		if site.distance_squared_to(q)<exclusion*exclusion:
			return false
	for worksite: Vector2 in _route_bins.get(key,_empty):
		if q.distance_squared_to(worksite)<35.0*35.0:
			return false
	return true

# The regular Basin terrain gets the wild finish; specialized ground
# materials bypass it. Reserve the keep and its full arrival apron.
func _style_wilderness_canopy(batch: MultiMeshInstance3D, key: Vector2i) -> void:
	# Existing sun cascades limit shadow distance. Do not enable large
	# vegetation casters on the web renderer or near authored architecture.
	var tile := Rect2(_origin(key),_cell_extent(key))
	var outside := not _wilderness_exclusion.intersects(tile)
	var should_cast := _wilderness_canopy_shadows and not OS.has_feature("web") and not legacy_overworld_structures 		and _wilderness_exclusion.has_area() and outside
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if should_cast 		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_wilderness_canopy_shadows_enabled(enabled: bool) -> void:
	_wilderness_canopy_shadows=enabled
	for key: Vector2i in chunks:
		var tile: Node3D=chunks[key]
		for title: String in BasinFlora.LARGE_NAMES:
			var batch := tile.get_node_or_null(title.replace(" ","")) as MultiMeshInstance3D
			if batch!=null:
				_style_wilderness_canopy(batch,key)

func set_wilderness_ground_exclusion(footprint: Rect2) -> void:
	_wilderness_exclusion=footprint.grow(67.0)
	var a := _world(footprint.position,0.0)
	var b := _world(footprint.end,0.0)
	var protection := Vector4(minf(a.x,b.x),minf(a.z,b.z),maxf(a.x,b.x),maxf(a.z,b.z))
	_terrain_mat.set_shader_parameter(&"wilderness_keep_rect",protection)
	for water: ShaderMaterial in [_water_mat,_offshore_mat]:
		if water!=null:
			water.set_shader_parameter(&"wilderness_water_protection",protection)
			water.set_shader_parameter(&"wilderness_water_finish",1.0)
	_terrain_mat.set_shader_parameter(&"wilderness_ground_finish",1.0)
	_terrain_mat.set_shader_parameter(&"wilderness_gravel_scan",preload("res://art/wilderness_ground/gravel_relief.png"))
	_terrain_mat.set_shader_parameter(&"wilderness_dirt_scan",preload("res://art/wilderness_ground/dirt_relief.png"))
	_terrain_mat.set_shader_parameter(&"wilderness_grass_scan",preload("res://art/wilderness_ground/grass_relief.png"))
	_terrain_mat.set_shader_parameter(&"wilderness_sand_scan",preload("res://art/wilderness_ground/sand_relief.png"))
	_terrain_mat.set_shader_parameter(&"wilderness_stone_scan",preload("res://art/wilderness_ground/stone_relief.png"))
	_terrain_mat.set_shader_parameter(&"wilderness_clay_scan",preload("res://art/wilderness_ground/clay_relief.png"))
	_terrain_mat.set_shader_parameter(&"wilderness_clay_plate_scan",preload("res://art/wilderness_ground/clay_plates_relief.png"))
	_terrain_mat.set_shader_parameter(&"wilderness_scan_weight",.91)
	set_wilderness_canopy_shadows_enabled(_wilderness_canopy_shadows)

func _style_ground_adornments(batch: MeshInstance3D) -> void:
	if batch.name==&"WildernessShortGrass":
		batch.visible=_undergrowth_quality<2
		batch.visibility_range_end=[122.0,94.0,60.0][_undergrowth_quality]
	else:
		batch.visibility_range_end=[98.0,80.0,58.0][_undergrowth_quality]
	batch.visibility_range_end_margin=19.0

func set_graphics_ground_foliage(level: int) -> void:
	var next := clampi(level,0,UNDERGROWTH_RATIOS.size()-1)
	if _undergrowth_quality==next:
		return
	_undergrowth_quality = next
	for tile: Node3D in chunks.values():
		var fern := tile.get_node_or_null("WildernessFronds") as MeshInstance3D
		if fern!=null:
			_style_ground_adornments(fern)
		for kind in 12:
			var brush := tile.get_node_or_null(WILD_BRUSH_TAG+str(kind)) as MultiMeshInstance3D
			if brush!=null:
				_style_ground_foliage(brush)
		for name in ["WildernessTumbleweeds","WildernessWindSand","WildernessDriftingLeaves"]:
			var wind := tile.get_node_or_null(name) as MultiMeshInstance3D
			if wind!=null:
				wind.visible=_undergrowth_quality<2 or name=="WildernessTumbleweeds"
		var grass := tile.get_node_or_null("WildernessShortGrass") as MeshInstance3D
		if grass!=null:
			_style_ground_adornments(grass)
		for label: String in BasinFlora.GROUND_NAMES:
			var batch := tile.get_node_or_null(label.replace(" ","")) as MultiMeshInstance3D
			if is_instance_valid(batch):
				_style_ground_foliage(batch)
		for biome in _field_cover_meshes.size():
			var cover := tile.get_node_or_null(FIELD_COVER_PREFIX+str(biome)) as MultiMeshInstance3D
			if is_instance_valid(cover):
				_style_ground_foliage(cover)
		for label: StringName in MeridianMosaic.LABELS:
			var batch := tile.get_node_or_null(NodePath(label)) as MultiMeshInstance3D
			if is_instance_valid(batch):
				_style_ground_foliage(batch)

func _style_ground_foliage(batch: MultiMeshInstance3D) -> void:
	# Never regenerate tiles or touch solid canopy transforms. Only
	# noncolliding understory budgets change, including in loaded chunks.
	var instances := batch.multimesh.instance_count
	# Ground-fill batches have denser full-quality placement than the
	# detailed understory models. Preserve lower-cost presets for them.
	var ratio: float = UNDERGROWTH_RATIOS[_undergrowth_quality]
	if str(batch.name).begins_with(FIELD_COVER_PREFIX):
		ratio = [1.0,.48,.26][_undergrowth_quality]
	elif str(batch.name).begins_with(WILD_BRUSH_TAG):
		ratio = [1.0,.57,.29][_undergrowth_quality]
	batch.multimesh.visible_instance_count = -1 if _undergrowth_quality==0 else mini(instances,ceili(instances*ratio))
	batch.visibility_range_end = [122.0,90.0,62.0][_undergrowth_quality] if str(batch.name).begins_with(WILD_BRUSH_TAG) \
		else UNDERGROWTH_RANGES[_undergrowth_quality]
	batch.visibility_range_end_margin = 22.0

func _meridian_meadow(holder: Node3D, p: Vector2, extent: Vector2) -> void:
	var tile := Rect2(p,extent)
	if not MeridianMosaic.intersects(tile):
		return
	var forms := _sample_meridian_meadow(tile)
	if _meridian_mosaic_meshes.is_empty():
		for kind in MeridianMosaic.LABELS.size():
			_meridian_mosaic_meshes.append(MeridianMosaic.make(kind,_undergrowth_mesh[0].surface_get_material(0)))
	for i in forms.size():
		if forms[i].is_empty():
			continue
		var title: StringName = MeridianMosaic.LABELS[i]
		var placements: Array = []
		var pigments: Array = []
		for plant: Array in forms[i]:
			placements.append(plant[1])
			pigments.append(plant[2])
		_batch(holder,title,_meridian_mosaic_meshes[i],placements,pigments)
		var batch := holder.get_node(NodePath(title)) as MultiMeshInstance3D
		batch.extra_cull_margin = FOLIAGE_VIEW_BEND_MARGIN
		_style_ground_foliage(batch)

func _sample_meridian_meadow(tile: Rect2) -> Array:
	var sample_height := Callable(self,&"_rendered_height")
	var key := _cell(tile.position+tile.size*.5)
	if tile.position==_origin(key) and tile.size==_cell_extent(key) and _terrain_samples.has(key):
		# Most of the meadow's three height taps per plant stay on the
		# resident fine tile. Slope taps crossing the rim still use the
		# ordinary sampler, including when the neighbor is unloaded.
		sample_height = _cover_height.bind(tile.position,tile.end,tile.size/SUBDIVISIONS,_terrain_samples[key])
	return MeridianMosaic.sample(tile,_growth_clearance,sample_height,WATER_LEVEL)

func field_cover_budget(key: Vector2i, enhanced := true, web := OS.has_feature("web")) -> Vector2:
	if not enhanced:
		return Vector2(LEGACY_FIELD_COVER_STEP,LEGACY_FIELD_COVER_CAP)
	var recorded := key in [_cell(FOOTHILL_COVER_REFERENCE),_cell(FIELD_COVER_REFERENCE)]
	if recorded:
		return Vector2(WEB_FOOTHILL_COVER_STEP,WEB_FOOTHILL_COVER_CAP) if web else Vector2(FOOTHILL_COVER_STEP,FOOTHILL_COVER_CAP)
	return Vector2(WEB_FIELD_COVER_STEP,WEB_FIELD_COVER_CAP) if web else Vector2(FIELD_COVER_STEP,FIELD_COVER_CAP)

func _field_cover(holder: Node3D,key: Vector2i, origin: Vector2, extent: Vector2, enhanced := true,use_resident_grid:=true) -> void:
	var job := _prepare_field_cover(holder,key,origin,extent,enhanced,use_resident_grid)
	if _background_field_cover:
		_field_cover_job = job
	else:
		_sample_field_cover(job,-1)
		_publish_field_cover(job)

func _field_cover_distance_squared(at: Vector2,key: Vector2i) -> float:
	var start := _origin(key)
	return at.distance_squared_to(at.clamp(start,start+_cell_extent(key)))

func _finish_field_cover_job() -> void:
	var job := _field_cover_job
	_field_cover_job = {}
	if is_instance_valid(job.holder) and not job.holder.is_queued_for_deletion():
		_sample_field_cover(job,-1)
		_publish_field_cover(job)

# Supplemental field-cover candidates use one fixed clearance in one tile.
# If no exclusion can reach that tile, skip hundreds of identical bin
# lookups. Keep the per-position check for boundaries and outer foundations.
func _field_cover_tile_has_exclusions(key: Vector2i,origin: Vector2,extent: Vector2) -> bool:
	if (windows_expansion_enabled() and not _core_key(key)) \
			or _fort_cells.has(key) or _tunnel_bins.has(key) or _trail_bins.has(key) \
			or _site_bins.has(key) or _route_bins.has(key):
		return true
	var far := origin+extent
	if origin.y<=22.05 and origin.x<=29.05 and far.x>=-29.05:
		return true
	var a := _port_ramp_map_local(origin)
	var b := _port_ramp_map_local(far)
	# Transform is only component sign + translation. Pad the test so
	# floating-point rounding at the tile or exclusion rim stays conservative.
	var margin := FIELD_COVER_CLEARANCE+.05
	return minf(a.x,b.x)<=7.5+margin and maxf(a.x,b.x)>=-7.5-margin \
		and minf(a.y,b.y)<=190.0+margin and maxf(a.y,b.y)>=96.0-margin

# A busy road tile can hold dozens of segments even though each grass
# candidate can only see the ones within its fixed 12 m clearance.
# This short-lived broad phase never changes the original precise distance
# test or the seeded scatter pass, and is not serialized into the world.
const FIELD_COVER_TRAIL_BUCKET := 16.0

func _field_cover_trail_bins(key: Vector2i,origin: Vector2,extent: Vector2) -> Variant:
	var edges: Array = _trail_bins.get(key,_empty)
	if edges.size()<16:
		return null
	var buckets := {}
	var last := Vector2i((extent/FIELD_COVER_TRAIL_BUCKET).floor())
	var tile := Rect2(Vector2.ZERO,extent).grow(.05)
	for edge: Vector4 in edges:
		var a := Vector2(edge.x,edge.y)-origin
		var b := Vector2(edge.z,edge.w)-origin
		# Roundoff must not drop a boundary candidate. Degenerate geometry
		# keeps the unfiltered sampler and its established distance behavior.
		if a==b:
			return null
		var bounds := Rect2(a,b-a).abs().grow(FIELD_COVER_CLEARANCE+.05)
		if not bounds.intersects(tile,true):
			continue
		var lo := Vector2i((bounds.position/FIELD_COVER_TRAIL_BUCKET).floor()).clamp(Vector2i.ZERO,last)
		var hi := Vector2i((bounds.end/FIELD_COVER_TRAIL_BUCKET).floor()).clamp(Vector2i.ZERO,last)
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var bucket := Vector2i(x,y)
				if not buckets.has(bucket):
					buckets[bucket] = []
				buckets[bucket].append(edge)
	return buckets

func _prepare_field_cover(holder: Node3D,key: Vector2i,origin: Vector2,extent: Vector2,enhanced: bool,use_resident_grid: bool) -> Dictionary:
	# Fill suitable gaps with short, non-solid plants. Keep the original
	# habitat roster and roaming/collision seed untouched, and leave the
	# planted Meridian meadow, dry summits and submerged soil as authored.
	# These candidates and their .8 m slope taps live in the detail
	# lattice already published for this tile. Nonresident caller data
	# still takes the general path, with the exact same triangle formula.
	var grid := PackedFloat32Array()
	if use_resident_grid and origin==_origin(key) and extent==_cell_extent(key):
		grid = _terrain_samples.get(key,grid)
	var lattice_step := extent/SUBDIVISIONS
	var tile_end := origin+extent
	var scatter := RandomNumberGenerator.new()
	scatter.seed = 84173+key.x*913373+key.y*28471
	var positions: Array = [[],[],[],[],[],[]]
	var tones: Array = [[],[],[],[],[],[]]
	var budget := field_cover_budget(key,enhanced)
	var step := budget.x
	var cap := int(budget.y)
	var nx := ceili(extent.x/step)
	var nz := ceili(extent.y/step)
	var candidates: Array[Vector2i] = []
	for z in nz:
		for x in nx:
			candidates.append(Vector2i(x,z))
	# Tile-local shuffle distributes the cap over the entire tile.
	# Reduced/Sparse presets retain coverage across the whole tile.
	for i in range(candidates.size()-1,0,-1):
		var swap := scatter.randi_range(0,i)
		var cell := candidates[swap]
		candidates[swap] = candidates[i]
		candidates[i] = cell
	return {"holder":holder,"key":key,"origin":origin,"extent":extent,"grid":grid,"lattice_step":lattice_step,
		"tile_end":tile_end,"scatter":scatter,"positions":positions,"tones":tones,"cap":cap,"step":step,"candidates":candidates,
		"kept":0,"cursor":0,"check_clearance":not use_resident_grid or _field_cover_tile_has_exclusions(key,origin,extent),
		"trail_buckets":_field_cover_trail_bins(key,origin,extent)}

func _sample_field_cover(job: Dictionary,deadline: int) -> bool:
	var cursor: int = job.cursor
	var kept: int = job.kept
	var candidates: Array[Vector2i] = job.candidates
	var scatter: RandomNumberGenerator = job.scatter
	var step: float = job.step
	var extent: Vector2 = job.extent
	var origin: Vector2 = job.origin
	var key: Vector2i = job.key
	var lattice_step: Vector2 = job.lattice_step
	var tile_end: Vector2 = job.tile_end
	var grid: PackedFloat32Array = job.grid
	var positions: Array = job.positions
	var tones: Array = job.tones
	var cap: int = job.cap
	var check_clearance: bool = job.check_clearance
	var trail_buckets: Variant = job.trail_buckets
	while cursor<candidates.size() and kept<cap:
		if deadline>=0 and cursor%16==0 and Time.get_ticks_usec()>=deadline:
			break
		var slot := candidates[cursor]
		cursor += 1
		var offset := (Vector2(slot)+Vector2(scatter.randf_range(.10,.90),scatter.randf_range(.10,.90)))*step
		if offset.x>=extent.x or offset.y>=extent.y:
			continue
		var cover_at := origin+offset
		var lift := 1.0-smoothstep(100.0,240.0,cover_at.distance_to(FIELD_COVER_REFERENCE))
		var mottled := _noise.get_noise_2d(cover_at.x*.31+91.0,cover_at.y*.31-180.0)
		if scatter.randf() > .57 + lift*.18 + smoothstep(-.35,.33,mottled)*.23:
			continue
		if MeridianMosaic.contains(cover_at) and MeridianMosaic.coverage(cover_at)>.35:
			continue
		if _cell(cover_at)!=key:
			continue
		var h := _cover_height(cover_at,origin,tile_end,lattice_step,grid)
		if h<WATER_LEVEL+.80 or h>360.0:
			continue
		# Keep both taps on this resident tile. Otherwise a neighboring
		# tile's streaming order can slightly change the slope at a seam.
		var x_tap := .8 if offset.x+.8<extent.x else -.8
		var y_tap := .8 if offset.y+.8<extent.y else -.8
		var dx := (_cover_height(cover_at+Vector2(x_tap,0.0),origin,tile_end,lattice_step,grid)-h)*signf(x_tap)
		var dy := (_cover_height(cover_at+Vector2(0.0,y_tap),origin,tile_end,lattice_step,grid)-h)*signf(y_tap)
		if maxf(absf(dx),absf(dy))>.62:
			continue
		# Reject unsuitable ground before walking road and structure bins.
		if check_clearance:
			var nearby: Variant = null
			if trail_buckets!=null:
				var bucket := Vector2i(((cover_at-origin)/FIELD_COVER_TRAIL_BUCKET).floor())
				nearby = trail_buckets.get(bucket,_empty)
			if not _growth_clearance_in_cell(cover_at,FIELD_COVER_CLEARANCE,key,nearby):
				continue
		var kind := biome_at(cover_at)
		var envelope := BasinFlora.field_growth_envelope(kind)
		var width := scatter.randf_range(envelope.x,envelope.y)
		var height := scatter.randf_range(envelope.z,envelope.w)
		var slope := Vector3(-dx,.8,dy).normalized()
		var lean := Basis(Quaternion(Vector3.UP,slope))
		var yaw := Basis(Vector3.UP,scatter.randf_range(-PI,PI))
		var pose := Transform3D((lean*yaw).scaled_local(Vector3(width,height,width)),Vector3(offset.x,h-.055,-offset.y))
		positions[kind].append(pose)
		tones[kind].append(BasinFlora.ground_tint(kind,scatter.randf()))
		kept += 1
	job.kept = kept
	job.cursor = cursor
	return kept>=cap or cursor>=candidates.size()

func _publish_field_cover(job: Dictionary) -> void:
	var holder: Node3D = job.holder
	var positions: Array = job.positions
	var tones: Array = job.tones
	for biome in positions.size():
		if positions[biome].is_empty():
			continue
		var label := FIELD_COVER_PREFIX+str(biome)
		_batch(holder,label,_field_cover_meshes[biome],positions[biome],tones[biome])
		var planted := holder.get_node(label) as MultiMeshInstance3D
		planted.extra_cull_margin = FOLIAGE_VIEW_BEND_MARGIN
		_style_ground_foliage(planted)
	holder.set_meta(&"flora_supplement_count",job.kept)

func _cover_height(p: Vector2,origin: Vector2,tile_end: Vector2,step: Vector2,grid: PackedFloat32Array) -> float:
	# A tap exactly on the far edge belongs to the next tile. Leave it
	# to the ordinary map sampler instead of forcing it onto our rim.
	if grid.is_empty() or p.x>=tile_end.x or p.y>=tile_end.y or p.x<origin.x or p.y<origin.y:
		return _rendered_height(p)
	return _resident_triangle_height((p-origin)/step,SUBDIVISIONS,grid)

# Bake a soft contact stain from real canopy positions into the same fine
# terrain mesh. The interior falloff meets neighboring tiles at zero.
func _wilderness_imprint(holder: Node3D, p: Vector2, extent: Vector2,
		canopies: Array[Vector2]) -> void:
	if not holder.has_meta(&"needs_wilderness_imprint") or canopies.is_empty() 			or not _wilderness_exclusion.has_area() or _wilderness_exclusion.intersects(Rect2(p,extent)):
		return
	var count := SUBDIVISIONS+1
	var result := PackedVector2Array()
	result.resize(count*count)
	var step := extent/float(SUBDIVISIONS)
	for at in canopies:
		var local := at-p
		var grid := Vector2i((local/step).floor())
		for y in range(maxi(1,grid.y-2),mini(count-1,grid.y+4)):
			for x in range(maxi(1,grid.x-2),mini(count-1,grid.x+4)):
				var cell := Vector2(x,y)*step
				var rim_vec := cell.min(extent-cell)
				var rim := smoothstep(0.0,maxf(step.x,step.y)*1.29,minf(rim_vec.x,rim_vec.y))
				var radius := (cell-local).length()
				var weight := (1.0-smoothstep(2.0,13.0,radius))*rim
				var i := y*count+x
				result[i]=Vector2(maxf(result[i].x,weight),0.0)
	holder.set_meta(&"wilderness_ground_imprint", result)

func _wilderness_brush(holder: Node3D,key:Vector2i,p:Vector2,extent:Vector2,
		canopies:Array[Vector2],herbs:Array[Vector2],grid:PackedFloat32Array) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=574111+key.x*91193+key.y*8111
	var groups:Array[Array]=[[],[],[],[],[],[],[],[],[],[],[],[]]
	var tones:Array[Array]=[[],[],[],[],[],[],[],[],[],[],[],[]]
	var sites:Array[Vector2]=[]
	var step:=extent/float(SUBDIVISIONS)
	var end:=p+extent
	var hub:=site_map(HUB_SITE)
	var count:=0
	for i in 124:
		if count>=WILD_BRUSH_CAP: break
		var start:=p+extent*Vector2(rng.randf(),rng.randf())
		var habitat:=biome_at(start)
		# Woodland growth gathers at trunks; dry rosettes occupy exposed
		# ground. Reeds follow existing streamside herbs in elongated drifts.
		var canopy_share:float=[.59,.46,.29,.83,.25,.49][habitat]
		var herb_share:float=[.29,.40,.58,.15,.42,.37][habitat]
		var selector:=fposmod(float(i)*.754877666+.255,1.0)
		if not canopies.is_empty() and selector<canopy_share:
			start=canopies[rng.randi_range(0,canopies.size()-1)]
		elif not herbs.is_empty() and selector<canopy_share+herb_share:
			start=herbs[rng.randi_range(0,herbs.size()-1)]
		var angle:=rng.randf()*TAU
		var clump:Vector2=[Vector2(1.18,.94),Vector2(1.39,.67),Vector2(.71,1.53),
			Vector2(.94,.90),Vector2(1.32,1.34),Vector2(.94,1.08)][habitat]
		var q:=start+clump*Vector2(cos(angle),sin(angle))*rng.randf_range(2.27,7.22)
		if not Rect2(p,extent).has_point(q) or not map_bounds().has_point(q) or q.distance_squared_to(hub)<264.0*264.0:
			continue
		var h:=_cover_height(q,p,end,step,grid)
		if h<WATER_LEVEL+1.0 or h>358.0: continue
		var hx:=_cover_height(q+Vector2(.70,0),p,end,step,grid)-h
		var hy:=_cover_height(q+Vector2(0,.70),p,end,step,grid)-h
		if maxf(absf(hx),absf(hy))>.49: continue
		var world_pos:=_world(q,h)
		if h<104.0 and WildernessWind._sand_score(Vector2(world_pos.x,world_pos.z),1.0-Vector3(-hx,.70,hy).normalized().y)>.64:
			continue
		if not _growth_clearance_in_cell(q,18.5,key): continue
		var spaced:=true
		for site in sites:
			if site.distance_squared_to(q)<3.91:
				spaced=false
				break
		if not spaced: continue
		var kind:=biome_at(q)
		var tall:=rng.randf_range(.72,1.91)
		var wide:=rng.randf_range(.63,1.58)
		# Keep the same seed and exclusion zones, but separate the visual profiles.
		var proportions: Vector2=[Vector2(1.04,1.0),Vector2(.91,1.06),Vector2(.82,1.17),
			Vector2(1.35,.95),Vector2(1.27,.83),Vector2(1.12,.80)][kind]
		tall*=proportions.y
		wide*=proportions.x
		var local:=q-p
		var yaw:=rng.randf_range(-PI,PI)
		var root_at:=Vector3(local.x,h-.035,-local.y)
		# Signature forms dominate, with ordinary ferns concentrated in sheltered biomes.
		var signature_share: float=[.74,.82,.91,.59,.90,.84][kind]
		var form:=kind+6 if fposmod(float(i)*.618034,1.0)<signature_share else kind
		groups[form].append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3(wide,tall,wide)),root_at))
		tones[form].append(Color.WHITE.lerp(BasinFlora.ground_tint(kind,rng.randf()),.65))
		sites.append(q)
		count+=1
	if count==0: return
	if _wild_brush_meshes.is_empty():
		var plant_rng:=RandomNumberGenerator.new()
		plant_rng.seed=8259771
		for family in 12:
			var profile: Array[Dictionary]=[{"at":Vector3.ZERO,"up":Vector3.UP,
				"scale":1.45,"kind":family%6,"brush":true,"variant":0 if family<6 else 1}]
			var model:=WildernessFronds.make(profile,plant_rng)
			model.surface_set_material(0,WildernessFronds.material())
			_wild_brush_meshes.append(model)
	for kind in 12:
		if groups[kind].is_empty(): continue
		var label:=WILD_BRUSH_TAG+str(kind)
		_batch(holder,label,_wild_brush_meshes[kind],groups[kind],tones[kind])
		var brush:=holder.get_node_or_null(label) as MultiMeshInstance3D
		if brush!=null:
			brush.extra_cull_margin=.18
			_style_ground_foliage(brush)
	holder.set_meta(&"wilderness_brush_sites",sites)

func _wilderness_scree(holder: Node3D,key: Vector2i,p: Vector2,extent: Vector2,
		canopies: Array[Vector2],herbs: Array[Vector2],heights: PackedFloat32Array) -> void:
	if legacy_overworld_structures or not _wilderness_surface_depth:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed=92821+key.x*741193+key.y*96401
	var groups: Array[Dictionary]=[]
	var accepted: Array[Vector2]=[]
	var endpoints := p+extent
	var step := extent/SUBDIVISIONS
	var habitat := map_bounds()
	var hub := site_map(HUB_SITE)
	for i in 38:
		if groups.size()>=WildernessScree.MAX_SITES:
			break
		# Most rocks emerge along the same strips as the plants, like
		# an exposed bit of parent material, rather than a separate grid.
		var q := p+Vector2(rng.randf(),rng.randf())*extent
		if herbs.size()>0 and i<24:
			var plant := herbs[rng.randi_range(0,herbs.size()-1)]
			var angle := rng.randf()*TAU
			q=plant+Vector2(cos(angle),sin(angle))*rng.randf_range(1.4,4.4)
		var scale := rng.randf_range(.52,1.18)
		if _cell(q)!=key or not habitat.has_point(q) or _wilderness_exclusion.has_point(q) or q.distance_squared_to(hub)<245.0*245.0:
			continue
		if not _growth_clearance_in_cell(q,23.0,key):
			continue
		var h := _cover_height(q,p,endpoints,step,heights)
		if h<WATER_LEVEL+.36 or h>410.0:
			continue
		var sx := _cover_height(q+Vector2(.85,0),p,endpoints,step,heights)-h
		var sz := _cover_height(q+Vector2(0,-.85),p,endpoints,step,heights)-h
		if maxf(absf(sx),absf(sz))>.54:
			continue
		var blocked := false
		for pt in accepted:
			if pt.distance_squared_to(q)<38.0:
				blocked=true
				break
		if blocked:
			continue
		for pt in canopies:
			if pt.distance_squared_to(q)<7.6:
				blocked=true
				break
		if blocked:
			continue
		accepted.append(q)
		var local := q-p
		groups.append({"at":Vector3(local.x,h-.055,-local.y),
			"kind":biome_at(q),"up":Vector3(-sx,.85,-sz).normalized(),"scale":scale})
	var mesh := WildernessScree.make(groups,rng)
	if mesh==null:
		return
	var visual := MeshInstance3D.new()
	visual.name=&"WildernessScree"
	visual.mesh=mesh
	visual.material_override=WildernessScree.material(STONE_ALBEDO)
	visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end=153.0
	visual.visibility_range_end_margin=26.0
	holder.add_child(visual)
	holder.set_meta(&"wilderness_scree_sites",accepted)
	# Tuck fronds into the lee of some real rock groupings. Use the
	# ground sampler again so they're rooted on irregular slopes.
	var fern_entries: Array[Dictionary] = []
	var fern_centers: Array[Vector2] = []
	for i in accepted.size():
		if i%3==2:
			continue
		var basis: Dictionary=groups[i]
		var angle := rng.randf()*TAU
		var q := accepted[i]+Vector2(cos(angle),sin(angle))*1.80
		if _cell(q)!=key or _wilderness_exclusion.has_point(q) or not _growth_clearance_in_cell(q,21.0,key):
			continue
		var h := _cover_height(q,p,endpoints,step,heights)
		var anchor: Vector3=basis.at
		if h<WATER_LEVEL+.35 or absf(anchor.y-h)>.65:
			continue
		var local := q-p
		fern_centers.append(q)
		fern_entries.append({"at":Vector3(local.x,h-.035,-local.y),"up":Vector3.UP,
			"scale":rng.randf_range(.65,1.4),"kind":biome_at(q)})
	var ferns := WildernessFronds.make(fern_entries,rng)
	if ferns!=null:
		var patch := MeshInstance3D.new()
		patch.name=&"WildernessFronds"
		patch.mesh=ferns
		patch.material_override=WildernessFronds.material()
		patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_style_ground_adornments(patch)
		patch.extra_cull_margin=.18
		holder.add_child(patch)
		holder.set_meta(&"wilderness_frond_sites",fern_centers)


func _foliage(holder: Node3D,key: Vector2i,p: Vector2) -> void:
	_rng.seed = 9373 + key.x*741191 + key.y*18017
	var variants: Array = []
	var colors: Array = []
	var ground: Array = []
	var ground_tint: Array = []
	for i in _growth_mesh.size():
		variants.append([])
		colors.append([])
	for i in _undergrowth_mesh.size():
		ground.append([])
		ground_tint.append([])
	var solids := []
	var extent := _cell_extent(key)
	# Reuse this tile's same three-point terrain interpolation for its
	# many small placement probes. A slope tap on a neighboring tile
	# still falls back to the ordinary sampler and exact boundary rules.
	var resident: PackedFloat32Array = _terrain_samples.get(key,PackedFloat32Array())
	var tile_end := p+extent
	var lattice_step := extent/SUBDIVISIONS
	var playable := map_bounds()
	var hub_site := site_map(HUB_SITE)
	var canopy_positions: Array[Vector2] = []
	var understory_positions: Array[Vector2] = []
	var major_count := 0
	var understory_count := 0
	# Canopy clusters and small understory drifts share patch centers so a
	# lookout sees groves, clearings, and coastline bands, not a uniform grid.
	for patch in 10:
		var center := p + Vector2(_rng.randf(),_rng.randf())*extent
		var coverage := _noise.get_noise_2d(center.x*.27+73.0,center.y*.27-26.0)
		var tests := 14 if coverage>-.20 else 9
		for attempt in tests:
			var yaw := _rng.randf_range(-PI,PI)
			var radius := _rng.randf_range(3.0,24.0)
			var q := center+Vector2(cos(yaw),sin(yaw))*radius
			if _cell(q)!=key or not playable.has_point(q):
				continue
			var biome := biome_at(q)
			var h := _cover_height(q,p,tile_end,lattice_step,resident)
			if h>450.0 or h<WATER_LEVEL-2.2:
				continue
			var wet := h<WATER_LEVEL+.65
			if wet and _water_depth(q,key)<.2:
				continue
			# This can only be nonzero on the authored littoral; an entirely
			# dry valley below the nominal waterline failed the depth check.
			var ripple_contact := (1.0-smoothstep(WATER_LEVEL-.24,WATER_LEVEL+.08,h)) if wet else 0.0
			if not _growth_clearance_in_cell(q,9.5,key):
				continue
			# Shore thickets grow taller and occur in repeated contour patches.
			if understory_count<UNDERSTORY_CAP:
				var drift_kind := 2 if wet or (h<WATER_LEVEL+1.45 and biome==2) else biome
				var scale := _rng.randf_range(.62,1.55) if not wet else _rng.randf_range(1.42,2.90)
				var drift_width := scale*_rng.randf_range(.58,.94)
				var offset := q-p
				var placed := Vector3(offset.x,h-0.04,-offset.y)
				var selector := absi(floori(q.x*11.0)*7381+floori(q.y*11.0)*1931)
				# Keep existing companion placements; allocate another quarter to new species.
				var plant_kind := drift_kind
				match selector%4:
					0: plant_kind += BasinFlora.ORIGINAL_GROUND_COUNT
					1: plant_kind += BasinFlora.SECONDARY_GROUND_COUNT
				# An independent maturity classification uses the existing
				# coordinate selector, not another random draw or spawn.
				# Keep shoreline, station and roadside vegetation unchanged.
				var remote_dry := not wet and q.distance_squared_to(hub_site)>400.0*400.0
				if remote_dry and posmod(selector,5)<2:
					remote_dry=_growth_clearance_in_cell(q,24.0,key)
				var mature := BasinFlora.mature_understory_scale(plant_kind,selector,remote_dry)
				ground[plant_kind].append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(drift_width*mature.x,scale*mature.y,drift_width*mature.x)),placed))
				var pigment := BasinFlora.ground_tint(drift_kind,_rng.randf())
				pigment.a = 1.0-ripple_contact
				ground_tint[plant_kind].append(pigment)
				understory_positions.append(q)
				understory_count += 1
			if major_count>=ORIGINAL_CANOPY_CAP or attempt not in [0,3,7,11] or h>365.0 or coverage<-.32:
				continue
			if wet and biome!=2:
				continue
			if not _growth_clearance_in_cell(q,20.0,key):
				continue
			var space := 91.0 if biome==0 or biome==3 else 62.0
			var fits := true
			for previous in canopy_positions:
				if previous.distance_squared_to(q)<space:
					fits = false
					break
			if not fits:
				continue
			var rise: Vector2 = BasinFlora.HEIGHTS[biome]
			var weight: Vector2 = BasinFlora.WIDTH_RATIO[biome]
			var height := _rng.randf_range(rise.x,rise.y)
			var width := height*_rng.randf_range(weight.x,weight.y)
			if absf(_cover_height(q+Vector2(2.9,0),p,tile_end,lattice_step,resident)-h)>height*.34:
				continue
			_add_growth(q,p,h,6+biome,width,height,variants,colors,solids,ripple_contact)
			major_count += 1
			canopy_positions.append(q)
	# Keep geological landmarks rare instead of making crystals the dominant
	# silhouette. The six authored entrance rocks are not flora.
	var stone_q := p+Vector2(_rng.randf(),_rng.randf())*extent
	var stone_h := _cover_height(stone_q,p,tile_end,lattice_step,resident)
	if _growth_clearance(stone_q,13.8) and stone_h>WATER_LEVEL+0.8 and stone_h<440:
		var stone_kind := 2 if biome_at(stone_q)==1 and _rng.randf()<.28 else (4 if key.x%2==0 else 5)
		var stone_width := _rng.randf_range(3.1,5.8)
		var stone_height := _rng.randf_range(3.8,8.4)
		var stamp := absi(key.x*7919+key.y*104729)
		var separated := true
		for planted: Vector2 in canopy_positions:
			if planted.distance_squared_to(stone_q)<81.0:
				separated=false
				break
		# Replace an existing rare geology slot rather than multiplying the
		# number of solid obstacles or changing the plant random stream.
		if stamp%3==0 and separated and _growth_clearance(stone_q,22.0) and absf(_cover_height(stone_q+Vector2(2.,0.),p,tile_end,lattice_step,resident)-stone_h)<.65 and absf(_cover_height(stone_q+Vector2(0.,2.),p,tile_end,lattice_step,resident)-stone_h)<.65:
			_add_natural_formation(holder,p,stone_q,stone_h,floori(float(stamp)/3.0)%Nature.ROWS.size())
		else:
			_add_growth(stone_q,p,stone_h,stone_kind,stone_width,stone_height,variants,colors,solids)
	for entry: Vector4 in ENTRY_LANDMARKS:
		var q := Vector2(entry.x,entry.y)
		if _cell(q)==key:
			_add_growth(q,p,_cover_height(q,p,tile_end,lattice_step,resident),2,entry.z,entry.w,variants,colors,solids)
	# Supplemental canopy uses an independent seed after the original terrain,
	# landmarks and vegetation have been placed. Keep all original collision
	# poses, and give new solid plants the same terrain/road exclusions.
	var original_canopy := major_count
	var saved_rng := _rng.state
	var extra_rng := RandomNumberGenerator.new()
	extra_rng.seed = 72719+key.x*319729+key.y*83117
	for attempt in 180:
		if major_count>=CANOPY_CAP:
			break
		var q := p+Vector2(extra_rng.randf(),extra_rng.randf())*extent
		if _cell(q)!=key or q.distance_squared_to(stone_q)<144.0:
			continue
		if MeridianMosaic.contains(q) and MeridianMosaic.coverage(q)>.35:
			continue
		if _noise.get_noise_2d(q.x*.27+73.0,q.y*.27-26.0)<-.32 or not _growth_clearance_in_cell(q,20.0,key):
			continue
		var h := _cover_height(q,p,tile_end,lattice_step,resident)
		if h<WATER_LEVEL+.65 or h>365.0:
			continue
		var biome := biome_at(q)
		var space := 91.0 if biome==0 or biome==3 else 62.0
		var fits := true
		for planted: Vector2 in canopy_positions:
			if planted.distance_squared_to(q)<space:
				fits = false
				break
		if not fits:
			continue
		for entry: Vector4 in ENTRY_LANDMARKS:
			if q.distance_squared_to(Vector2(entry.x,entry.y))<pow(entry.z+8.0,2.0):
				fits = false
				break
		if not fits:
			continue
		var rise: Vector2 = BasinFlora.HEIGHTS[biome]
		var weight: Vector2 = BasinFlora.WIDTH_RATIO[biome]
		var height := extra_rng.randf_range(rise.x,rise.y)
		var width := height*extra_rng.randf_range(weight.x,weight.y)
		if absf(_cover_height(q+Vector2(2.9,0),p,tile_end,lattice_step,resident)-h)>height*.34:
			continue
		_add_growth(q,p,h,6+biome,width,height,variants,colors,solids,0.0)
		canopy_positions.append(q)
		major_count += 1
	_rng.state = saved_rng
	# Fill gaps between the original shrub drifts, using the unused portion
	# of the established tile budget. Never change the original random stream
	# or add solid vegetation. Preserve shorelines, roads and authored sites.
	var shrub_rng:=RandomNumberGenerator.new()
	shrub_rng.seed=59131+key.x*173771+key.y*49393
	var shrub_limit:=mini(UNDERSTORY_CAP,understory_count+28)
	for attempt in 72:
		if understory_count>=shrub_limit:
			break
		var q:=p+Vector2(shrub_rng.randf(),shrub_rng.randf())*extent
		if _cell(q)!=key or not playable.has_point(q):
			continue
		if q.distance_squared_to(hub_site)<400.0*400.0:
			continue
		if MeridianMosaic.contains(q) and MeridianMosaic.coverage(q)>.35:
			continue
		if not _growth_clearance_in_cell(q,24.0,key):
			continue
		if _noise.get_noise_2d(q.x*.27+73.0,q.y*.27-26.0)<-.25:
			continue
		var h:=_cover_height(q,p,tile_end,lattice_step,resident)
		if h<WATER_LEVEL+1.5 or h>360.0:
			continue
		if absf(_cover_height(q+Vector2(.8,0),p,tile_end,lattice_step,resident)-h)>.62 or absf(_cover_height(q+Vector2(0,.8),p,tile_end,lattice_step,resident)-h)>.62:
			continue
		var separated:=true
		for existing:Vector2 in understory_positions:
			if existing.distance_squared_to(q)<16.0:
				separated=false
				break
		if not separated:
			continue
		var biome:=biome_at(q)
		var kind:=biome+shrub_rng.randi_range(0,2)*BasinFlora.ORIGINAL_GROUND_COUNT
		var scale:=shrub_rng.randf_range(.95,1.55)
		var width:=scale*shrub_rng.randf_range(.65,.90)
		var yaw:=shrub_rng.randf_range(-PI,PI)
		var offset:=q-p
		ground[kind].append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(width,scale,width)),Vector3(offset.x,h-.04,-offset.y)))
		ground_tint[kind].append(BasinFlora.ground_tint(biome,shrub_rng.randf()))
		understory_positions.append(q)
		understory_count+=1
	holder.set_meta(&"flora_original_canopy_count",original_canopy)
	for i in _growth_mesh.size():
		var title: String = "AlienFormation%d"%i if i<6 else BasinFlora.LARGE_NAMES[i-6].replace(" ","")
		_batch(holder,title,_growth_mesh[i],variants[i],colors[i])
		if i>=6 and not variants[i].is_empty():
			var canopy := holder.get_node(title) as MultiMeshInstance3D
			canopy.extra_cull_margin = FOLIAGE_VIEW_BEND_MARGIN
			_style_wilderness_canopy(canopy,key)
	for i in _undergrowth_mesh.size():
		if ground[i].is_empty():
			continue
		var title: String = BasinFlora.GROUND_NAMES[i].replace(" ","")
		_batch(holder,title,_undergrowth_mesh[i],ground[i],ground_tint[i])
		var cluster := holder.get_node_or_null(title) as MultiMeshInstance3D
		if cluster != null:
			cluster.extra_cull_margin = FOLIAGE_VIEW_BEND_MARGIN
			_style_ground_foliage(cluster)
	holder.set_meta(&"growth_collision",solids)
	holder.set_meta(&"flora_canopy_count",major_count)
	holder.set_meta(&"flora_understory_count",understory_count)
	_field_cover(holder,key,p,extent)
	if _wilderness_surface_depth and not legacy_overworld_structures and _wilderness_exclusion.has_area() 			and not _wilderness_exclusion.intersects(Rect2(p,extent)):
		var grass := WildernessShortGrass.make(self,holder,key,p,extent,resident,_wilderness_exclusion,hub_site)
		if grass!=null:
			_style_ground_adornments(grass)
	_wilderness_imprint(holder,p,extent,canopy_positions)
	_wilderness_scree(holder,key,p,extent,canopy_positions,understory_positions,resident)
	if _wilderness_surface_depth and not legacy_overworld_structures and _wilderness_exclusion.has_area() \
			and not _wilderness_exclusion.intersects(Rect2(p,extent)):
		_wilderness_brush(holder,key,p,extent,canopy_positions,understory_positions,resident)
		WildernessWind.populate(self,holder,key,p,extent,resident,_wilderness_exclusion,canopy_positions)
		var leaves: Array[Vector2]=[]
		leaves.assign(holder.get_meta(&"wilderness_brush_sites",[]))
		WildernessWind.sprinkle_leaves(self,holder,key,p,extent,resident,leaves)
		var drifting:=holder.get_node_or_null("WildernessDriftingLeaves") as MultiMeshInstance3D
		if drifting!=null:
			drifting.visible=_undergrowth_quality<2
		var sand_wind:=holder.get_node_or_null("WildernessWindSand") as MultiMeshInstance3D
		if sand_wind!=null:
			sand_wind.visible=_undergrowth_quality<2

# Report 72d30690: promote the mature Ribbonwood pocket in the view east
# of the ravine, not every forest tile. An elliptical shoulder avoids a
# straight line of unusually tall crowns at the edge of a streamed tile.
func _report_grove_height_scale(q: Vector2,h: float,form: int) -> float:
	if form!=9 or h<WATER_LEVEL+.65:
		return 1.0
	var local := (q-Vector2(120.0,5567.0))/Vector2(121.0,106.0)
	var radius := local.length()
	if radius>=1.0 or not _growth_clearance(q,28.0):
		return 1.0
	var corridor := smoothstep(28.0,46.0,_trail_distance(q,_cell(q)))
	var heart := 1.0-smoothstep(.32,1.0,radius)
	# Small tree-to-tree variation without consuming the placement RNG.
	var mature := .44 + .08*sin(q.x*.091+q.y*.073)
	return 1.0 + heart*corridor*mature

func _add_growth(q: Vector2,p: Vector2,h: float,form: int,width: float,height: float,variants: Array,colors: Array,solids: Array,ripple_contact: float=0.0) -> void:
	var biome := biome_at(q)
	var tint := BasinFlora.canopy_tint(biome,_rng.randf()) if form>=6 else Color.WHITE.lerp(BIOME_GLOW[biome],_rng.randf_range(0.30,0.70))
	var yaw := _rng.randf_range(-PI,PI)
	# Keep the escape shelf clear of solid growth without rerolling any
	# surrounding vegetation: the usual tint and rotation draws ran above.
	if q.y>5746.0 and q.y<5792.0 and _ash_ravine_escape_lateral(q)<9.5:
		return
	var delta := q-p
	# Keep all marked station trees and road-edge specimens at their original
	# scale. Grow only the more remote, clear canopy sites.
	if form>=6 and q.distance_squared_to(site_map(HUB_SITE))>400.0*400.0 and _growth_clearance(q,24.0):
		height*=1.25
		width*=1.12
	# Seat the whole footprint in the triangle surface, not just its center.
	var base_y := h-0.26
	var seat := width*0.30
	if (form in [2,4,5] or form>=6) and width>3.0:
		if form>=6:
			seat = width*.14
		for axis: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			base_y = minf(base_y,_rendered_height(q+axis*seat)-0.21)
	var base := Vector3(delta.x,maxf(base_y,h-height*0.35),-delta.y)
	# The final vertical scale is shared by the rendered canopy and the
	# exact trunk proxy below. Preserve seating and the horizontal envelope.
	var planted_height := height*_report_grove_height_scale(q,h,form)
	# The documented port specimen is independent of the ravine grove.
	if form==9 and q.distance_squared_to(MERIDIAN_PORT_RIBBONWOOD)<.0025:
		planted_height *= .82
	var basis := Basis(Vector3.UP,yaw).scaled(Vector3(width,planted_height,width))
	variants[form].append(Transform3D(basis,base))
	tint.a = 1.0-ripple_contact
	colors[form].append(tint)
	if height>3.2:
		solids.append([form,Transform3D(Basis(Vector3.UP,yaw),base),Vector3(width,planted_height,width)])
func _box_group(holder: Node3D,size: Vector3,at: Vector3,material: Material,solid: bool,rotation_basis: Basis) -> void:
	var at_in_site := _building.to_local(holder.to_global(at))
	var orientation := (_building.global_basis.inverse()*holder.global_basis*rotation_basis).orthonormalized()
	if not _structure_groups.has(material):
		_structure_groups[material] = []
	_structure_groups[material].append(Transform3D(orientation * Basis.from_scale(size),at_in_site))
	if solid:
		_structure_bits.append([size,Transform3D(orientation,at_in_site)])

func _block(holder: Node3D,size: Vector3,at: Vector3,material: Material,solid: bool=true,yaw: float=0.0) -> void:
	_box_group(holder,size,at,material,solid,Basis(Vector3.UP,yaw))

func _beam(holder: Node3D,a: Vector3,b: Vector3,thickness: float,mat: Material,solid: bool=true) -> void:
	var delta := b-a
	var basis := Basis(Quaternion(Vector3.UP,delta.normalized()))
	_box_group(holder,Vector3(thickness,delta.length(),thickness),a.lerp(b,0.5),mat,solid,basis)

func _flush_structure(place: Node3D) -> void:
	for mat: Material in _structure_groups:
		var cube := BoxMesh.new()
		cube.size = Vector3.ONE
		cube.material = mat
		_batch(place,"ShellMaterial",cube,_structure_groups[mat])
	if not _structure_bits.is_empty():
		var body := StaticBody3D.new()
		body.name = "SettlementCollision"
		body.collision_layer = 1
		body.collision_mask = 0
		place.add_child(body)
		for info: Array in _structure_bits:
			var shape := CollisionShape3D.new()
			var bounds := BoxShape3D.new()
			bounds.size = info[0]
			shape.shape = bounds
			shape.transform = info[1]
			body.add_child(shape)
	_structure_groups.clear()
	_structure_bits.clear()
	_building = null

func _add_box(body: StaticBody3D, size: Vector3) -> void:
	var s := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	s.shape = bounds
	body.add_child(s)

func _build_offshore_water() -> void:
	# Decorative horizon starts exactly beyond the playable terrain. It is
	# one flat, noncolliding surface with the same waves and near color as shore tiles.
	var western_edge := map_bounds().position.x
	var ocean := MeshInstance3D.new()
	ocean.name = "WesternOffshoreWater"
	var span := PlaneMesh.new()
	span.size = Vector2(OFFSHORE_WIDTH,OFFSHORE_SPAN)
	ocean.mesh = span
	ocean.position = _world(Vector2(western_edge-OFFSHORE_WIDTH*.5,WEST_SHELF_CENTER),WATER_LEVEL)
	var offshore := ShaderMaterial.new()
	_offshore_mat=offshore
	offshore.shader = preload("res://shaders/basin_offshore_water.gdshader")
	offshore.set_shader_parameter(&"coast_edge_x",western_edge)
	offshore.render_priority = -2
	offshore.set_shader_parameter(&"offshore_bounds",Vector4(western_edge-OFFSHORE_WIDTH,western_edge,
		NORTH-WEST_SHELF_CENTER-OFFSHORE_SPAN*.5,NORTH-WEST_SHELF_CENTER+OFFSHORE_SPAN*.5))
	ocean.material_override = offshore
	_water_disturbance.set_materials(_water_mat,offshore)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)

func _build_boundaries() -> void:
	# Keep the original basin approachable without interior barrier seams.
	var bounds := map_bounds()
	var center := bounds.get_center()
	for data: Array in [
		[_world(Vector2(bounds.position.x,center.y),210.0),Vector3(1,960,bounds.size.y+2)],
		[_world(Vector2(bounds.end.x,center.y),210.0),Vector3(1,960,bounds.size.y+2)],
		[_world(Vector2(center.x,bounds.end.y),210.0),Vector3(bounds.size.x,960,1)],
		[_world(Vector2(center.x,bounds.position.y),210.0),Vector3(bounds.size.x,960,.4)],
	]:
		var body := StaticBody3D.new()
		body.add_to_group(&"basin_boundary")
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = data[0]
		_add_box(body, data[1])
		add_child(body)

func _landmark(holder: Node3D,cell_origin: Vector2,index: int) -> void:
	var poi: Array = POIS[index]
	var pos: Vector2 = site_map(index)
	var off := pos-cell_origin
	var center := Vector3(off.x,height_at(pos),-off.y)
	var place := Node3D.new()
	place.name = "MERIDIAN_EXCHANGE" if index == HUB_SITE else String(poi[0]).replace(" ","_").replace("'","")
	place.position = center
	holder.add_child(place)
	_building = place
	if index == HUB_SITE:
		var land := FrontierLand.new()
		var approach := Node3D.new()
		approach.name = "NorthernPromenade"
		approach.rotation.y = PI
		place.add_child(approach)
		land.build_hub(Vector3(0,0,118.0))
		_flush_landscape(approach,land,"MeridianPromenade")
	elif poi[2] == "anomaly":
		# Landmark silhouettes and the atlas identify these natural sites.
		# Do not float a billboard over the stone sculpture.
		_anomaly(place,index)
	elif index in FORT_IDS:
		var plaza := FrontierLand.new()
		var at := Vector3(0,0,0)
		for x: float in [-1.0,1.0]:
			var mast := Vector3(x*5.9,0,24.0)
			plaza.bar(mast,mast+Vector3.UP*8.4,0.53,FrontierLand.STEEL,true)
			plaza.part(mast+Vector3.UP*7.9,Vector3(1.3,0.35,1.3),0,FrontierLand.TEAL,false,true)
		_flush_landscape(place,plaza,"CommandRelayApproach")
		_block(place,Vector3(0.86,1.11,0.50),at+Vector3(0.9,0.55,30),_stone)
		_block(place,Vector3(0.58,0.18,0.43),at+Vector3(0.9,1.10,30),_lamp,false)
		_sign(place,at+Vector3(0.9,1.65,30),"COMMAND DISPATCH RELAY",Color("#c6f1eb"))
		_build_outpost_tower_shell(place)
		var lift_at := Vector3(COMMAND_LIFT_OFFSET.x,0,-COMMAND_LIFT_OFFSET.y)
		lift_at.y = _rendered_height(command_lift_map(index,windows_expansion_enabled()))-center.y
		var lift_marker := Node3D.new()
		lift_marker.name = "BossLiftMarker_%d"%index
		lift_marker.position = lift_at
		place.add_child(lift_marker)
		var amber := _mat(Color("#ffc45c"),.45)
		amber.emission_enabled = true
		amber.emission = Color("#ffb350")
		amber.emission_energy_multiplier = 1.7
		_block(lift_marker,Vector3(3.6,.105,3.4),Vector3(0,.04,0),_trim,false)
		for side: float in [-1.0,1.0]:
			_block(lift_marker,Vector3(.27,5.8,.25),Vector3(side*1.97,2.88,-.87),amber,false)
			_block(lift_marker,Vector3(.14,.045,3.0),Vector3(side*1.65,.10,0),amber,false)
		_block(lift_marker,Vector3(4.16,.17,.28),Vector3(0,5.8,-.87),amber,false)
		var banner := Label3D.new()
		banner.name = "TowerBanner"
		banner.text = "Ã¢â€”â€   COMMAND TOWER\nSUMMIT LIFT" if commander_pending(index) else "COMMAND TOWER\nSUMMIT ACCESS"
		banner.position = Vector3(0,7.55,-.87)
		banner.pixel_size = .046
		banner.font_size = 64
		banner.outline_size = 12
		banner.modulate = Color("#ffdb8a")
		banner.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lift_marker.add_child(banner)

	else:
		FrontierOutposts.new().build(place,index,String(poi[0]),String(poi[2]),BIOME_GLOW[biome_at(pos)],
			func(offset: Vector2) -> float: return height_at(pos+Vector2(offset.x,-offset.y))-center.y,
			func(offset: Vector2) -> float: return _rendered_height(pos+Vector2(offset.x,-offset.y))-center.y,
			func(offset: Vector2) -> bool:
				var map_at := pos+Vector2(offset.x,-offset.y)
				return road_supports_travel(_world(map_at,_rendered_height(map_at))))
		var relay := Vector3(0,0,30.0)
		_block(place,Vector3(0.85,1.10,0.50),relay+Vector3(0.90,0.55,0),_stone)
		_block(place,Vector3(0.55,0.18,0.43),relay+Vector3(0.90,1.10,-0.015),_lamp,false)
		_sign(place,relay+Vector3(0.90,1.64,0),"DISPATCH RELAY",Color("#c6f1eb"))
	# Keep routes and destination names in the atlas; the outdoor
	# scene is deliberately free of freestanding direction boards.
	# Their former poles must not leave physical obstacles behind.
	_flush_structure(place)

func _road_sign_shoulder(index: int, center: Vector2, offset: Vector2, face: Vector2) -> Vector2:
	for side: float in [1.0,-1.0,1.5,-1.5,2.0,-2.0]:
		var shifted := offset+face.orthogonal()*side*7.3
		var point := center+shifted
		if index in FORT_IDS and minf(absf(shifted.x),absf(shifted.y))<Road.HALF_WIDTH+1.0:
			continue
		if _road_sign_clear(point):
			return shifted
	return offset+face.orthogonal()*15.0

func _road_sign_clear(point: Vector2) -> bool:
	var lo := _cell(point-Vector2.ONE*1.2)
	var hi := _cell(point+Vector2.ONE*1.2)
	var margin := (Road.HALF_WIDTH+1.0)*(Road.HALF_WIDTH+1.0)
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			for line: Array in _roads.get(Vector2i(x,y),_empty):
				var a: Vector2 = line[0]
				var b: Vector2 = line[1]
				if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,a,b))<margin:
					return false
	return true

func _anomaly_pillar_angle(index: int,slot: int) -> float:
	# The Riven Scar pillar overlapped the baked Lattice Temple terminus.
	# Shift stone, footing and beams clear while preserving their silhouette.
	return float(slot)*TAU/7.0+(.34 if index==26 and slot==4 else 0.0)

func _anomaly(place: Node3D,index: int) -> void:
	var style := index%3
	var elevated := 7.0+style*2.6
	var radius := 11.0+style*2.3
	var stones := []
	var lights := []
	var tint: Color = BIOME_GLOW[biome_at(site_map(index))]
	for i in 7:
		var theta := _anomaly_pillar_angle(index,i)
		var width := 4.8+float(i%3)*1.6
		var tall := elevated*(0.66+0.12*i)
		var foot := Vector3(cos(theta)*radius,0,sin(theta)*radius)
		# Use world rather than holder coordinates for each rock's footing.
		var map_at := _map(place.to_global(foot))
		foot.y = _rendered_height(map_at)-place.global_position.y-0.35
		var pose := Basis(Vector3.UP,theta).scaled(Vector3(width,tall,width))
		stones.append(Transform3D(pose,foot))
		_block(place,Vector3(width*0.28,tall*0.54,width*0.28),foot+Vector3.UP*tall*0.27,_stone)
		var x := foot*0.60+Vector3.UP*(tall*0.65+2.1)
		lights.append(Transform3D(Basis().scaled(Vector3.ONE*(0.95+i%2*0.45)),x))
		if legacy_overworld_structures and style!=1:
			var next := _anomaly_pillar_angle(index,(i+1)%7)
			_beam(place,foot+Vector3.UP*tall*0.72,Vector3(cos(next),0,sin(next))*radius*0.65 + Vector3.UP*(tall*0.68+3.9),0.28,_lamp,false)
	var pillar_mesh:Mesh=_growth_mesh[style+1]
	_batch(place,"AnomalyPillars",pillar_mesh,stones,[tint,tint,tint,tint,tint,tint,tint])
	# Match the branching stone silhouettes, not only the small solid
	# plinths. Bake the same seven nonuniform transforms as the MultiMesh
	# into one static trimesh; do not scale individual collision nodes.
	var pillar_faces:=pillar_mesh.get_faces()
	var fitted_faces:=PackedVector3Array()
	fitted_faces.resize(pillar_faces.size()*stones.size())
	for pillar_index:int in stones.size():
		var pillar_pose:Transform3D=stones[pillar_index]
		for vertex_index:int in pillar_faces.size():
			fitted_faces[pillar_index*pillar_faces.size()+vertex_index]=pillar_pose*pillar_faces[vertex_index]
	var pillar_body:=StaticBody3D.new()
	pillar_body.name="AnomalyPillarCollision"
	pillar_body.collision_layer=1
	pillar_body.collision_mask=0
	pillar_body.set_meta(&"crackshot_surface_id",SURFACES.id(&"layered_rock"))
	place.add_child(pillar_body)
	var pillar_shape:=ConcavePolygonShape3D.new()
	pillar_shape.set_faces(fitted_faces)
	pillar_shape.backface_collision=true
	_add_prop_collider(pillar_body,pillar_shape,Vector3.ZERO)
	var heart := Transform3D(Basis().scaled(Vector3.ONE*(4.0+style)),Vector3.UP*(elevated+3.2))
	lights.append(heart)
	_batch(place,"AnomalyPhotophores",_glow_pin_mesh,lights,[tint,tint,tint,tint,tint,tint,tint,tint])

# Direction plaques are fixed to the pole instead of floating billboard
# lettering. Retain the pole collider and use only visual plaque geometry.
func _direction_plaque(board: Node3D,destination: String,miles: float) -> void:
	var size := Vector3(2.8,.69,.10)
	var center := Vector3(0,2.48,0)
	_block(board,size,center,_wood,false)
	for side: float in [-1.0,1.0]:
		_block(board,Vector3(2.66,.57,.018),center+Vector3(0,0,side*.055),_trim,false)
		var sign := Label3D.new()
		sign.name = "DirectionCaption"
		sign.double_sided = false
		sign.no_depth_test = false
		sign.text = "%s\n%.1f MI" % [destination.to_upper(),miles]
		sign.position = center+Vector3(0,0,side*.075)
		sign.rotation.y = 0.0 if side>0.0 else PI
		sign.pixel_size = .016
		sign.font_size = 32
		sign.outline_size = 3
		sign.modulate = Color("#271e29")
		SignFit.fit(sign,Vector2(2.48,.49))
		board.add_child(sign,true)

func _sign(holder: Node3D, at: Vector3, title: String, ink: Color) -> void:
	# Relay cabinets are .50 m deep and at least .85 m wide. Mount
	# the name on both cabinet faces, below the existing lamp.
	var face_center := at-Vector3.UP*.86
	for side: float in [-1.0,1.0]:
		_block(holder,Vector3(.81,.34,.028),face_center+Vector3.BACK*side*.252,_trim,false)
		var text := Label3D.new()
		text.name = "RelayCabinetCaption"
		text.text = title.replace(" RELAY","\nRELAY")
		text.pixel_size = .008
		text.font_size = 32
		text.modulate = ink
		text.outline_size = 3
		text.double_sided = false
		text.position = face_center+Vector3.BACK*side*.275
		text.rotation.y = PI if side<0.0 else 0.0
		SignFit.fit(text,Vector2(.73,.27))
		holder.add_child(text)

func _build_forest_survey(holder: Node3D, cell_origin: Vector2) -> void:
	# The discontinuous lights make a discoverable stop rather than a new sign
	# or a permanent navigation prompt. No runtime lights or collider added.
	var relic := Node3D.new()
	relic.name = "ForestSurveyRelic"
	holder.add_child(relic)
	relic.position = _world(FOREST_SCOUT_MARKER-cell_origin,_rendered_height(FOREST_SCOUT_MARKER))-Vector3(0,0,NORTH)
	var crystal := CylinderMesh.new()
	crystal.top_radius = .26
	crystal.bottom_radius = .62
	crystal.height = .54
	crystal.radial_segments = 7
	crystal.rings = 0
	crystal.material = _stone
	var wedges: Array = []
	var lights: Array = []
	for i in 5:
		var side := float(i)-2.0
		var at := Vector3(side*.80,.10,sin(side)*.45)
		wedges.append(Transform3D(Basis(Vector3.BACK,side*.23).scaled_local(Vector3(.60+.13*cos(side),.75,.67)),at))
		lights.append(Transform3D(Basis(Vector3.UP,side*.32).scaled_local(Vector3(.95,.52,.95)),at+Vector3(0,.22,0)))
	_batch(relic,"BrokenSurveyFins",crystal,wedges)
	_batch(relic,"SubduedAmberWitnesses",_glow_pin_mesh,lights,
		[Color("#db8d56"),Color("#e5a36a"),Color("#edb57c"),Color("#d99362"),Color("#c8865d")])

func _safe_patrol_position(at: Vector2,key: Vector2i) -> bool:
	# Never start the random roll in the road, inside a tunnel or near a
	# village pad. The collider still decides where the guards may roam.
	if _cell(at)!=key or _trail_distance(at,key)<18.0 or _in_tunnel(at,30.0) or nearest_site(at,76.0)>=0:
		return false
	var h := _rendered_height(at)
	if h<WATER_LEVEL+2.2 or h>250.0:
		return false
	for off: Vector2 in [Vector2(5,0),Vector2(-5,0),Vector2(0,5),Vector2(0,-5)]:
		if absf(_rendered_height(at+off)-h)>2.48:
			return false
	return true

func _frontier_patrol_for(key: Vector2i) -> Array:
	if key.y<=1 or not _core_key(key) or _fort_cells.has(key) or _site_cells.has(key) or _route_feature_bins.has(key) or key==_cell(HUB_MAP):
		return []
	if windows_expansion_enabled() and key==_cell(FOREST_SCOUT_MARKER):
		var scouts := PackedVector2Array()
		for at: Vector2 in FOREST_SCOUT_SPOTS:
			scouts.append(at if _safe_patrol_position(at,key) else Vector2.INF)
		if scouts[0].is_finite() or scouts[1].is_finite():
			return [FOREST_SCOUT_ID,scouts,&"survey"]
	for post: Array in FRONTIER_POSTS:
		var at: Vector2 = post[1]
		if _cell(at)==key and _safe_patrol_position(at,key):
			return [post[0],PackedVector2Array([at]),&"posted"]
	var origin := _origin(key)
	if FRONTIER_BAND_CELLS.has(key):
		var band := PackedVector2Array()
		for index in FRONTIER_BAND_SIZE:
			@warning_ignore("integer_division")
			var row := index / 5
			var column := index % 5
			var at := origin+Vector2(38+column*13+(row%2)*4,44+row*16)
			if not _safe_patrol_position(at,key):
				break
			band.append(at)
		# If terrain changes, leave the normal roster in place rather than
		# relocating a saved encounter or populating unsuitable ground.
		if band.size()==FRONTIER_BAND_SIZE:
			return [FRONTIER_BAND_CELLS[key],band,&"band"]
	var ordinal := key.x*CELLS+key.y
	# Leave most of the prior sparse pair sites as stable patrol circuits.
	# Reuse their campaign IDs, so a new roster never erases their defeats.
	if posmod(key.x*29+key.y*47,9)==2 and posmod(hash(key),3)!=0:
		var route := PackedVector2Array()
		for index in 2:
			var at := origin+Vector2(38+index*18,46+index*14)
			if _safe_patrol_position(at,key):
				route.append(at)
			else:
				route.append(Vector2.INF) # Preserve the surviving guard's ordinal.
		if route[0].is_finite() or route[1].is_finite():
			return [10000+ordinal,route,&"established"]
	# One occasional wandering guard, not a second group on top of a
	# station or fixed patrol. Roll from session + cell, never player
	# distance or visitation order, and don't reroll on streaming.
	var stamp := hash([key,_frontier_patrol_seed])
	if posmod(stamp,29)!=0:
		return []
	var roll := RandomNumberGenerator.new()
	roll.seed = stamp
	for i in 4:
		var at := origin+Vector2(roll.randf_range(24.0,CELL-24.0),roll.randf_range(24.0,CELL-24.0))
		if _safe_patrol_position(at,key):
			return [WANDERING_PATROL_ID_START+ordinal,PackedVector2Array([at]),&"wandering"]
	return []

func _populate_encounters(key: Vector2i) -> void:
	var sites: Array = _site_cells.get(key,_empty) if legacy_overworld_structures else _empty
	var roadside: Array = _route_feature_bins.get(key,_empty) if legacy_overworld_structures else _empty
	var frontier := _frontier_patrol_for(key)
	var difference := (_focus-key).abs()
	var near := maxi(difference.x,difference.y)<=WALK_RADIUS
	# Prefab frontier guards with their streamed footprint before they can
	# fight. Garrison, bosses and the scope-only defender budget stay separate.
	if not near and (_fort_cells.has(key) or (sites.is_empty() and roadside.is_empty() and frontier.is_empty())):
		return
	var cell_origin := _origin(key)
	var holder: Node3D = chunks[key]
	var local_enemies: Array[CharacterBody3D] = []
	_encounter_keys[key] = local_enemies
	for i: int in sites:
		var landmark: Vector2 = site_map(i)
		if i==HUB_SITE or i in FORT_IDS:
			continue
		var anomaly: bool = POIS[i][2] == "anomaly"
		var offsets: Array = [Vector2(0,-15),Vector2(-22,17)] if anomaly else SITE_SPAWNS
		for j in (2 if anomaly else 3):
			_spawn_guard(holder,i,j,landmark+offsets[j],cell_origin,local_enemies)
	for data: Array in roadside:
		var at: Vector2 = data[0]
		if _in_tunnel(at,38.0):
			continue
		var dir: Vector2 = data[1]
		for j in (2 if int(data[3])%5==1 else 1):
			_spawn_guard(holder,20000+int(data[3]),j,at+dir*(15.0+20.0*j)+dir.orthogonal()*8.5,cell_origin,local_enemies)
	if _cell(HUB_MAP)==key:
		for j in 3:
			_spawn_guard(holder,30000,j,HUB_MAP+Vector2(-16+j*16,62.0+j*3),cell_origin,local_enemies)
	if local_enemies.is_empty() and not frontier.is_empty():
		var marks: PackedVector2Array = frontier[1]
		for j in marks.size():
			if not marks[j].is_finite():
				continue
			var patrol := _spawn_guard(holder,frontier[0],j,marks[j],cell_origin,local_enemies,INF,j%2 if frontier[2]==&"band" else -1)
			if is_instance_valid(patrol):
				patrol.set_meta(&"encounter_source",frontier[2])

func commander_blocks_regen_at(at: Vector3) -> bool:
	return command_arena_active() and is_instance_valid(_commander) and _commander.enabled and _command_arena.contains_feet(at)

func command_arena_active() -> bool:
	return is_instance_valid(_command_arena)

# Stream a light, non-colliding lower truss in the ordinary city tile.
# The actual roof and its support colliders are created before travel lands.
func _build_outpost_tower_shell(place: Node3D) -> void:
	var steel := _mat(Color("#334050"),.54)
	steel.metallic = .48
	var fascia := _mat(Color("#24313c"),.64)
	var mast := _mat(Color("#a8dcd3"),.38)
	mast.emission_enabled = true
	mast.emission = Color("#5bbeb7")
	mast.emission_energy_multiplier = 1.15
	var deck := COMMAND_TOWER_HEIGHT
	_block(place,Vector3(81.4,2.0,85.4),Vector3(0,deck-2.01,-10.0),fascia,false)
	_block(place,Vector3(38.0,5.4,41.0),Vector3(0,deck-5.4,0),steel,false)
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			var low := Vector3(sx*11.8,3.0,sz*12.5)
			var high := Vector3(sx*8.4,deck-7.2,sz*9.2)
			_beam(place,low,high,3.1,steel,false)
			_beam(place,high,Vector3(sx*38.0,deck-3.2,sz*38.0-10.0),1.35,steel,false)
		for y: float in [31.0,57.0,84.0,109.0,130.0]:
			_beam(place,Vector3(sx*10.0,y,-12.1),Vector3(sx*10.0,y+10.0,12.1),.92,steel,false)
		_block(place,Vector3(1.1,.24,78.0),Vector3(sx*39,deck-1.58,-10.0),mast,false)

func command_tower_records() -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	if not legacy_overworld_structures:
		return records
	for site: int in FORT_IDS:
		if commander_pending(site):
			continue
		records.append({"id":StringName(COMMAND_TOWER_PREFIX+str(site)),
			"title":String(POIS[site][0])+" / Command Tower","map":command_lift_map(site,windows_expansion_enabled()),"unlocked":true})
	return records

func command_tower_waypoint_site(id: StringName) -> int:
	if not legacy_overworld_structures:
		return -1
	var code := String(id)
	if not code.begins_with(COMMAND_TOWER_PREFIX):
		return -1
	var tail := code.trim_prefix(COMMAND_TOWER_PREFIX)
	if not tail.is_valid_int():
		return -1
	var site := int(tail)
	return site if site in FORT_IDS and not commander_pending(site) else -1

func command_tower_can_depart() -> bool:
	return command_arena_active() and _command_tower and not (is_instance_valid(_commander) and _commander.enabled)

func command_tower_arrival(site: int) -> Vector3:
	if not legacy_overworld_structures or command_arena_active() or site not in FORT_IDS or commander_pending(site):
		return Vector3.INF
	_ensure_outpost_lift(site,true)
	return _open_outpost_tower(site).to_global(CommandArena.ENTRY)

func command_arena_is_enclosed() -> bool:
	return command_arena_active() and not _command_rooftop and not _command_tower

func active_relay_room() -> CommandArena:
	return _command_arena if _command_rooftop else null

func commander_pending(site: int) -> bool:
	return legacy_overworld_structures and site in FORT_IDS and not _defeated.has("%d:0"%[COMMANDER_ID+site])

static func command_lift_map(site: int,expanded := false) -> Vector2:
	return layout_site(site,expanded)+COMMAND_LIFT_OFFSET

func command_lift_position(site: int) -> Vector3:
	var at := command_lift_map(site,windows_expansion_enabled())
	return _world(at,_rendered_height(at))

func nearest_command_guide(at: Vector3) -> Dictionary:
	if not legacy_overworld_structures or command_arena_active():
		return {}
	var site := fort_index_at(_map(at))
	if site not in FORT_IDS:
		return {}
	var lift := command_lift_position(site)
	var locked := commander_pending(site)
	if absf(at.y-lift.y)>55.0 or (not locked and at.distance_squared_to(lift)>65.0*65.0):
		return {}
	return {"target":lift,"title":"BOSS ARENA / COMMAND LIFT" if locked else "COMMAND TOWER / SUMMIT LIFT",
		"climb":false,"secured_tower":not locked}

func command_lift_site(at: Vector3) -> int:
	if not legacy_overworld_structures or command_arena_active():
		return -1
	var site := fort_index_at(_map(at))
	if site not in FORT_IDS:
		return -1
	var lift := command_lift_position(site)
	return site if at.distance_squared_to(lift)<=COMMAND_LIFT_RADIUS*COMMAND_LIFT_RADIUS else -1

func _ensure_outpost_lift(site: int, parked_top := false) -> void:
	if _outpost_lift_site==site and is_instance_valid(_outpost_lift):
		return
	_forget_outpost_lift()
	var center := site_map(site)
	var shaft := center+Vector2(COMMAND_LIFT_OFFSET.x,-OutpostLift.SHAFT_Z)
	var ground := _rendered_height(shaft)+.08
	var roof := height_at(center)+COMMAND_TOWER_HEIGHT
	_outpost_lift = OutpostLift.new()
	_outpost_lift.name = "OutpostCommandLift"
	_outpost_lift.position = to_local(_world(shaft,ground))
	add_child(_outpost_lift)
	_outpost_lift.build(roof-ground,parked_top)
	_outpost_lift_site = site

func _forget_outpost_lift() -> void:
	if is_instance_valid(_outpost_lift):
		_outpost_lift.abort()
		_outpost_lift.queue_free()
	_outpost_lift = null
	_outpost_lift_site = -1

func _update_outpost_lift_near(at: Vector3) -> void:
	if outpost_lift_carrying() or (_command_tower and command_arena_active()):
		return
	# Keep one physical lift near the player, independent of the city tile.
	var site := fort_index_at(_map(at))
	if site in FORT_IDS and at.distance_squared_to(command_lift_position(site))<34.0*34.0:
		_ensure_outpost_lift(site)
	elif is_instance_valid(_outpost_lift) and at.distance_squared_to(_outpost_lift.global_position)>60.0*60.0:
		_forget_outpost_lift()

func outpost_lift_carrying() -> bool:
	return is_instance_valid(_outpost_lift) and _outpost_lift.carrying()

func abort_outpost_lift() -> void:
	if outpost_lift_carrying():
		_forget_outpost_lift()

func use_outpost_lift(rider: CharacterBody3D) -> bool:
	if command_arena_active() and not _command_tower:
		return false
	var at := rider.global_position
	if _command_tower:
		_ensure_outpost_lift(_outpost_arena_site,true)
	else:
		_update_outpost_lift_near(at)
		if is_instance_valid(_outpost_lift) and absf(at.y-_outpost_lift.global_position.y)>.6:
			return false
	return is_instance_valid(_outpost_lift) and _outpost_lift.use(rider)

func step_outpost_lift(delta: float, rider: CharacterBody3D) -> int:
	if not is_instance_valid(_outpost_lift):
		return 0
	# Main drives this clock explicitly, so an empty cage must still
	# honor the world tree's pause. A passenger remains in player time
	# and must always reach a safe landing.
	if not _outpost_lift.carrying() and not can_process():
		return 0
	var landed := _outpost_lift.step(delta,rider)
	if landed>0:
		var destination := command_lift_target(command_lift_position(_outpost_lift_site))
		if not command_arena_active():
			# If the rooftop could not load, recover to the established apron.
			rider.relocate_player(destination if destination.is_finite() else command_lift_position(_outpost_lift_site))
			_forget_outpost_lift()
			return -1
	elif landed<0 and _command_tower:
		close_command_arena()
	return landed

func command_lift_prompt(at: Vector3) -> String:
	if not _command_rooftop and is_instance_valid(_outpost_lift):
		var status := _outpost_lift.prompt(at)
		if not status.is_empty():
			return status
	if command_arena_active():
		if _command_rooftop:
			return "SUMMIT ARENA  /  NO PASSIVE HEALING"
		return "COMMAND TOWER  /  NO PASSIVE HEALING" if is_instance_valid(_commander) and _commander.enabled else "COMMAND TOWER  /  SECURED"
	return ""

func _command_exit_reachable(at: Vector3) -> bool:
	return not _command_rooftop and _command_arena.contains_feet(at) and at.distance_squared_to(_command_arena.to_global(CommandArena.ENTRY))<=CommandArena.EXIT_DISTANCE*CommandArena.EXIT_DISTANCE

func command_lift_target(at: Vector3) -> Vector3:
	if command_arena_active():
		if not _command_exit_reachable(at):
			return Vector3.INF
		var landing := _command_return
		close_command_arena()
		return landing
	var site := command_lift_site(at)
	if site<0:
		return Vector3.INF
	if not commander_pending(site):
		return command_tower_arrival(site)
	var room := _open_outpost_tower(site)
	var boss_at := _map(room.to_global(CommandArena.BOSS))
	var spawned: Array[CharacterBody3D] = []
	_commander = _spawn_guard(self,COMMANDER_ID+site,0,boss_at,Vector2.ZERO,spawned,room.global_position.y)
	if not is_instance_valid(_commander):
		var fallback := _command_return
		close_command_arena()
		return fallback
	_commander_site = site
	_commander.rotation.y = PI
	_commander.set_arena_combat(room.global_position.y,room.global_position,room)
	_commander.defeated.connect(func():
		if is_instance_valid(room):
			room.set_rooftop_sealed(false),CONNECT_ONE_SHOT)
	room.seals_during_fight = true
	room.set_rooftop_sealed(true)
	_commander_hp.erase(site)
	return room.to_global(CommandArena.ENTRY)

func _open_outpost_tower(site: int) -> CommandArena:
	var midpoint: Vector2 = site_map(site)
	var exit_on_map := midpoint+COMMAND_LIFT_OFFSET+Vector2(0,-1.8)
	var exit_feet := _world(exit_on_map,_rendered_height(exit_on_map)+.12)
	var room := CommandArena.new()
	room.name = "CommandArena"
	room.position = to_local(_world(midpoint,height_at(midpoint)+COMMAND_TOWER_HEIGHT))
	add_child(room)
	var profile := FORT_IDS.find(site)
	room.build(String(POIS[site][0]),Commander.PROFILES[profile][2],true,profile,true)
	_command_arena = room
	_command_tower = true
	_outpost_arena_site = site
	_command_return = exit_feet
	return room

func begin_relay_rooftop(room: CommandArena, profile: int, armor: float, on_win: Callable) -> bool:
	if command_arena_active() or not is_instance_valid(room):
		return false
	var guard := Commander.new()
	guard.name = "SummitCommander"
	guard.set_meta(&"super_combat_credit",true)
	guard.configure_commander(profile)
	guard.commander_title += " / RELAY GUARD"
	guard.max_health = armor
	guard.position = CommandArena.BOSS
	guard.rotation.y = PI
	room.add_child(guard)
	guard.set_arena_combat(room.global_position.y,room.global_position)
	guard.defeated.connect(on_win,CONNECT_ONE_SHOT)
	guard.active = true
	room.set_rooftop_sealed(true)
	room.bind_phase_commander(guard)
	_command_rooftop = true
	_command_arena = room
	_commander = guard
	enemies.append(guard)
	return true

func finish_relay_rooftop(room_instance_id: int) -> void:
	# Keep the existing short death animation on the persistent roof.
	if _command_rooftop and is_instance_valid(_command_arena) and _command_arena.get_instance_id()==room_instance_id:
		close_command_arena(true)

func close_command_arena(show_defeat := false) -> void:
	if not command_arena_active():
		return
	if is_instance_valid(_commander):
		_retained_pursuers.erase(_commander.get_meta(&"encounter_id",""))
		enemies.erase(_commander)
		_commander.active = false
		_commander.collision_layer = 0
		if show_defeat and _command_rooftop and not _commander.enabled:
			# This is world presentation, so its lifetime follows the roof
			# instead of the player/UI clock during Time Stop.
			var retirement := Timer.new()
			retirement.one_shot = true
			_commander.add_child(retirement)
			retirement.timeout.connect(_commander.queue_free,CONNECT_ONE_SHOT)
			retirement.start(1.60)
		else:
			_commander.queue_free()
	_commander = null
	_commander_site = -1
	if not _command_rooftop:
		_command_arena.queue_free()
	else:
		_command_arena.set_rooftop_sealed(false)
	_command_rooftop = false
	_command_tower = false
	_outpost_arena_site = -1
	_command_arena = null
	_command_return = Vector3.INF

func commander_in_combat(at: Vector3) -> CharacterBody3D:
	var selected: CharacterBody3D
	var best := 180.0*180.0
	var candidates := [_commander]
	for node: CharacterBody3D in candidates:
		if is_instance_valid(node) and node.commander_engaged():
			var d := at.distance_squared_to(node.global_position)
			if d<best:
				best = d
				selected = node
	return selected

func _spawn_guard(holder: Node3D, id: int, index: int, pos: Vector2, cell_origin: Vector2, bucket: Array[CharacterBody3D], platform: float=INF, member_profile: int=-1) -> CharacterBody3D:
	var h := _rendered_height(pos) if platform==INF else platform
	var commander := id>=COMMANDER_ID
	var crowd := id>=FORT_GUARD_ID_START and not commander
	if h < WATER_LEVEL + 0.8 or (id>=10000 and not commander and not crowd and h>258.0):
		return null
	var guard_id := "%d:%d" % [id,index]
	if _retained_pursuers.has(guard_id):
		var linked: CharacterBody3D = _retained_pursuers[guard_id]
		if is_instance_valid(linked) and linked.enabled:
			return linked
		_retained_pursuers.erase(guard_id)
	if _defeated.has(guard_id):
		return null
	var e = Commander.new() if commander else Guard.new()
	e.name = "WildRemnant_%d_%d" % [id,index]
	e.exterior_creature = true
	e.fortress_crowd = crowd
	# Keep the original boss assignments and spread regular encounters
	# across six visual morphologies; encounter tuning is independent of the model.
	e.remnant_archetype = posmod(id+index,3 if commander else Guard.RemnantSculpt.FORM_COUNT)
	# A roster's save index need not be its ordinary member profile. Large
	# bands repeat the existing pair profiles rather than scaling with size.
	var profile := index if member_profile<0 else member_profile
	e.max_health = (120.0 + 18.0 * (profile % 3))
	e.attack_damage = 8.0 + (profile%5 if crowd else profile)
	# Do not increase pressure in the Meridian approach, forts or bosses.
	if not commander and not crowd and id!=30000:
		e.attack_damage += 2.0
		e.small_skirmish_pressure = true
	e.spawn_delay = 0.75 + (profile%7 if crowd else profile)*0.21
	# Lone frontier patrols put steady pressure on exposed players; garrisons
	# keep their individual cadence and use the shared recovery breaks.
	e.attack_repeat_delay = 2.36 + (profile%6)*0.14 if crowd else 1.70 + (profile%4)*0.14
	if commander:
		e.name = "FortressCommander_%d"%(id-COMMANDER_ID)
		e.configure_commander(FORT_IDS.find(id-COMMANDER_ID))
	else:
		e.notice_radius = 125.0
		e.attack_range = 49.0
	e.rotation.y = fposmod(pos.x*0.23+pos.y*0.51+float(index)*1.77,TAU)
	e.position = _world(pos-cell_origin,h+0.11)
	if holder!=self:
		e.position.z -= NORTH
	holder.add_child(e)
	if crowd:
		var key := _cell(pos)
		if int(_fort_cells.get(key,[-1])[0])==GHOSTLIGHT_SITE:
			var turn := FortDistrict.street_patrol_end(cell_origin,_cell_extent(key),site_map(GHOSTLIGHT_SITE),pos)
			if turn.is_finite():
				e.fixed_street_turnaround = e.spawn_pos+Vector3(turn.x-pos.x,0.0,pos.y-turn.y)
	e.active = false
	e.defeated.connect(func():
		_defeated[guard_id] = true
		enemy_down.emit()
		if commander:
			var site := id-COMMANDER_ID
			var chunk: Node3D = chunks.get(_cell(site_map(site)))
			if is_instance_valid(chunk):
				var banner := chunk.find_child("BossLiftMarker_%d"%site,true,false)
				if is_instance_valid(banner):
					var label := banner.get_node_or_null("TowerBanner") as Label3D
					if label!=null:
						label.text="COMMAND TOWER\nSUMMIT ACCESS"
			var reward := FORT_IDS.find(site)
			if reward>=0:
				commander_down.emit(REWARD_NAMES[reward],COMMANDER_REWARDS[reward])
	)
	e.set_meta(&"encounter_id", guard_id)
	if id!=30000:
		e.set_meta(&"super_combat_credit",true)
	if _defeated.has(guard_id):
		# An unloaded encounter keeps the same defeated state on return.
		e.health = 0.0
		e.enabled = false
		e.collision_layer = 0
		e.hide()
	enemies.append(e)
	bucket.append(e)
	return e

func reset_encounters(preserve_world_progress: bool = false) -> void:
	close_command_arena()
	if preserve_world_progress:
		# Rest refreshes repeatable encounters, not commander rewards,
		# secured relays, map unlocks, world damage or save progress.
		for id: String in _defeated.keys():
			if id.get_slice(":",0).to_int()<COMMANDER_ID:
				_defeated.erase(id)
	else:
		_defeated.clear()
	_commander_hp.clear()
	if is_instance_valid(_commander):
		_retained_pursuers.erase(_commander.get_meta(&"encounter_id",""))
		enemies.erase(_commander)
		_commander.queue_free()
		_commander = null
		_commander_site = -1
	if not preserve_world_progress:
		_secured.clear()
	for id: String in _fort_live.keys():
		_drop_fort_guard(id,false)
	for e: CharacterBody3D in _retained_pursuers.values():
		if is_instance_valid(e):
			enemies.erase(e)
			e.queue_free()
	_retained_pursuers.clear()
	_fort_wounds.clear()
	for enemy: CharacterBody3D in enemies:
		if is_instance_valid(enemy):
			enemy.call("reset_enemy")

func nearest_site(p: Vector2, limit: float) -> int:
	var nearest := -1
	var best := limit*limit
	for i in POIS.size():
		if not overworld_site_visible(i):
			continue
		var position_on_map: Vector2 = site_map(i)
		var d := position_on_map.distance_squared_to(p)
		if d < best:
			best = d
			nearest = i
	return nearest

func current_site_title() -> String:
	return String(POIS[_near_site][0]) if _near_site>=0 else String(REGION_NAMES[biome_at(_origin(_focus)+Vector2.ONE*CELL*0.5)])

func survey_at(pos: Vector3) -> String:
	if not legacy_overworld_structures:
		return ""
	var i := nearest_site(_map(pos),66.0)
	if i < 0 or POIS[i][2] in ["base","anomaly"]:
		return ""
	if _secured.has(i):
		return "RELAY ONLINE"
	var poi: Vector2 = site_map(i)
	# Visitors claim the dispatch terminal after clearing its guards.
	var console_point := _world(poi+Vector2(0,-30.0),height_at(poi))
	if pos.distance_to(console_point)>9.0:
		return ""
	var alive := 0
	var command_cell := _cell(poi)
	if i in FORT_IDS:
		if not _defeated.has("%d:0"%[COMMANDER_ID+i]):
			alive += 1
		var command_id := _fort_unit_id(i,command_cell)
		for j in int(_fort_tile_counts.get(command_cell,0)):
			if not _defeated.has("%d:%d"%[command_id,j]):
				alive += 1
	else:
		var prefix := "%d:"%i
		for e: CharacterBody3D in enemies:
			if is_instance_valid(e) and e.get_meta(&"encounter_id","").begins_with(prefix) and e.enabled:
				alive += 1
	return "RELAY OFFLINE / %d REMNANTS" % alive if alive>0 else "X / BRING RELAY ONLINE"

func try_survey(pos: Vector3) -> bool:
	if survey_at(pos)!="X / BRING RELAY ONLINE":
		return false
	var i := nearest_site(_map(pos),66.0)
	_secured[i] = true
	return true

func is_secured(index: int) -> bool:
	return _secured.has(index)

func _build_corridor(holder: Node3D,key: Vector2i,origin: Vector2) -> void:
	var strips := _road_strips(key,not legacy_overworld_structures)
	if not strips.is_empty():
		var road := SurfaceTool.new()
		road.begin(Mesh.PRIMITIVE_TRIANGLES)
		if _road_on_regular_cell(road,key,origin,origin,strips,SUBDIVISIONS,false)>0:
			holder.add_child(Road.mesh_instance(road,"MaintenanceRoad"))
	if key==_cell(EAST_LEDGE_CROSSING):
		holder.add_child(EastLedgePaint.build(EAST_LEDGE_CROSSING,origin,Callable(self,&"_rendered_height")))
	if not legacy_overworld_structures:
		return
	var sites: Array = _route_feature_bins.get(key,_empty)
	if sites.is_empty():
		return
	var land := FrontierLand.new()
	for data: Array in sites:
		var loc: Vector2 = data[0]
		if _in_tunnel(loc,38.0):
			continue
		var at := Vector3(loc.x-origin.x,_rendered_height(loc),origin.y-loc.y)
		land.build_feature(at,data[1],data[2],data[3],
			func(p: Vector3) -> float: return _rendered_height(origin+Vector2(p.x,-p.z)),
			_roadside_marker_shoulder(data[3]))
		# The distinct worksite profiles already provide roadside identity.
		# No floating caption or orphaned sign-only collision pole.
	_flush_landscape(holder,land,"CorridorInfrastructure")

# The route reads through repeated split-rock forms rather than additional
# writing. Place them outside the old road and across its gravel transition.
func _ensure_relay_wayfinding_index() -> void:
	var mode := int(windows_expansion_enabled())
	if _relay_wayfinding_mode==mode:
		return
	_relay_wayfinding_pairs = _solve_relay_wayfinding_points()
	_relay_wayfinding_cells.clear()
	for i in range(0,_relay_wayfinding_pairs.size(),2):
		var tile := _cell(_relay_wayfinding_pairs[i])
		if not _relay_wayfinding_cells.has(tile):
			_relay_wayfinding_cells[tile] = []
		_relay_wayfinding_cells[tile].append(i)
	_relay_wayfinding_mode = mode

func relay_road_wayfinding_points() -> Array[Vector2]:
	_ensure_relay_wayfinding_index()
	return _relay_wayfinding_pairs.duplicate()

func _solve_relay_wayfinding_points() -> Array[Vector2]:
	var result: Array[Vector2] = []
	var path: PackedVector2Array = _road_courseways.get(Vector2i(HUB_SITE,GHOSTLIGHT_SITE),PackedVector2Array())
	# Omit the marked middle split-rock pair; the remaining approach
	# cairns and the two trail cues retain their positions and scale.
	for station: float in [5515.0,5968.0]:
		for index in range(1,path.size()):
			var a := path[index-1]
			var b := path[index]
			if station<a.y or station>b.y or b.y-a.y<.001:
				continue
			var at := a.lerp(b,(station-a.y)/(b.y-a.y))
			var heading := (b-a).normalized()
			var shoulder := _road_sign_shoulder(-1,at,Vector2.ZERO,heading)
			var board_at := at+shoulder
			if _road_sign_clear(board_at):
				result.append(board_at)
				result.append(heading)
			break
	if windows_expansion_enabled():
		# The two footpath pairs grow smaller and farther apart so the
		# marked trail reads as a suggestion rather than a fenced lane.
		for point: Vector2 in [Vector2(-4.8,6035.0),Vector2(4.2,6072.0)]:
			if _road_sign_clear(point) and not _in_tunnel(point,12.0):
				result.append(point)
				result.append(Vector2.DOWN)
	return result

func _build_relay_road_wayfinding(holder: Node3D, key: Vector2i, origin: Vector2) -> void:
	_ensure_relay_wayfinding_index()
	for i: int in _relay_wayfinding_cells.get(key,_empty):
		var at := _relay_wayfinding_pairs[i]
		var facing := _relay_wayfinding_pairs[i+1]
		var board := Node3D.new()
		board.name = "RelayTrailCairn%d"%i
		holder.add_child(board)
		board.position = Vector3(at.x-origin.x,_rendered_height(at),origin.y-at.y)
		board.rotation.y = atan2(-facing.x,facing.y)
		var finish := FrontierLand.new()
		var size := 1.0 if at.y<6035.0 else (.70 if at.y<6050.0 else .56)
		# A leaning pair forms a repeated notch in the skyline. The warm
		# mineral inlay is material only: no lamps, collider or billboard.
		finish.put(Vector3(-.36,.64,.1)*size,Vector3(.61,1.53,.57)*size,
			Basis(Vector3.FORWARD,-.18),FrontierLand.OXIDE,false,false)
		finish.put(Vector3(.37,.86,-.07)*size,Vector3(.68,1.93,.62)*size,
			Basis(Vector3.FORWARD,.17),FrontierLand.OXIDE,false,false)
		finish.part(Vector3(.17,.19,.35)*size,Vector3(1.37,.37,.85)*size,.22,FrontierLand.SLATE)
		finish.part(Vector3(.42,1.29,.24)*size,Vector3(.40,.16,.05)*size,-.07,Color("#b8875f"))
		_flush_landscape(board,finish,"RelayTrailStone")


func _build_farlight_arrival(holder: Node3D,key: Vector2i,origin: Vector2) -> void:
	for i in FarlightArrival.APPROACHES.size():
		var at: Vector2 = FarlightArrival.APPROACHES[i][0]
		if _cell(at)!=key:
			continue
		var forward: Vector2 = FarlightArrival.APPROACHES[i][1]
		var root := Node3D.new()
		root.name = "FarlightArrival_%d"%i
		root.position = Vector3(at.x-origin.x,_rendered_height(at),origin.y-at.y)
		# The sign face (+Z) reads from outside the village.
		root.rotation.y = atan2(-forward.x,forward.y)
		holder.add_child(root)
		var ground := func(offset: Vector3) -> float:
			return _rendered_height(_map(root.to_global(offset)))-root.global_position.y
		_flush_landscape(root,FarlightArrival.build(root,ground),"FarlightWayfinding")


# Road footprints do not depend on near/far terrain ownership. Reuse
# them for each rebake of the same horizon tile; prune with that group.
func _coarse_road_strips(cell: Vector2i) -> Array[Dictionary]:
	if not _roads.has(cell) and not _fort_cells.has(cell):
		return []
	var cache: Dictionary = _coarse_road_cache.get_or_add(_coarse_key(cell),{})
	if not cache.has(cell):
		cache[cell] = _road_strips(cell,true)
	return cache[cell]


func _road_strips(key: Vector2i,include_forts: bool=false) -> Array[Dictionary]:
	var junction := _paint_junction_for_cell(key)
	var resolve := junction>=0
	var cache_key := Vector3i(key.x,key.y,int(include_forts))
	if resolve and _paint_junction_cells.has(cache_key):
		return _paint_junction_cells[cache_key]
	var strips: Array[Dictionary] = []
	for line: Array in _roads.get(key,_empty):
		var visual_line := _relay_terminal_line(line)
		var strip := Road.footprint(visual_line)
		var a: Vector2 = visual_line[0]
		var b: Vector2 = visual_line[1]
		if windows_expansion_enabled() and absf(b.y-GHOSTLIGHT_PAVEMENT_END)<.025 				and maxf(absf(a.x),absf(b.x))<=.04 and b.y>a.y 				and Vector2(visual_line[3]).length()<.20:
			strip = Road.rounded_terminal(strip)
		strips.append(strip)
	if include_forts:
		var at := _origin(key)
		for site: int in _fort_cells.get(key,_empty):
			var center: Vector2 = site_map(site)
			for line: Array in Road.fort_arterials(center,FORT_SIDE):
				var strip := Road.footprint(line)
				if Road.overlaps(strip,at,at+Vector2.ONE*CELL):
					strip["markings"] = line[5]
					strips.append(strip)
	if resolve:
		strips = Road.disjoint_pavement(strips)
		if junction==0:
			# The broad Basin merge had no lateral markings at all after
			# overlap removal. Retain the winning lane's guidance stripe,
			# not its internal shoulder or the competing lane's paint.
			for piece: Dictionary in strips:
				if piece.get("junction",false):
					piece["junction_center"] = true
		_paint_junction_cells[cache_key] = strips
	# Give the one straight Meridian outlet a welded start. Its previous
	# normal 7.5 cm render bias left a visible step above the fixed apron.
	var join_at := HUB_MAP+HUB_ROAD_OUTLET
	for piece: Dictionary in strips:
		var line: Array = piece.line
		if _site_heights.size()>HUB_SITE and line[0].y>=join_at.y-.01 and line[0].y<join_at.y+Road.MERIDIAN_FINISH_LENGTH and absf(line[0].x)<.01 and absf(line[1].x)<.01:
			piece["meridian_join"] = Vector2(join_at.y,float(_site_heights[HUB_SITE])+.016)
	return strips

func _relay_terminal_line(line: Array) -> Array:
	# On the expanded map the surveyed Ghostlight approach changes from
	# service road to a walking route. Narrow the actual pavement polygon
	# instead of terminating a full-width rectangle in the forest.
	var a: Vector2 = line[0]
	var b: Vector2 = line[1]
	if not windows_expansion_enabled() or a.y<GHOSTLIGHT_TAPER_START-.01 or b.y>GHOSTLIGHT_PAVEMENT_END+.02 			or b.y<=a.y or maxf(absf(a.x),absf(b.x))>.04:
		return line
	var narrowed := line.duplicate()
	var alpha_a := smoothstep(GHOSTLIGHT_TAPER_START,GHOSTLIGHT_PAVEMENT_END,a.y)
	var alpha_b := smoothstep(GHOSTLIGHT_TAPER_START,GHOSTLIGHT_PAVEMENT_END,b.y)
	narrowed[2] = Vector2(line[2])*lerpf(1.0,.18,alpha_a)
	narrowed[3] = Vector2(line[3])*lerpf(1.0,.18,alpha_b)
	return narrowed

func _relay_footpath_tone(point: Vector2) -> float:
	if not windows_expansion_enabled() or point.y<6003.0 or point.y>6098.0 or absf(point.x)>12.0:
		return 0.0
	var station := point.y-GHOSTLIGHT_PAVEMENT_END
	var center := sin(clampf(station*.04,0.0,PI))*1.65
	var width := lerpf(4.8,1.75,smoothstep(0.0,72.0,station))
	var across := 1.0-smoothstep(width*.45,width+3.3,absf(point.x-center))
	return across*smoothstep(-12.5,-2.0,station)*(1.0-smoothstep(61.0,82.0,station))

func _paint_junction_for_cell(key: Vector2i) -> int:
	if _frontier_highway_pads.has(key):
		return ROAD_PAINT_JUNCTIONS.size()
	var start := _origin(key)
	var end := start+Vector2.ONE*CELL
	for i in ROAD_PAINT_JUNCTIONS.size():
		var junction: Vector2 = ROAD_PAINT_JUNCTIONS[i]
		if junction.distance_squared_to(junction.clamp(start,end))<=ROAD_PAINT_JUNCTION_RADIUS*ROAD_PAINT_JUNCTION_RADIUS:
			return i
	return -1

func _road_on_regular_cell(surface: SurfaceTool,key: Vector2i,origin: Vector2,mesh_origin: Vector2,
		strips: Array[Dictionary],resolution: int,coarse: bool,bake_cache: Dictionary={}) -> int:
	var extent := _cell_extent(key)
	var step := extent/resolution
	if step.x<.001 or step.y<.001:
		return 0
	# The same edge selection is shared by fine, regular coarse and
	# stitched coarse meshes. Protected merges and tunnel approaches
	# retain the original unobstructed pavement.
	var edge_flags := _road_edge_flags(key,strips)
	var count := 0
	var cached: Dictionary = {}
	var rows: PackedFloat32Array = _terrain_samples.get(key,PackedFloat32Array()) if not coarse else PackedFloat32Array()
	var stride := resolution+1
	for strip_index in strips.size():
		var strip: Dictionary = strips[strip_index]
		var lip: bool = edge_flags[strip_index]
		var first := Vector2i(((Vector2(strip.lower)-origin)/step).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*(resolution-1))
		var last := Vector2i(((Vector2(strip.upper)-origin)/step).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*(resolution-1))
		for y in range(first.y,last.y+1):
			for x in range(first.x,last.x+1):
				var from := origin+Vector2(x,y)*step
				var right := from+Vector2(step.x,0)
				var rear := from+Vector2(0,step.y)
				var far := from+step
				var index := y*stride+x
				var levels: Vector4
				if not rows.is_empty():
					levels = Vector4(rows[index],rows[index+1],rows[index+stride],rows[index+stride+1])
				else:
					for point: Vector2 in [from,right,rear,far]:
						if not cached.has(point):
							cached[point] = _baked_height(point,bake_cache) if coarse else height_at(point)
					levels = Vector4(cached[from],cached[right],cached[rear],cached[far])
				var marking: bool = strip.get("markings",true)
				count += Road.emit_triangle(surface,strip,PackedVector2Array([from,rear,right]),Vector3(levels.x,levels.z,levels.y),mesh_origin,Road.DRAW_BIAS,marking,lip)
				count += Road.emit_triangle(surface,strip,PackedVector2Array([rear,far,right]),Vector3(levels.z,levels.w,levels.y),mesh_origin,Road.DRAW_BIAS,marking,lip)
	return count

func _road_edge_flags(key: Vector2i,strips: Array[Dictionary]) -> Array[bool]:
	var result: Array[bool] = []
	var shoulders := _paint_junction_for_cell(key)<0 and not _tunnel_bins.has(key)
	for strip: Dictionary in strips:
		result.append(shoulders and _road_edge_has_clear_shoulder(strip,strips))
	return result

func _road_edge_has_clear_shoulder(strip: Dictionary,strips: Array[Dictionary]) -> bool:
	var line: Array = strip.line
	for other: Dictionary in strips:
		var neighbor: Array = other.line
		# The same strip or its directly mitered continuation shares its
		# cross-section. Any other overlapping footprint stands down.
		if line==neighbor or (line[0]==neighbor[1] and line[2]==neighbor[3]) \
				or (line[1]==neighbor[0] and line[3]==neighbor[2]):
			continue
		if Road.overlaps(strip,other.lower,other.upper):
			return false
	return true

func _stitch_road_triangle(surface: SurfaceTool,strips: Array[Dictionary],points: PackedVector2Array,
		levels: Vector3,origin: Vector2,edge_flags: Array[bool]) -> int:
	var lower := points[0].min(points[1]).min(points[2])
	var upper := points[0].max(points[1]).max(points[2])
	var count := 0
	for i in strips.size():
		var strip: Dictionary = strips[i]
		if Road.overlaps(strip,lower,upper):
			count += Road.emit_triangle(surface,strip,points,levels,origin,Road.DRAW_BIAS,strip.get("markings",true),edge_flags[i])
	return count

# Reject a collision-solver correction through solid terrain. Height data
# is the same triangle mesh used for collision, not the coarse horizon.
func crossed_solid_ground(before: Vector3,after: Vector3) -> bool:
	var start := _map(before)
	var finish := _map(after)
	if not contains_position(before) or not contains_position(after) or not _terrain_samples.has(_cell(start)) \
			or not _terrain_samples.has(_cell(finish)):
		return false
	var floor_before := _rendered_height(start)
	if before.y<floor_before-.08 or before.y>floor_before+1.30:
		return false
	var floor_after := _rendered_height(finish)
	if after.y>=floor_after-.26 or before.y<floor_after-.08:
		return false
	# Below-surface travel inside a bored road is intentionally possible.
	return not _in_tunnel(finish,18.0)

func nearby_recovery_ground(at: Vector3) -> Vector3:
	var map_at := _map(at)
	if not contains_position(at) or not _terrain_samples.has(_cell(map_at)) or _in_tunnel(map_at,18.0):
		return Vector3.INF
	var floor := _rendered_height(map_at)
	if absf(floor-at.y)>.50:
		return Vector3.INF
	return Vector3(at.x,floor+.10,at.z)

func _rendered_height(p: Vector2) -> float:
	return _interpolated_height(p,SUBDIVISIONS,false)

func _terrain_vertex(p: Vector2, coarse: bool) -> float:
	return maxf(_surveyed_approach_grade(p,_roadbed_height(p,_raw_height(p))),WATER_LEVEL) if coarse else height_at(p)

func _interpolated_height(p: Vector2, resolution: int, coarse: bool, sample_cache: Variant=null) -> float:
	var key := _cell(p)
	var origin := _origin(key)
	var step := _cell_extent(key)/resolution
	if step.x<=0.0001 or step.y<=0.0001:
		return height_at(p)
	var relative := (p-origin)/step
	if not coarse and _terrain_samples.has(key):
		return _resident_triangle_height(relative,resolution,_terrain_samples[key])
	var uv := relative.floor().clamp(Vector2.ZERO,Vector2.ONE*(resolution-1))
	var frac := (relative-uv).clamp(Vector2.ZERO,Vector2.ONE)
	var a := origin+uv*step
	var b := a+Vector2(step.x,0)
	var c := a+Vector2(0,step.y)
	var d := a+step
	var e := a if frac.x+frac.y<=1.0 else d
	var hb := _sample_lattice(b,coarse,sample_cache)
	var hc := _sample_lattice(c,coarse,sample_cache)
	var he := _sample_lattice(e,coarse,sample_cache)
	if frac.x+frac.y<=1.0:
		return he*(1.0-frac.x-frac.y)+hb*frac.x+hc*frac.y
	return he*(frac.x+frac.y-1.0)+hb*(1.0-frac.y)+hc*(1.0-frac.x)

static func _resident_triangle_height(relative: Vector2,resolution: int,grid: PackedFloat32Array) -> float:
	var uv := relative.floor().clamp(Vector2.ZERO,Vector2.ONE*(resolution-1))
	var frac := (relative-uv).clamp(Vector2.ZERO,Vector2.ONE)
	var stride := resolution+1
	var index := int(uv.y)*stride+int(uv.x)
	if frac.x+frac.y<=1.0:
		return grid[index]*(1.0-frac.x-frac.y)+grid[index+1]*frac.x+grid[index+stride]*frac.y
	return grid[index+stride+1]*(frac.x+frac.y-1.0)+grid[index+1]*(1.0-frac.y)+grid[index+stride]*(1.0-frac.x)

func _sample_lattice(p: Vector2,coarse: bool,sample_cache: Variant) -> float:
	if sample_cache==null:
		return _terrain_vertex(p,coarse)
	if not sample_cache.has(p):
		sample_cache[p] = _terrain_vertex(p,coarse)
	return sample_cache[p]

func _flush_landscape(holder: Node3D,land: RefCounted,label: String,bore: bool=false) -> void:
	if label=="MeridianPromenade":
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var edges := SurfaceTool.new()
		edges.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Draw the straight approach's exact top with metre-space UVs, as on
		# ordinary roads. The retired side turnouts contribute no geometry.
		for i in land.groups[0].size():
			var slab: Transform3D = land.groups[0][i]
			var points: Array[Vector3] = [Vector3(-.5,.5,-.5),Vector3(.5,.5,-.5),Vector3(.5,.5,.5),Vector3(-.5,.5,.5)]
			for index: int in [0,1,2,0,2,3]:
				var vertex: Vector3 = slab*points[index]
				vertex.y+=.006
				surface.set_uv(Vector2(vertex.x,vertex.z))
				surface.set_color(Color(0,0,0,0))
				surface.add_vertex(vertex)
			var low: Vector3 = slab*points[0]+Vector3.UP*.006
			var high: Vector3 = slab*points[2]+Vector3.UP*.006
			Road.append_apron_edges(edges,low,high)
		holder.add_child(Road.mesh_instance(surface,"MeridianPromenadeRoad"))
		if not land.groups[0].is_empty():
			holder.add_child(Road.mesh_instance(edges,"MeridianPromenadeEdges"))
	else:
		for i in _land_meshes.size():
			_batch(holder,label+str(i),_liner_mesh if bore and i==0 else _land_meshes[i],land.groups[i],land.tints[i])
	if land.solids.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = label + "Collision"
	if label=="MeridianPromenade":
		# This continuous pavement is acoustically a road even outside
		# the ramp's travel-support polygon. Resolve the physical deck
		# before location-based fallbacks can treat it as indoor rubber.
		body.set_meta(&"crackshot_surface_id",SURFACES.id(&"road_aggregate"))
	body.collision_layer = 1
	body.collision_mask = 0
	holder.add_child(body)
	for data: Array in land.solids:
		var shape := BoxShape3D.new()
		shape.size = data[2]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = Transform3D(data[0], data[1])
		body.add_child(cs)

func _hostile_fort_proxy(land: RefCounted,at: Vector3) -> void:
	# Fort-only horizon shorthand: a compact heavy keep with high,
	# outward-leaning red-black pylons. This is a batch within existing
	# terrain proxy groups, not another distant marker or a point light.
	land.part(at+Vector3(0,6.0,0),Vector3(24.0,12.0,13.0),.20,FrontierLand.SLATE)
	land.part(at+Vector3(0,13.9,0),Vector3(11.3,5.2,10.8),.20,FrontierLand.STEEL)
	for side: float in [-1.0,1.0]:
		land.put(at+Vector3(side*8.7,10.0,0),Vector3(3.3,21.0,3.4),
			Basis(Vector3.FORWARD,-side*.20),FrontierLand.SLATE,false,false)
		land.put(at+Vector3(side*10.8,18.2,-.12),Vector3(1.6,4.0,1.65),
			Basis(Vector3.FORWARD,-side*.20),FrontierLand.OXIDE,false,false)

func _meridian_horizon_proxy(land: RefCounted,at: Vector3) -> void:
	# A subdued, broad twin-keel silhouette at beyond-carrier
	# distances, not a bright vertical marker above its roof.
	var carrier_origin := at+MeridianBase.NEW_HUB_OFFSET+Vector3.UP*MeridianBase.FLIGHT_RISE
	for side: float in [-1.0,1.0]:
		var keel := carrier_origin+Vector3(side*91.0,7.0,0.0)
		land.part(keel,Vector3(50.0,8.0,196.0),0.0,FrontierLand.STEEL)
		land.part(keel+Vector3.UP*8.0,Vector3(36.0,6.0,112.0),0.0,FrontierLand.SLATE)
	land.part(carrier_origin+Vector3.UP*12.0,Vector3(182.0,4.0,9.0),0.0,FrontierLand.OXIDE)

func _refresh_proxies(center: Vector2i,only: Dictionary = {}) -> void:
	var coarse := _coarse_key(center)
	for group: Vector2i in _proxy_nodes.keys():
		if maxi(absi(group.x-coarse.x),absi(group.y-coarse.y))>COARSE_RADIUS:
			_proxy_nodes[group].queue_free()
			_proxy_nodes.erase(group)
			_proxy_exclusions.erase(group)
	for y in range(-COARSE_RADIUS,COARSE_RADIUS+1):
		for x in range(-COARSE_RADIUS,COARSE_RADIUS+1):
			var group := coarse+Vector2i(x,y)
			if not _proxy_bins.has(group) or (not only.is_empty() and not only.has(group)):
				continue
			var excluded: Array[int] = []
			for i in _proxy_bins[group].size():
				var row: Array = _proxy_bins[group][i]
				var p: Vector2 = row[0]
				# The carrier is independently resident; terrain ownership is
				# not a valid proxy for its actual mesh visibility.
				if int(row[2])==0 and int(row[1])==HUB_SITE and is_instance_valid(base):
					if base.visible:
						excluded.append(i)
					continue
				# Distance alone doesn't guarantee the queued detailed source
				# exists yet (especially after travel or a fast sprint on Web).
				if chunks.has(_cell(p)):
					excluded.append(i)
			if _proxy_nodes.has(group):
				if _proxy_exclusions[group]==excluded:
					continue
				_proxy_nodes[group].hide()
				_proxy_nodes[group].queue_free()
			var land := FrontierLand.new()
			var group_origin := _origin(group*COARSE_GROUP_SIZE)
			for i in _proxy_bins[group].size():
				if i in excluded:
					continue
				var data: Array = _proxy_bins[group][i]
				var map_at: Vector2 = data[0]
				var offset := map_at-group_origin
				var h := height_at(map_at) if float(data[5])==INF else float(data[5])
				var at := Vector3(offset.x,h,-offset.y)
				var kind: int = data[2]
				var id: int = data[1]
				if kind==0 and id in FORT_IDS:
					_hostile_fort_proxy(land,at)
				elif kind==0 and id==HUB_SITE:
					_meridian_horizon_proxy(land,at)
				elif kind==0:
					var d := 10.0
					var rise := 17.0 if POIS[id][2]!="anomaly" else 23.0
					land.part(at+Vector3(0,rise*0.40,0),Vector3(d,rise*0.80,d),0.31,FrontierLand.STEEL)
					land.part(at+Vector3(0,rise*0.91,0),Vector3(d*0.25,rise*0.24,d*0.25),0.31,FrontierLand.TEAL,false,true)
					for wing: float in [-1.0,1.0]:
						land.part(at+Vector3(wing*d*1.45,3.4,-wing*8.0),Vector3(d*1.5,6.8,d),wing*0.3,FrontierLand.OXIDE)
				elif kind>=7:
					var spec: Vector4 = data[3]
					var dims := Vector3(spec.x,spec.y,spec.z)
					var metal: Color = data[4] if kind==7 else (Color("#424e56") if spec.z>1.2 else Color("#566168"))
					land.part(at+Vector3.UP*dims.y*0.5,dims,spec.w,metal)
					if kind==7:
						land.part(at+Vector3.UP*(dims.y+0.55),Vector3(dims.x*0.94,1.1,dims.z*0.92),0.0,FrontierLand.OXIDE)
						land.part(at+Vector3(0,dims.y+1.15,dims.z*0.41),Vector3(dims.x*0.83,0.10,0.20),0,FrontierLand.TEAL,false,true)
				elif kind>=5:
					var h_tower := 17.0 if kind==5 else 13.0
					land.part(at+Vector3(0,h_tower/2.0,0),Vector3(8.4,h_tower,8.4),0,FrontierLand.STEEL)
					land.part(at+Vector3(0,h_tower,0),Vector3(11,1.6,11),0,FrontierLand.OXIDE)
					land.part(at+Vector3(0,h_tower+4.7,0),Vector3(0.48,8.0,0.48),0,FrontierLand.SLATE)
					land.part(at+Vector3(0,h_tower+8.5,0),Vector3(0.56,1.1,0.56),0,FrontierLand.AMBER,false,true)
				else:
					land.part(at+Vector3(0,2.6,0),Vector3(14,5.2,8),id%5*0.6,FrontierLand.OXIDE)
					land.part(at+Vector3(0,7.8,0),Vector3(3.4,8.7,3.4),0,FrontierLand.STEEL)
					land.part(at+Vector3(0,12.1,0),Vector3(1.1,0.7,1.3),0,FrontierLand.AMBER,false,true)
			var holder := Node3D.new()
			holder.name = "DistantInfrastructure_%s_%s"%[group.x,group.y]
			holder.position = _world(group_origin)
			add_child(holder)
			_flush_landscape(holder,land,"Skyline")
			for visual: MultiMeshInstance3D in holder.get_children():
				# The detailed cells are selected by camera-centred square. The
				# coarse district is only enabled for cells outside that square.
				visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_proxy_nodes[group]=holder

			_proxy_exclusions[group] = excluded

## One shared visual uniform affects existing and newly streamed terrain.
func set_rain_wetness(value: float) -> void:
	var next := clampf(value,0.,1.)
	if is_equal_approx(next,_rain_wetness):
		return
	_rain_wetness=next
	RenderingServer.global_shader_parameter_set(&"crackshot_wilderness_wetness",_rain_wetness)
	if is_instance_valid(_terrain_mat):
		_terrain_mat.set_shader_parameter(&"rain_wetness",next)
