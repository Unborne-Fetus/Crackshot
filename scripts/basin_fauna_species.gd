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
