extends RefCounted
## New Basin species. Each entry is a complete morphology, habitat and
## temperament, not a material variant of one of the original three.
# [name, disposition, gait, body width, back height, length, appendage span,
#  health, max speed, dorsal skin, tissue, accent]
enum Gait { GRAZE, SCUTTLE, BOUND, STALK, GLIDE, HOVER, UNDULATE }
enum Disposition { TERRITORIAL, DEFENSIVE, PASSIVE }
const FIRST := 3
const ROWS := [
	["SILT STRIDER",1,Gait.STALK,.28,1.24,1.42,.91,62.0,4.20,"#968053","#41382c","#e3d29b"],
	["ASH ROLLER",0,Gait.UNDULATE,.53,.61,1.76,.65,92.0,4.45,"#514155","#241e2d","#f4b33e"],
	["GLINTWEAVER",1,Gait.SCUTTLE,.31,.66,1.23,1.25,49.0,5.62,"#315d70","#172f3b","#52efcf"],
	["SAIL CREST",1,Gait.GRAZE,.57,.81,2.10,.75,125.0,3.40,"#a56645","#462f2a","#f6ce72"],
	["MIRE SKIPPER",2,Gait.BOUND,.35,.54,1.02,.58,39.0,5.80,"#446d47","#233e2e","#b5ef80"],
	["CROWN MANTIS",0,Gait.STALK,.33,1.38,1.33,.71,102.0,5.05,"#a78b35","#554522","#ffe4a8"],
	["RUST DREDGER",0,Gait.SCUTTLE,.67,.62,1.48,.99,157.0,3.55,"#91483d","#45242c","#ff9a60"],
	["LANTERN MOTH",2,Gait.HOVER,.19,.67,.79,1.46,28.0,4.65,"#8557a2","#3c2553","#f7b8ff"],
	["FROST FINCH",2,Gait.GLIDE,.23,.81,1.12,1.54,34.0,6.40,"#93b9cd","#394e73","#ddf9ff"],
	["TIDE MANTA",2,Gait.GLIDE,.34,.56,1.56,1.71,56.0,4.70,"#286c72","#183b4b","#63f4f0"],
	["CINDER KESTREL",1,Gait.GLIDE,.21,.92,1.03,1.35,51.0,6.65,"#a44148","#4a2434","#ffa99a"],
	["VESPER JELLY",2,Gait.HOVER,.38,.63,.73,.82,23.0,3.40,"#634a92","#312547","#bd9fff"],
	["SHARD TORTOISE",1,Gait.GRAZE,.63,.72,1.38,.83,147.0,2.70,"#436388","#26334d","#7ec0ff"],
	["NEEDLE WYRM",0,Gait.UNDULATE,.30,.44,2.47,.83,83.0,5.12,"#b06a81","#4e2844","#ffb5b3"],
	["VEIL RUNNER",2,Gait.BOUND,.26,.84,1.36,.61,43.0,6.60,"#467d80","#24494b","#a4ffe1"],
	["RIDGE ANTLER",1,Gait.GRAZE,.47,1.11,1.84,.77,118.0,4.18,"#8e8373","#464238","#ffe3bf"],
	["ORCHID SIPHON",2,Gait.HOVER,.30,.86,1.12,1.12,40.0,3.80,"#9a4a79","#45223f","#ffd0e2"],
]
# Individual longitudinal pigment patterns, tail to head. Positive
# values mix in the species' accent pigment; negative values mix in
# its dark tissue. Smooth loft interpolation keeps the markings organic.
const DORSAL_PATTERNS := [
	[-.18,.04,.37,.12,-.06,.31], # Silt strider: pale shoulder
	[.22,-.15,.34,-.22,.23,-.13], # Ash roller: alternating plates
	[-.08,.34,.16,-.19,.43,.08], # Glintweaver: contrasting collar
	[.08,.18,.45,.32,-.15,-.04], # Sail crest: warm saddle
	[-.22,-.10,.27,.40,.07,.19], # Mire skipper: bright back
	[.31,.06,-.12,.15,.45,.23], # Crown mantis: gold forebody
	[-.26,.09,.37,.18,-.08,.04], # Rust dredger: oxidized shell
	[.12,.40,.29,-.08,.08,.36], # Lantern moth: wing-root mantle
	[.42,.23,-.16,.04,.21,.34], # Frost finch: pale tail and crown
	[-.13,.02,.30,.42,.22,-.05], # Tide manta: central turquoise
	[.25,-.09,.10,.39,.14,-.20], # Cinder kestrel: warm mantle
	[.40,.31,.05,-.12,.24,.38], # Vesper jelly: luminous margins
	[-.20,.32,-.06,.41,.12,-.13], # Shard tortoise: mineral bands
	[.35,-.17,.29,-.10,.13,.40], # Needle wyrm: striped spine
	[-.16,.15,.42,.04,-.09,.25], # Veil runner: dorsal flash
	[.18,-.12,.07,.34,.42,.10], # Ridge antler: pale neck
	[.32,.41,.08,-.14,.19,.27], # Orchid siphon: petal gradient
]
static func dorsal_colors(kind:int) -> Array[Color]:
	var data:=info(kind)
	var skin:=Color(data[9])
	var dark:=Color(data[10])
	var flash:=Color(data[11])
	var result:Array[Color]=[]
	for amount:float in DORSAL_PATTERNS[kind-FIRST]:
		result.append(skin.lerp(flash if amount>=0.0 else dark,absf(amount)))
	return result

