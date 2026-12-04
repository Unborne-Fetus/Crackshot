extends RefCounted
## Pose sheets: left and right hand offsets from rest, then Euler rotations.
## Each row is an authored contact sequence, not mirrored variations.
const NAMES := ["Piston Uppercut","Hammer Lock","Scissor Block","Shoulder Check",
	"Rail Shove","Windmill Hook","Rising Wedge","Crossbody Snap"]

const ZERO := Vector3.ZERO
# Four key poses: anticipation, strike, follow-through, release. Each move
# stands on its own silhouette, and some use the weapon stock instead of fists.
const SHEETS := [
	# Low chamber followed by a vertical lift.
	[[Vector3(.12,.39,-.08),Vector3(-.15,.08,-.12),Vector3(-.15,0,-.40),Vector3(.84,.04,.31)],
	 [Vector3(-.11,.27,-.16),Vector3(-.44,.82,-.62),Vector3(-.41,0,-.61),Vector3(-.46,.11,.10)],
	 [Vector3(-.13,.07,-.12),Vector3(-.33,1.01,-.40),Vector3(0,0,-.23),Vector3(-.77,.14,.13)]],
	# Right arm pins high; left rotates down into an armored forearm strike.
	[[Vector3(.19,.84,-.05),Vector3(-.32,.64,-.31),Vector3(-1.16,.26,-.72),Vector3(-.62,-.64,.69)],
	 [Vector3(.46,.45,-.57),Vector3(-.54,.64,-.55),Vector3(1.03,-.13,-.58),Vector3(-.90,-.85,.91)],
	 [Vector3(.37,.22,-.43),Vector3(-.45,.40,-.44),Vector3(1.54,.07,-.41),Vector3(-.56,-.68,.72)]],
	# Build a crossed two-arm barrier, then peel it open with a diagonal thrust.
	[[Vector3(.58,.70,-.16),Vector3(-.58,.32,-.23),Vector3(-.42,.75,1.02),Vector3(.21,-.45,-1.23)],
	 [Vector3(.23,.54,-.64),Vector3(.16,.53,-.44),Vector3(-.18,-.69,-.36),Vector3(-.47,-.76,.78)],
	 [Vector3(-.11,.74,-.31),Vector3(.43,.30,-.17),Vector3(-.43,-.91,-.67),Vector3(.47,-1.20,1.18)]],
	# Both hands move aside; the armored shoulder and camera lead the slam.
	[[Vector3(-.23,.55,-.22),Vector3(-.25,.67,.06),Vector3(-.29,.55,-.74),Vector3(-.91,-.56,-.40)],
	 [Vector3(-.21,.30,-.25),Vector3(-.56,.58,-.33),Vector3(.53,.62,-.52),Vector3(1.33,1.70,-.25)],
	 [Vector3(-.24,.19,-.23),Vector3(-.63,.30,-.25),Vector3(.25,.42,-.41),Vector3(1.58,1.83,-.65)]],
	# Move the existing weapon lengthwise like a bar, rather than sweeping sideways.
	[[ZERO,Vector3(.02,-.04,.12),ZERO,Vector3(.26,.04,1.38)],
	 [ZERO,Vector3(-.13,.16,-.48),ZERO,Vector3(-.10,.06,1.55)],
	 [ZERO,Vector3(-.10,.13,-.53),ZERO,Vector3(-.23,.04,1.69)]],
	# Circle high and out, then bring the right glove across with the opposite roll.
	[[Vector3(.23,.42,-.14),Vector3(.32,1.03,-.03),Vector3(-.51,.18,-.17),Vector3(-.60,-1.28,.95)],
	 [Vector3(.05,.39,-.50),Vector3(-.83,.68,-.48),Vector3(-.32,.21,-.72),Vector3(.22,1.98,-.54)],
	 [Vector3(-.07,.19,-.34),Vector3(-1.11,.36,-.36),Vector3(.47,.23,-.41),Vector3(.66,2.36,-.70)]],
	# Start tucked on both sides and drive both forearms up into a V.
	[[Vector3(.21,.08,-.10),Vector3(-.22,.03,-.11),Vector3(1.20,.55,.58),Vector3(1.20,-.55,-.58)],
	 [Vector3(.34,.68,-.57),Vector3(-.37,.70,-.60),Vector3(-.72,.40,.67),Vector3(-.74,-.44,-.71)],
	 [Vector3(.26,.91,-.52),Vector3(-.23,.95,-.57),Vector3(-1.36,.22,.63),Vector3(-1.36,-.26,-.66)]],
	# Right arm feints down and braces; left glove follows straight from across body.
	[[Vector3(.79,.37,-.19),Vector3(-.13,.06,-.58),Vector3(.22,1.18,.90),Vector3(1.00,-.13,.45)],
	 [Vector3(.26,.61,-.66),Vector3(.20,.40,-.25),Vector3(-.11,.31,-.47),Vector3(.51,-.87,.29)],
	 [Vector3(-.07,.53,-.65),Vector3(.29,.32,-.11),Vector3(.10,-.28,-.62),Vector3(.30,-.94,.34)]],
]
const CAMERA := [
	[Vector3(-.08,-.10,.023),Vector3(.04,.08,.05),Vector3(.17,.02,.04)],
	[Vector3(.03,.025,.068),Vector3(-.04,-.058,.038),Vector3(-.17,.07,.09)],
	[Vector3(-.06,.01,.024),Vector3(.055,.01,-.049),Vector3(.037,-.16,.09)],
	[Vector3(.17,-.074,.021),Vector3(-.12,.034,-.21),Vector3(.24,.16,-.14)],
	[Vector3(.01,-.06,.072),Vector3(0,.035,-.11),Vector3(-.13,.012,.04)],
	[Vector3(.079,.055,.055),Vector3(-.07,-.01,-.072),Vector3(.10,.20,.14)],
	[Vector3(.01,-.106,.019),Vector3(.01,.093,-.072),Vector3(-.19,0,0)],
	[Vector3(-.075,-.008,.026),Vector3(.11,.03,-.056),Vector3(.06,-.20,-.11)],
]

static func _key(a: Vector3,b: Vector3,c: Vector3,t: float,i: int) -> Vector3:
	var prep := 0.27 + 0.028*float(i%4)
	var follow := 0.69 + 0.026*float(i%3)
	return (Vector3.ZERO.lerp(a,smoothstep(.035,prep,t))
		.lerp(b,smoothstep(prep,.567,t)).lerp(c,smoothstep(.567,follow,t))
		.lerp(Vector3.ZERO,smoothstep(follow,1.0,t)))

static func track(style: int, channel: int, t: float) -> Vector3:
	var sheet: Array = SHEETS[style]
	return _key(sheet[0][channel],sheet[1][channel],sheet[2][channel],t,style)
