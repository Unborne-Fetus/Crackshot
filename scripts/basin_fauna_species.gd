extends RefCounted
## New Basin species. Each entry is a complete morphology, habitat and
## temperament, not a material variant of one of the original three.
# [name, disposition, gait, body width, back height, length, appendage span,
#  health, max speed, dorsal skin, tissue, accent]
enum Gait { GRAZE, SCUTTLE, BOUND, STALK, GLIDE, HOVER, UNDULATE }
enum Disposition { TERRITORIAL, DEFENSIVE, PASSIVE }
const FIRST := 3
const ROWS := [
	["SILT STRIDER",1,Gait.STALK,.28,1.24,1.42,.91,62.0,4.20,"#74675e","#302925","#b9b08b"],
	["ASH ROLLER",0,Gait.UNDULATE,.53,.61,1.76,.65,92.0,4.45,"#56505a","#2b2633","#dd9955"],
	["GLINTWEAVER",1,Gait.SCUTTLE,.31,.66,1.23,1.25,49.0,5.62,"#627080","#292743","#83e2d1"],
	["SAIL CREST",1,Gait.GRAZE,.57,.81,2.10,.75,125.0,3.40,"#736554","#302a35","#c78e63"],
	["MIRE SKIPPER",2,Gait.BOUND,.35,.54,1.02,.58,39.0,5.80,"#617a73","#262b38","#d7db88"],
	["CROWN MANTIS",0,Gait.STALK,.33,1.38,1.33,.71,102.0,5.05,"#79754f","#393321","#fdc387"],
	["RUST DREDGER",0,Gait.SCUTTLE,.67,.62,1.48,.99,157.0,3.55,"#7b5a4c","#37232a","#ef8e58"],
	["LANTERN MOTH",2,Gait.HOVER,.19,.67,.79,1.46,28.0,4.65,"#846780","#352943","#e8a2ff"],
	["FROST FINCH",2,Gait.GLIDE,.23,.81,1.12,1.54,34.0,6.40,"#687b91","#343956","#c2e9ff"],
	["TIDE MANTA",2,Gait.GLIDE,.34,.56,1.56,1.71,56.0,4.70,"#4e7681","#29314b","#8ee4e3"],
	["CINDER KESTREL",1,Gait.GLIDE,.21,.92,1.03,1.35,51.0,6.65,"#7b5c65","#402b3f","#ffc3a1"],
	["VESPER JELLY",2,Gait.HOVER,.38,.63,.73,.82,23.0,3.40,"#796596","#363056","#cdb3fa"],
	["SHARD TORTOISE",1,Gait.GRAZE,.63,.72,1.38,.83,147.0,2.70,"#616983","#303446","#a1cbf4"],
	["NEEDLE WYRM",0,Gait.UNDULATE,.30,.44,2.47,.83,83.0,5.12,"#684e66","#352239","#fa958e"],
	["VEIL RUNNER",2,Gait.BOUND,.26,.84,1.36,.61,43.0,6.60,"#516c79","#243442","#9effd5"],
	["RIDGE ANTLER",1,Gait.GRAZE,.47,1.11,1.84,.77,118.0,4.18,"#706a92","#383045","#d0b9ff"],
	["ORCHID SIPHON",2,Gait.HOVER,.30,.86,1.12,1.12,40.0,3.80,"#76537b","#402844","#f0a9b4"],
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