# Original pigment anchors for the shipped static museum library. Geometry and IDs remain unchanged.
const BAKED_PALETTES := [
	[Color("#74675e"),Color("#302925"),Color("#b9b08b")],
	[Color("#56505a"),Color("#2b2633"),Color("#dd9955")],
	[Color("#627080"),Color("#292743"),Color("#83e2d1")],
	[Color("#736554"),Color("#302a35"),Color("#c78e63")],
	[Color("#617a73"),Color("#262b38"),Color("#d7db88")],
	[Color("#79754f"),Color("#393321"),Color("#fdc387")],
	[Color("#7b5a4c"),Color("#37232a"),Color("#ef8e58")],
	[Color("#846780"),Color("#352943"),Color("#e8a2ff")],
	[Color("#687b91"),Color("#343956"),Color("#c2e9ff")],
	[Color("#4e7681"),Color("#29314b"),Color("#8ee4e3")],
	[Color("#7b5c65"),Color("#402b3f"),Color("#ffc3a1")],
	[Color("#796596"),Color("#363056"),Color("#cdb3fa")],
	[Color("#616983"),Color("#303446"),Color("#a1cbf4")],
	[Color("#684e66"),Color("#352239"),Color("#fa958e")],
	[Color("#516c79"),Color("#243442"),Color("#9effd5")],
	[Color("#706a92"),Color("#383045"),Color("#d0b9ff")],
	[Color("#76537b"),Color("#402844"),Color("#f0a9b4")],
]

static func remap_baked_color(kind: int,pigment: Color) -> Color:
	var index := kind-FIRST
	if index<0 or index>=BAKED_PALETTES.size():
		return pigment
	var previous: Array = BAKED_PALETTES[index]
	var row := info(kind)
	var change := Vector3.ZERO
	var total := 0.0
	var source := Vector3(pigment.r,pigment.g,pigment.b)
	for channel in 3:
		var from: Color = previous[channel]
		var to := Color(row[9+channel])
		var old_rgb := Vector3(from.r,from.g,from.b)
		var weight := 1.0/(.025+source.distance_squared_to(old_rgb))
		change+=(Vector3(to.r,to.g,to.b)-old_rgb)*weight
		total+=weight
	var remapped := (source+change/total).clamp(Vector3.ZERO,Vector3.ONE)
	return Color(remapped.x,remapped.y,remapped.z,pigment.a)

# Separate authored idle profiles: frequency, pitch, sway and breathing.
const IDLE_PROFILES := [
	[.71,.019,.012,.013], [.49,.012,.008,.012], [1.24,.041,.030,.023],
	[.76,.034,.017,.021], [.53,.018,.045,.014], [1.07,.016,.025,.012],
	[.43,.046,.012,.018], [1.16,.032,.020,.025], [.64,.056,.017,.015],
	[.42,.019,.013,.012], [1.38,.024,.034,.027], [.86,.038,.021,.017],
	[.54,.021,.018,.024], [1.12,.034,.025,.018], [.69,.017,.041,.031],
	[.36,.013,.008,.010], [.88,.025,.040,.019], [1.28,.028,.016,.022],
	[.47,.043,.010,.016], [.63,.022,.034,.029],
]
static func idle_profile(kind: int) -> Array:
	return IDLE_PROFILES[clampi(kind,0,IDLE_PROFILES.size()-1)]

