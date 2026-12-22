extends SkeletonModifier3D
## Pose offsets layered after the marshal's imported idle and aim clips.
## The restored skeleton pose is never integrated from the previous frame.
enum Pose { PORTRAIT, READY, DRAW, DOWN, SALUTE }
var action := Pose.PORTRAIT
var age := 0.
var phase := 0.
var stride := 0.
var angle := 0.
var recoil := 0.
var clang := 0.
var follow := 0.
var swing := 0.
var bones := {}

func start(pose: Pose) -> void:
	action = pose
	age = 0.
	if pose==Pose.PORTRAIT:
		recoil = 0.
		clang = 0.
		angle = 0.
		stride = 0.
		phase = 0.
		swing = 0.
		follow = 0.

func _physics_process(delta: float) -> void:
	age += delta
	recoil = maxf(0.,recoil-delta*4.8)
	clang = maxf(0.,clang-delta*4.)
	angle = move_toward(angle,stride,delta*10.)
	follow = lerpf(follow,angle,1.-exp(-delta*6.))
	swing = lerpf(swing,follow,1.-exp(-delta*5.))

func _pose(rig: Skeleton3D, bone: String, x: float, y: float, z: float) -> void:
	if not bones.has(bone):
		bones[bone] = rig.find_bone(bone)
	var idx: int = bones[bone]
	var q := Quaternion.from_euler(Vector3(x,y,z))
	rig.set_bone_pose_rotation(idx,q*rig.get_bone_pose_rotation(idx))

func _process_modification() -> void:
	var rig := get_skeleton()
	var breath := sin(age*3.4)
	var reach := smoothstep(.04,.29,age)
	var hit := sin(PI*pow(clang,1.65))
	var snap := sin(PI*pow(recoil,1.75))
	var pulse := sin(age*2.3)
	var tilt := angle*.082
	var flutter := .048*sin(age*5.3)+.026*sin(age*8.1)
	var roll := (angle-swing)*.19
	_pose(rig,"cloth_front",flutter*.43+absf(follow)*.09,roll,.045*pulse)
	_pose(rig,"cloth_back",-.11-flutter-.19*absf(angle),-roll,-.08*follow)
	match action:
		Pose.PORTRAIT:
			# Look across the street and tip the brim on the idle loop.
			var loop := fposmod(age,9.)
			var tip := smoothstep(1.6,2.25,loop)*(1.-smoothstep(2.69,3.35,loop))
			var glance := smoothstep(4.,5.,loop)*(1.-smoothstep(6.1,7.,loop))
			_pose(rig,"chest",breath*.017,glance*.1,pulse*.023)
			_pose(rig,"head",-.13*tip+.025*breath,-.26*glance+.05*pulse,-.08*tip)
			_pose(rig,"upper_arm.L",.74*tip,-.15*tip,.33*tip)
			_pose(rig,"forearm.L",1.94*tip,.33*tip,-.43*tip)
			_pose(rig,"hand.L",-.63*tip,0.,tip*.54)
			_pose(rig,"forearm.R",.09+.08*breath,0.,-.06)
		Pose.READY:
			# Flinch toward the belt, flex the wrist and shift weight.
			var fidget := pow(maxf(.0,sin(age*4.1-.92)),4.)
			_pose(rig,"chest",-.07+.019*breath,.074*pulse,.035*pulse+tilt)
			_pose(rig,"head",.05+.065*fidget,-.07*pulse,-.024*pulse)
			_pose(rig,"upper_arm.R",-.21-.14*fidget,0.,-.19-.09*fidget)
			_pose(rig,"forearm.R",.37+.23*fidget,0.,.33)
			_pose(rig,"hand.R",-.14*fidget,.24*breath,.19)
			_pose(rig,"upper_arm.L",.13+.055*pulse,0.,.16)
			_pose(rig,"forearm.L",.15+.12*breath,0.,-.08)
		Pose.DRAW:
			var sweep := sin(reach*PI)
			_pose(rig,"chest",.061*snap+.134*hit,-.11*sweep,tilt)
			_pose(rig,"head",.085*hit-.06*sweep,0.,-tilt*.8)
			_pose(rig,"upper_arm.R",.63*reach-.19*sweep+.21*snap,.08,.05-.24*sweep)
			_pose(rig,"forearm.R",.42*sweep-.11*reach+.26*snap,0.,.09)
			_pose(rig,"hand.R",-.21*sweep+.23*snap,.08*sweep,0.)
			_pose(rig,"upper_arm.L",-.42*reach,.12,.16+.22*absf(angle))
			_pose(rig,"forearm.L",.05*breath+.19*sweep,0.,-.16)
		Pose.SALUTE:
			var lower := smoothstep(.18,.76,age)
			_pose(rig,"upper_arm.R",.64-.93*lower,0.,-.24*lower)
			_pose(rig,"forearm.R",.42*lower,0.,.15)
			_pose(rig,"head",-.14*lower,0.,.08*lower)
		Pose.DOWN:
			var drop := smoothstep(.0,.5,age)
			var stagger := sin(drop*PI)
			_pose(rig,"chest",.21*stagger,.16*drop,.05*drop)
			_pose(rig,"head",.26*stagger,.32*drop,-.21*drop)
			_pose(rig,"upper_arm.R",.55-1.04*drop,.17,-.8*drop)
			_pose(rig,"upper_arm.L",-.56*drop,-.23,1.12*drop)
			_pose(rig,"forearm.L",.33*stagger,0.,-.26*drop)
			_pose(rig,"forearm.R",.58*stagger,0.,.18*drop)
			_pose(rig,"thigh.L",.6*drop,0.,.14*drop)
			_pose(rig,"shin.L",-1.13*drop,0.,0.)
			_pose(rig,"thigh.R",.23*drop,0.,-.23*drop)
			_pose(rig,"shin.R",-.36*drop,0.,0.)
			return
	for leg in [".L",".R"]:
		var side := 1. if leg==".L" else -1.
		var cycle := phase+(PI if side>0. else 0.)
		var lift := maxf(0.,sin(cycle))
		var sway := .35*cos(cycle)*angle
		var bend := .47*lift*absf(angle)
		_pose(rig,"thigh"+leg,bend,0.,sway+side*.1)
		_pose(rig,"shin"+leg,-1.94*bend,0.,0.)
		_pose(rig,"foot"+leg,.94*bend,0.,-sway-side*.1)