# Art-directed locomotion profiles: stride reach, foot lift, support duty,
# wing/limb cadence, roll amplitude, body bob, and trailing limb phase.
# First three retain their original motion. Each newer species has a
# separate profile; these values affect visual poses only.
const MOTION_PROFILES := [
	[1.,1.,.64,1.,1.,1.,.56], [1.,1.,.64,1.,1.,1.,.56], [1.,1.,.64,1.,1.,1.,.56],
	[1.12,.84,.72,.85,.78,.83,.59], # silt strider
	[.95,.96,.64,.76,1.18,.82,.76], # ash roller
	[.87,.82,.68,1.31,.72,.77,.43], # glintweaver
	[1.08,.71,.74,.80,.74,.75,.64], # sail crest
	[.93,1.15,.56,1.14,1.05,1.19,.45], # mire skipper
	[1.09,1.04,.69,.94,.86,.89,.68], # crown mantis
	[.83,.78,.76,1.11,1.18,.91,.39], # rust dredger
	[1.,1.,.64,1.34,.68,.89,.68], # lantern moth
	[1.,1.,.64,1.13,.83,.75,.47], # frost finch
	[1.,1.,.64,.72,.61,.85,.91], # tide manta
	[1.,1.,.64,1.19,1.14,.91,.48], # cinder kestrel
	[1.,1.,.64,.83,.64,1.24,.79], # vesper jelly
	[.78,.68,.77,.72,.73,.71,.81], # shard tortoise
	[1.,1.,.64,1.16,.94,.83,.47], # needle wyrm
	[1.13,1.08,.58,1.19,.94,1.11,.45], # veil runner
	[1.04,.92,.71,.83,.88,.88,.62], # ridge antler
	[1.,1.,.64,.94,1.09,1.14,.86], # orchid siphon
]
static func motion_profile(kind: int) -> Array:
	return MOTION_PROFILES[clampi(kind,0,MOTION_PROFILES.size()-1)]

# Authored surface character: pore frequency, longitudinal grain stretch,
# base roughness, and fine pigment contrast. These are visual only.
const SKIN_PROFILES := [
	Vector4(46.,1.25,.76,.105), # Emberback: pebbled hide
	Vector4(57.,.82,.69,.075), # Glasshorn: smoother hide
	Vector4(63.,1.85,.62,.060), # Lumawing: fine membrane
	Vector4(41.,1.46,.74,.090), # Silt strider
	Vector4(32.,.74,.86,.125), # Ash roller
	Vector4(68.,1.22,.57,.080), # Glintweaver
	Vector4(39.,1.60,.77,.095), # Sail crest
	Vector4(55.,.92,.64,.070), # Mire skipper
	Vector4(62.,1.36,.67,.100), # Crown mantis
	Vector4(29.,.80,.83,.140), # Rust dredger
	Vector4(76.,2.15,.79,.055), # Lantern moth
	Vector4(72.,2.45,.73,.065), # Frost finch
	Vector4(53.,1.70,.59,.060), # Tide manta
	Vector4(66.,2.20,.75,.085), # Cinder kestrel
	Vector4(81.,.85,.51,.045), # Vesper jelly
	Vector4(34.,.66,.88,.135), # Shard tortoise
	Vector4(44.,1.95,.72,.115), # Needle wyrm
	Vector4(59.,1.53,.68,.080), # Veil runner
	Vector4(37.,1.18,.82,.120), # Ridge antler
	Vector4(71.,1.10,.58,.055), # Orchid siphon
]
static func skin_profile(kind: int) -> Vector4:
	return SKIN_PROFILES[clampi(kind,0,SKIN_PROFILES.size()-1)]

# Regional pools overlap only where the creature's adaptation fits both.
const BIOMES := [
	[3,4,5,9,13,16],
	[3,6,7,10,12,19],
	[7,10,11,12,14,19],
	[5,8,9,13,15,18],
	[4,8,9,13,16,17],
	[5,6,12,14,15,18,19],
]
static func info(kind: int) -> Array:
	return ROWS[kind-FIRST]

static func flight(gait: int) -> bool:
	return gait==Gait.GLIDE or gait==Gait.HOVER
