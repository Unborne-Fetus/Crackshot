extends RefCounted
## Twenty-four shared plant silhouettes: six canopy species and eighteen
## distinct understories. Each vegetation surface carries its own color.
const LARGE_NAMES := ["Amber Veilwoods","Iris Fans","Brine Chimneys","Ribbonwood Groves","Cinder Censers","Moonspindle Orchards"]
const GROUND_NAMES := ["Citrine Bladegrass","Prism Sedge","Tide Reeds","Wine Fronds","Ember Scrub","Ghost Lamps",
	"Brass Lantern Fern","Amethyst Bell Moss","Brinewheel Coral","Velvet Ribbon Orchid","Copper Cup Succulent","Frostglass Starwort",
	"Sunspoke Thistle","Silver Veil Vine","Sapphire Fan Sponge","Ruby Helix Bloom","Ochre Scale Agave","Glacier Bell Cluster"]
const ORIGINAL_GROUND_COUNT := 6
const SECONDARY_GROUND_COUNT := 12
const DisplayScale := preload("res://scripts/workshop_display_scale.gd")
const EXTRA_DISPLAY_REVISION := 363
static var _extra_display_cache: Dictionary[int,ArrayMesh] = {}
# Weathered alien ecosystems: straw brass, lavender-grey iris, blue
# brineweed, muted iron-red cloth, oxidized copper, chalk-blue spindle.
# Keep pigment and exterior light separate so plants are not all neon paint.
const BARK := [Color("#4d483c"),Color("#53505c"),Color("#344d56"),Color("#4b3e3d"),Color("#614537"),Color("#3f4352")]
const STEM := [Color("#88714d"),Color("#827b92"),Color("#567a82"),Color("#77595b"),Color("#9b6849"),Color("#585c78")]
const LEAF := [Color("#af9560"),Color("#9388a8"),Color("#72a5af"),Color("#a0746e"),Color("#b87f57"),Color("#7f87a6")]
const TIP := [Color("#d8c398"),Color("#c3b4ce"),Color("#a6cbd1"),Color("#c49a86"),Color("#d3a375"),Color("#aeb9d0")]
const WEATHER := [Color("#ead5b0"),Color("#c5bdcc"),Color("#b6d0d9"),Color("#d7b5a8"),Color("#e0bc98"),Color("#bcc9dd")]
const DRY_CAST := [Color("#fff1d4"),Color("#f8e6ce"),Color("#eef1ef"),Color("#ffe4d1"),Color("#ffe9ce"),Color("#eee3d8")]
const WET_CAST := [Color("#c2c8ba"),Color("#afc5fa"),Color("#b6d1f2"),Color("#c0c1cf"),Color("#eee2b5"),Color("#bae0f9")]
const ACCENT_CAST := [Color("#c2e6a2"),Color("#f4c3df"),Color("#9af0d1"),Color("#f7b7b4"),Color("#f3d9a2"),Color("#b5d9ff")]
# Minority mature plants introduce contrasting pigment without replacing
# the six habitat identities or changing the deterministic placement roll.
const MATURE_CAST := [Color("#a6b67b"),Color("#9b86b0"),Color("#78a7a2"),Color("#b07e91"),Color("#a8a075"),Color("#8798c2")]
# A second family of mineral stains makes neighboring foliage read as
# separate individuals, not one hue. These remain multiplicative colors.
const MINERAL_CAST := [Color("#9faed8"),Color("#d9c99a"),Color("#dfb096"),Color("#a1c3b3"),Color("#95bbd3"),Color("#d4b39f")]
const HEIGHTS := [Vector2(11,20),Vector2(6,13),Vector2(6.5,14),Vector2(13,23),Vector2(5,11),Vector2(8,18)]
const WIDTH_RATIO := [Vector2(.50,.80),Vector2(.56,.81),Vector2(.31,.57),Vector2(.56,.91),Vector2(.55,.90),Vector2(.41,.69)]

# Each of the eighteen existing ground species gains its own mature
# proportion. Keep the largest horizontal growth below twenty percent
# and retain a mixture of younger and mature stands in each biome.
const MATURE_UNDERSTORY_SCALES: Array[Vector2] = [
	Vector2(1.12,1.38), Vector2(1.14,1.42), Vector2(1.10,1.48),
	Vector2(1.16,1.34), Vector2(1.18,1.27), Vector2(1.11,1.45),
	Vector2(1.17,1.36), Vector2(1.19,1.28), Vector2(1.16,1.32),
	Vector2(1.12,1.43), Vector2(1.19,1.31), Vector2(1.15,1.37),
	Vector2(1.13,1.49), Vector2(1.18,1.33), Vector2(1.17,1.29),
	Vector2(1.12,1.47), Vector2(1.19,1.35), Vector2(1.14,1.39),
]

static func mature_understory_scale(kind: int, selector: int, remote_dry: bool) -> Vector2:
	if not remote_dry or posmod(selector,5)>=2:
		return Vector2.ONE
	return MATURE_UNDERSTORY_SCALES[kind]

var trunks: Array[PackedVector3Array] = []

static func canopy_tint(biome: int, roll: float) -> Color:
	# Mature, dusty, waxy and fresh individuals share the same silhouette.
	# Tint remains multiplicative and never modifies the wind-mask alpha.
	var cast: Color = DRY_CAST[biome].lerp(WET_CAST[biome],smoothstep(.22,.78,roll))
	cast=cast.lerp(MATURE_CAST[biome],1.0-smoothstep(.04,.22,roll))
	cast=cast.lerp(ACCENT_CAST[biome],smoothstep(.78,.98,roll))
	# Mineral-stained canopy stands introduce a fifth pigment family.
	# Reuse the existing roll and keep the four established endpoint casts.
	var mineral_band := smoothstep(.30,.43,roll)*(1.0-smoothstep(.46,.59,roll))
	cast=cast.lerp(MINERAL_CAST[biome],mineral_band*.65)
	return Color.WHITE.lerp(cast,.74)

static func ground_tint(biome: int, roll: float) -> Color:
	# One random draw per original placement preserves the existing solid
	# vegetation and geological seed. Alternate mature, dusty, waxy and
	# fresh foliage using the same roll and the same instance buffers.
	var tint: Color = DRY_CAST[biome].lerp(WET_CAST[biome],smoothstep(.25,.58,roll))
	tint=tint.lerp(MATURE_CAST[biome],1.0-smoothstep(.04,.24,roll))
	tint=tint.lerp(ACCENT_CAST[biome],smoothstep(.58,.94,roll))
	var mineral_band := smoothstep(.29,.42,roll)*(1.0-smoothstep(.48,.59,roll))
	tint=tint.lerp(MINERAL_CAST[biome],mineral_band*.86)
	return Color.WHITE.lerp(tint,.94)

func canopy(kind: int, material: Material, field_detail := false) -> Mesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var proxy := SurfaceTool.new()
	proxy.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := Vector3(0,0.52,0)
	match kind:
		0: # Veilwoods: a tilted open candelabra with split, drooping vanes.
			_trunk(mesh,proxy,Vector3(0.03,0.31,0.02),Vector3(-0.10,0.68,0),0.095,kind)
			for i in 5:
				# Branch heights and sweeps differ. From above this isn't a
				# wheel of flat kite-shaped blades radiating out from a hub.
				var d := _radial(i,5,.14+.12*sin(i*2.4))
				var socket := Vector3(-.078,.545+float(i%3)*.071,0)
				var reach: float = [.30,.43,.29,.39,.24][i]
				var rise: float = [.11,.27,.18,.31,.27][i]
				var crown := socket+d*reach+Vector3.UP*rise
				var hinge := socket.lerp(crown,.50)+Vector3.UP*.036
				_branch_tip(mesh,socket,hinge,crown+d*.088+Vector3.DOWN*.025,.042,.025,kind,false,field_detail)
				var side := d.cross(Vector3.UP)
				var lit: Color = LEAF[kind].lerp(TIP[kind],.31+.12*float(i%3))
				_crown_blade(mesh,hinge,crown+d*(.17+.037*(i%2))+Vector3.DOWN*.04,
					side,.108,LEAF[kind],lit,.079,.26 if i%2==0 else -.23)
				for j in 2:
					var root := hinge.lerp(crown,.55+.36*j)
					var end := root+d*(.108+.026*j)+side*(.052 if j==0 else -.033)+Vector3.DOWN*(.182-.037*j)
					_crown_blade(mesh,root,end,side,.036 if j==0 else .051,STEM[kind],lit,.045,(-.3 if j==0 else .22),3)
		1: # Iris fans: unequal upright sails with outer petals unrolling.
			_trunk(mesh,proxy,Vector3(0.07,0.24,0.02),Vector3(0.07,0.49,-0.02),0.10,kind)
			for i in 7:
				var d := _radial(i,7,.46+.15*sin(i*3.1))
				var pivot := Vector3(.06,.39+float(i%2)*.039,-.02)
				var outer: float = [1.0,.68,1.0,.71,.87,.65,.92][i]
				var side := d.cross(Vector3.UP)
				var tip := pivot+d*outer*(.27+.023*(i%3))+Vector3.UP*(.42+.089*(1.0-outer))+side*.054*sin(i*1.7)
				_crown_blade(mesh,pivot,tip,side,.115+.022*float(i%3),STEM[kind],TIP[kind],.128+.022*float(i%3),.27*sin(i*2.4))
				if i in [0,2,4,6]:
					var lip := pivot
					_crown_blade(mesh,lip,lip+d*.295+Vector3.UP*(.335+.065*sin(i)),side,
						.084,LEAF[kind],TIP[kind],.084,-.38*cos(i),4)
		2: # Brine chimneys: bent filter pipes and one torn, ribbed tidal crown.
			_trunk(mesh,proxy,Vector3(-.04,.34,.04),Vector3(.01,.73,.03),.13,kind)
			for i in 5:
				var d := _radial(i,5,.20+.14*sin(i*2.3))
				var side := d.cross(Vector3.UP)
				var a := d*.061+Vector3.UP*(.09+.065*(i%2))
				var top := d*float([.27,.34,.31,.35,.29][i])+Vector3.UP*float([.55,.68,.61,.51,.73][i])
				var elbow := a.lerp(top,.48)-side*.049
				var axis := (Vector3.UP+d*.68+side*.20).normalized()
				_filter_stalk(mesh,a,elbow,top,axis,i*.79)
				_filter_crown(mesh,top,axis,.047,.128+.022*(i%3),.19+.035*(i%2),i*.79,false)
			_filter_crown(mesh,Vector3(.01,.70,.03),Vector3(-.42,1.0,.21).normalized(),
				.108,.312,.24,.3,true)
		3: # Ribbonwoods: layered banners on curved branchlets, with an open trunk.
			_trunk(mesh,proxy,Vector3(-.02,.35,.03),Vector3(.08,.82,.03),.075,kind)
			for i in 5:
				var d := _radial(i,5,.37+.13*sin(i*2.2))
				var lean := d.cross(Vector3.UP)
				var joint := trunk+Vector3.UP*(-.065+float(i%3)*.140)
				var bend := joint+d*(.16+.033*float(i%2))+Vector3.UP*(.105+float(i%3)*.054)
				var tip := bend+d*(.167+.068*float(i%2))+lean*(.034+.052*float(i%3))+Vector3.UP*.064
				_branch_tip(mesh,joint,bend,tip+d*.049+lean*.026,.036,.022,kind,false,field_detail)
				_crown_blade(mesh,bend,tip+d*.092+Vector3.DOWN*(.21+.046*float(i%3)),lean,
					.114,STEM[kind],TIP[kind],.090,.47-.18*float(i%3))
				var twig := bend+d*.047-lean*.116
				var twig_axis := (twig-bend).normalized()
				_branch_tip(mesh,bend,bend.lerp(twig,.57),twig+twig_axis*.032,.016,.010,kind,true,field_detail)
				_crown_blade(mesh,twig,twig+d*.115-lean*.094+Vector3.DOWN*(.30+.034*float(i%2)),lean,
					.074,LEAF[kind],TIP[kind],.086,-.30+.20*float(i%3),4)

		4: # Folded heat-wax skirts around three open ceramic seed cups.
			_trunk(mesh,proxy,Vector3(0,.27,0),Vector3(.04,.53,0),.090,kind)
			for i in 4:
				var d := _radial(i,4,.21+.14*sin(float(i)*2.8))
				var origin := d*.038+Vector3.UP*(.075+.035*float(i%2))
				var tip := d*(.38+.035*float(i%2))+Vector3.UP*(.29+.045*float(i%3))
				_crown_blade(mesh,origin,tip,d.cross(Vector3.UP),.105+.018*float(i%2),
					BARK[kind],LEAF[kind],.12,.27*sin(float(i)*2.1),4)
			for j in 3:
				var d := _radial(j,3,.44)
				var socket := Vector3(.026,.46,.01)+d*.035
				var elbow := d*.14+Vector3.UP*(.56+.065*j)
				var neck := d*(.19+.016*j)+Vector3.UP*(.65+.08*j)
				var axis := (Vector3.UP+d*.44).normalized()
				_tube(mesh,socket,elbow,.044,.031,BARK[kind],STEM[kind],6)
				_tube(mesh,elbow,neck,.031,.035,STEM[kind],LEAF[kind],6)
				_censer_cup(mesh,neck,axis,.078+.012*j)
		5: # Moonspindles carry pendulous, open seed cages like hanging astrolabes.
			_trunk(mesh,proxy,Vector3(.08,.30,.04),Vector3(-.07,.77,.03),.078,kind)
			for i in 5:
				var d := _radial(i,5,.33+.14*sin(i*3.9))
				var side := d.cross(Vector3.UP)
				var y: float = [.36,.60,.49,.69,.43][i]
				var joint := Vector3(lerpf(.07,-.04,(y-.30)/.47),y,.035)
				var elbow := joint+d*(.15+.031*(i%2))+Vector3.UP*.14
				var tip := elbow+d*(.14+.05*float(i%3))+Vector3.UP*.055+side*(.04*sin(i*2.7))
				_spindle_arm(mesh,joint,elbow,tip)
				var length: float = [.30,.33,.23,.34,.27][i]
				_seed_cage(mesh,tip,tip+Vector3.DOWN*length+d*.044,
					.109+.018*float(i%3),side,true)
			_seed_cage(mesh,Vector3(-.074,.76,.031),Vector3(-.132,1.02,.028),.135,
				Vector3(.72,0,.69),false)
	var coarse_vertices := 0
	if field_detail:
		coarse_vertices = (mesh.commit_to_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		_grove_structure(mesh,kind)
	var fixture := proxy.commit()
	trunks.append(fixture.get_faces())
	return _finish(mesh,material,coarse_vertices,.125)

# Added to the live-wilderness meshes only. Trunk proxies stay identical.
func _grove_structure(mesh: SurfaceTool, kind: int) -> void:
	var bark: Color=BARK[kind]
	var mid: Color=STEM[kind]
	var leaf: Color=LEAF[kind]
	var fresh: Color=TIP[kind]
	var woody := kind in [0,3,5]
	for i in 4:
		var d := _radial(i,4,.25*kind+.12*sin(i*2.6))
		var side := d.cross(Vector3.UP)
		var foot := d*(.15+.095*float(i%3))+Vector3.DOWN*.020
		var knee := d*(.10+.013*float(i%2))+Vector3.UP*(.049+.014*float(i%3))
		var joint := d*.037+Vector3.UP*(.22+.037*float(i%3))
		_branch_tip(mesh,foot,knee,joint,.012,.027,kind,false,true)
		if not woody:
			var tip := knee+d*(.18+.032*float(i%3))+Vector3.UP*(.14+.038*float(i%2))
			_crown_blade(mesh,knee,tip,side,.049,bark,leaf,.044,.27*sin(i+kind),3)
	# Stagger the secondary branches rather than duplicating the primary
	# tier. Narrow blades break up the sail edges without covering gaps.
	for i in (5 if woody else 4):
		var d := _radial(i,5 if woody else 4,.69+kind*.41+.13*sin(i*2.7))
		var side := d.cross(Vector3.UP)
		var y := float([.50,.57,.35,.61,.39,.48][kind])+float(i%3)*.036
		var joint := Vector3(0,y,.02)
		var elbow := joint+d*(.119+.034*float(i%3))+Vector3.UP*.105
		var tip := elbow+d*(.123+.037*float(i%2))+side*.076*sin(i*1.88)+Vector3.UP*.065
		_branch_tip(mesh,joint,elbow,tip,.025 if woody else .016,.016 if woody else .011,kind)
		for k in 2:
			var turn := d.rotated(Vector3.UP,.78 if k==0 else -.45)
			var root := elbow.lerp(tip,.09+.57*k)
			var rise := -.143+.045*float(i%3) if woody else .126+.029*float(i%2)
			var end := root+turn*(.16+.05*float(i%2))+Vector3.UP*rise
			_crown_blade(mesh,root,end,turn.cross(Vector3.UP),.048+.013*k,
				mid,leaf.lerp(fresh,.38+.15*k),.060,.38 if k==0 else -.26,3)

# Growing points are shared with the parent plant. Sparse low leaves let
# tall fronds and flower heads stand out instead of adding more copies.
func _ground_rosette(mesh: SurfaceTool, kind: int, tier: int) -> void:
	var lo: Color=BARK[kind].lerp(STEM[kind],.28)
	var mid: Color=LEAF[kind]
	var hi: Color=TIP[kind]
	var needles := kind in [0,2]
	# A raised basal crown joins the leaves even on an uneven footpath.
	# The visible point of attachment remains above the plant's soil seat.
	var crown_h := .102 if needles else .13+.025*float(tier)
	var crown_r := .046 if needles else .088+.009*float(tier)
	_tube(mesh,Vector3.DOWN*.018,Vector3.UP*crown_h,crown_r,crown_r*.42,lo.darkened(.12),mid.darkened(.19),6)
	for i in (5 if needles else 4):
		var d := _radial(i,5 if needles else 4,.41*tier+.19*kind+.12*sin(i*2.0))
		var hand := d.cross(Vector3.UP)
		var root := d*.023+Vector3.UP*crown_h*.60
		var top := d*(.25+.054*float((i+kind)%3))+Vector3.UP*(.23+.082*float((i+tier)%3))
		var width := .045 if needles else .078+.016*float(tier)
		_blade(mesh,root,top,hand,width,lo,mid.lerp(hi,.31+.10*float(i%3)),.055,.38*sin(i*3.1+tier),3)
		if tier==1 and i<3:
			var fork := root.lerp(top,.52)+Vector3.UP*.024
			_blade(mesh,fork,fork+d*.083+hand*.095+Vector3.UP*.065,d,.032,lo,mid,.027,-.24,2)

func understory(kind: int, material: Material, field_detail := false) -> Mesh:
	if kind>=SECONDARY_GROUND_COUNT:
		return _tertiary_understory(kind-SECONDARY_GROUND_COUNT,material,field_detail)
	if kind>=ORIGINAL_GROUND_COUNT:
		return _secondary_understory(kind-ORIGINAL_GROUND_COUNT,material,field_detail)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (8 if kind==0 or kind==2 else 7):
		var d := _radial(i,8 if kind==0 or kind==2 else 7,float(kind)*.31)
		var side := d.cross(Vector3.UP)
		var root := d*(.044+.012*float(i%3))
		var h := .48 + float((i*3+kind)%7)*.071
		var fan := float([.40,.31,.24,.40,.47,.22][kind])
		var top := root+d*fan+Vector3.UP*h
		match kind:
			0:
				_blade(mesh,root,top,side,.059,STEM[kind],TIP[kind],.073,.37*sin(i*2.2),3)
			1:
				_blade(mesh,root,top,side,.118,BARK[kind],LEAF[kind],.087,.32*sin(i*2.1),3)
				_frond(mesh,top-d*.09-Vector3.UP*.19,top+Vector3.UP*.12,side,.055,LEAF[kind],TIP[kind])
			2:
				_tube(mesh,root,top,.026,.019,STEM[kind],LEAF[kind],5)
				_frond(mesh,root.lerp(top,.63),top+d*.22,side,.043,LEAF[kind],TIP[kind])
				if i%2==0:
					_pod(mesh,top,.040,.098,kind)
			3:
				_blade(mesh,root,top+Vector3.UP*.13,side,.115,STEM[kind],TIP[kind],.092,.42*sin(i*2.5),3)
				_frond(mesh,top+Vector3.UP*.13,top+d*.20-Vector3.UP*.16,side,.091,LEAF[kind],TIP[kind])
			4:
				_blade(mesh,root,top,side,.14,BARK[kind],TIP[kind],.088,.32*sin(i*2.0),3)
			5:
				_tube(mesh,root,top,.019,.012,BARK[kind],LEAF[kind],5)
				if i%2==0:
					_pod(mesh,top+d*.016-Vector3.UP*.025,.083,.099,kind)
	var coarse_vertices := 0
	if field_detail:
		coarse_vertices = (mesh.commit_to_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		_ground_rosette(mesh,kind,0)
	return _finish(mesh,material,coarse_vertices,.075)

# Six companion species with distinct silhouettes, one mesh each.
func _secondary_understory(kind: int, material: Material, field_detail := false) -> Mesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo: Color = BARK[kind]
	var mid: Color = STEM[kind]
	var hi: Color = TIP[kind]
	match kind:
		0:
			for i in 5:
				var d := _radial(i,5,.22)
				var side := d.cross(Vector3.UP)
				var elbow := d*.13+Vector3.UP*(.31+.05*(i%3))
				var top := d*.33+Vector3.UP*(.69+.07*(i%2))
				_tube(mesh,Vector3.ZERO,elbow,.023,.015,lo,mid,5)
				_tube(mesh,elbow,top,.015,.009,mid,hi,5)
				for j in 3:
					var at := elbow.lerp(top,.22+.31*j)
					for sign_side: float in [-1.,1.]:
						_blade(mesh,at,at+side*sign_side*(.14-.025*j)+d*.075+Vector3.UP*.035,d,.045,mid,hi,.025,.22,3)
				_pod(mesh,top+Vector3.DOWN*.065,.053,.10,kind)
		1:
			for i in 7:
				var d := _radial(i,7,.37)
				var foot := d*.19
				var top := d*(.26+.025*(i%3))+Vector3.UP*(.27+.075*(i%4))
				_tube(mesh,foot,top,.036,.018,lo,mid,5)
				_censer_cup(mesh,top,(Vector3.UP+d*.47).normalized(),.082)
				_blade(mesh,foot,foot+d*.14+Vector3.UP*.13,d.cross(Vector3.UP),.067,lo,hi,.045,.3,3)
		2:
			for i in 5:
				var d := _radial(i,5,.09)
				var root := d*.06
				var elbow := d*.15+Vector3.UP*.31
				var top := d*.28+Vector3.UP*(.62+.05*(i%3))
				var axis := (Vector3.UP+d*.64).normalized()
				_filter_stalk(mesh,root,elbow,top,axis,float(i)*.8)
				_filter_crown(mesh,top,axis,.036,.092,.15,float(i)*.8,false)
		3:
			for i in 5:
				var d := _radial(i,5,.41)
				var side := d.cross(Vector3.UP)
				var top := d*.15+Vector3.UP*(.72+.075*(i%3))
				var hinge := top*.58
				_tube(mesh,Vector3.ZERO,hinge,.028,.016,lo,mid,5)
				_tube(mesh,hinge,top,.016,.009,mid,hi,5)
				for j in 2:
					var at := hinge.lerp(top,float(j)*.68)
					_blade(mesh,at,at+d*(.34-.09*j)+side*(.07-.14*j)+Vector3.DOWN*.16,side,.075,mid,hi,.082,.55-.32*j,4)
				_pod(mesh,top,.048,.078,kind)
		4:
			for i in 7:
				var d := _radial(i,7,.36)
				_blade(mesh,d*.04,d*(.28+.04*(i%2))+Vector3.UP*(.24+.06*(i%3)),d.cross(Vector3.UP),.125,lo,hi,.09,.22*sin(i),4)
			for i in 3:
				var d := _radial(i,3,.25)
				var top := d*.15+Vector3.UP*(.49+.075*i)
				_tube(mesh,Vector3.ZERO,top,.043,.024,lo,mid,6)
				_censer_cup(mesh,top,(Vector3.UP+d*.32).normalized(),.115)
		5:
			for i in 4:
				var d := _radial(i,4,.28)
				var top := d*.15+Vector3.UP*(.52+.06*(i%3))
				_tube(mesh,d*.025,top,.024,.014,lo,mid,5)
				for j in 5:
					var ray := _radial(j,5,float(i)*.4)
					_blade(mesh,top,top+ray*.145+Vector3.UP*(.095+.025*(j%2)),ray.cross(Vector3.UP),.045,mid,hi,.034,.15,3)
				_pod(mesh,top+Vector3.UP*.045,.041,.09,kind)
	var coarse_vertices := 0
	if field_detail:
		coarse_vertices = (mesh.commit_to_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		_ground_rosette(mesh,kind,1)
	return _finish(mesh,material,coarse_vertices,.075)

# Third independently sculpted species per biome; non-colliding wind-animated meshes.
func _tertiary_understory(kind: int, material: Material, field_detail := false) -> Mesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo: Color = BARK[kind]
	var mid: Color = STEM[kind]
	var hi: Color = TIP[kind]
	match kind:
		0: # Sunspoke: radial spiny crowns on unequal stems.
			for i in 4:
				var d := _radial(i,4,.19)
				var top := d*.16+Vector3.UP*(.52+.085*i)
				_tube(mesh,d*.025,top,.025,.013,lo,mid,5)
				for j in 7:
					var ray := _radial(j,7,.2*i)
					_blade(mesh,top,top+ray*.17+Vector3.UP*(.10+.035*(j%2)),ray.cross(Vector3.UP),.029,mid,hi,.047,.38,3)
				_pod(mesh,top+Vector3.UP*.035,.038,.11,kind)
		1: # Veil vines: hanging ribbons on crooked stems.
			for i in 3:
				var d := _radial(i,3,.38)
				var side := d.cross(Vector3.UP)
				var elbow := d*.09+Vector3.UP*.58
				var tip := d*.37+Vector3.UP*(.62+.08*i)
				_tube(mesh,Vector3.ZERO,elbow,.029,.016,lo,mid,5)
				_tube(mesh,elbow,tip,.016,.008,mid,hi,5)
				for j in 4:
					var at := elbow.lerp(tip,.12+.26*j)
					_blade(mesh,at,at+Vector3.DOWN*(.22+.04*(j%2))+side*(.08-.045*j),d,.052,mid,hi,.074,.56-.2*j,4)
		2: # Sponge: stacked ruffled fans on short stalks.
			for i in 4:
				var d := _radial(i,4,.61)
				var side := d.cross(Vector3.UP)
				var top := d*.17+Vector3.UP*(.37+.09*i)
				_tube(mesh,d*.04,top,.045,.025,lo,mid,6)
				for j in 3:
					var at := top-Vector3.UP*(.09*j)
					_blade(mesh,at,at+d*(.26-.03*j)+Vector3.UP*.16,side,.13-.018*j,mid,hi,.065,.2*sin(j+float(i)),5)
		3: # Helix bloom: ascending spiral of folded petals.
			var top := Vector3(.04,.86,-.02)
			_tube(mesh,Vector3.ZERO,top,.044,.014,lo,mid,6)
			for i in 9:
				var d := _radial(i,5,.55)
				var at := top*(.18+.078*i)
				_blade(mesh,at,at+d*(.29-.013*i)+Vector3.UP*.14,d.cross(Vector3.UP),.091,mid,hi,.066,.48,4)
			_pod(mesh,top,.055,.13,kind)
		4: # Agave: three overlapping tiers of broad blades.
			for tier in 3:
				for i in 6:
					var d := _radial(i,6,.34*tier)
					var at := d*.035+Vector3.UP*(.045*tier)
					_blade(mesh,at,d*(.39-.08*tier)+Vector3.UP*(.13+.14*tier),d.cross(Vector3.UP),.115-.016*tier,lo,hi,.10,.24*sin(i),4)
			_pod(mesh,Vector3.UP*.52,.075,.16,kind)
		5: # Bell cluster: forked stems and drooping seed lanterns.
			for i in 5:
				var d := _radial(i,5,.12)
				var elbow := d*.12+Vector3.UP*(.56+.045*i)
				var tip := d*.24+Vector3.UP*(.69+.05*(i%3))
				_tube(mesh,Vector3.ZERO,elbow,.027,.014,lo,mid,5)
				_tube(mesh,elbow,tip,.014,.009,mid,hi,5)
				_seed_cage(mesh,tip,tip+Vector3.DOWN*.23+d*.04,.08,d.cross(Vector3.UP),true)
				_blade(mesh,elbow*.53,elbow*.53+d*.21+Vector3.UP*.09,d.cross(Vector3.UP),.055,mid,hi,.036,.24,3)
	var coarse_vertices := 0
	if field_detail:
		coarse_vertices = (mesh.commit_to_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		_ground_rosette(mesh,kind,2)
	return _finish(mesh,material,coarse_vertices,.075)

func extra_display_mesh(kind: int) -> ArrayMesh:
	# Cache only the finite set of secondary/tertiary exhibits. Unlike
	# the shipped library, these meshes always originate in this factory.
	var cacheable := kind>=ORIGINAL_GROUND_COUNT and kind<GROUND_NAMES.size()
	if cacheable and _extra_display_cache.has(kind):
		return _extra_display_cache[kind]
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	paint.roughness=.87
	var source := understory(kind,paint)
	var bounds := source.get_aabb()
	var center := bounds.get_center()
	var shift := Vector3(center.x,bounds.position.y,center.z)
	var ratio := DisplayScale.ratio(bounds)
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i]=(points[i]-shift)*ratio
	arrays[Mesh.ARRAY_VERTEX]=points
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,paint)
	result.set_meta(&"authored_size",bounds.size)
	result.set_meta(&"source_visual_size",bounds.size*ratio)
	result.set_meta(&"source_visual_revision",EXTRA_DISPLAY_REVISION)
	if cacheable:
		_extra_display_cache[kind]=result
	return result

# Supplemental clumps retain three closed leaves and 24 triangles. Each
# province has its own reach, height, shoulder, and curved cross-section.
const COVER_REACH := [.37,.31,.19,.40,.46,.18]
const COVER_HEIGHT := [.55,.65,.73,.40,.29,.64]
const COVER_WIDTH := [.052,.14,.052,.115,.17,.09]
const COVER_SHOULDER := [.38,.66,.48,.65,.48,.72]
const COVER_RIDGE := [.040,.105,.045,.070,.105,.095]
const COVER_DEPTH := [.012,.020,.015,.023,.050,.025]
# Distinct growth envelopes for the six short field-cover silhouettes.
# Width and height use the two existing placement rolls, so the terrain
# candidate sequence, pigments, instance counts and collision stay fixed.
const FIELD_GROWTH_ENVELOPES: Array[Vector4] = [
	Vector4(1.90,4.40,.62,2.18), # open bladegrass tussocks
	Vector4(2.10,4.55,.56,1.65), # broad prism fans
	Vector4(1.52,3.20,.88,2.45), # narrow upright reeds
	Vector4(2.12,4.65,.75,2.32), # draping wine fronds
	Vector4(2.30,4.70,.48,1.42), # low spreading ember scrub
	Vector4(1.58,3.85,.85,2.42), # tall ghost lamps
]
static func field_growth_envelope(kind:int) -> Vector4:
	return FIELD_GROWTH_ENVELOPES[clampi(kind,0,FIELD_GROWTH_ENVELOPES.size()-1)]

func field_cover(kind: int, material: Material, field_detail := false) -> Mesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var d := _radial(i,3,.17*kind+.11*sin(float(i+kind)))
		var side := d.cross(Vector3.UP)
		var root := d*.014+Vector3.DOWN*.008
		var reach := float(COVER_REACH[kind])*(.57+.17*float(i))
		var height := float(COVER_HEIGHT[kind])*(.89+.17*float((i+kind)%3))
		var tip := root+d*reach+Vector3.UP*height+side*.028*sin(float(i)*2.4+kind)
		var half_width := float(COVER_WIDTH[kind])*(.54+.105*float(i))
		var stem := root.lerp(tip,float(COVER_SHOULDER[kind]))
		# Keep the raised ridge perpendicular to the leaf axis.
		var normal := side.cross((tip-root).normalized()).normalized()
		if normal.y<0.:
			normal=-normal
		var ridge := stem+normal*float(COVER_RIDGE[kind])*.36
		var edge_left := stem-side*half_width-d*.043
		var edge_right := stem+side*half_width*.79+d*.037
		var heel: Color = BARK[kind].lerp(STEM[kind],.29)
		var blade: Color = STEM[kind].lerp(LEAF[kind],.51)
		var new_tip: Color = LEAF[kind].lerp(TIP[kind],.47)
		var root_uv := _leaf_uv(.5,0.0)
		var left_uv := _leaf_uv(0.0,float(COVER_SHOULDER[kind]))
		var ridge_uv := _leaf_uv(.5,float(COVER_SHOULDER[kind]))
		var right_uv := _leaf_uv(1.0,float(COVER_SHOULDER[kind]))
		var tip_uv := _leaf_uv(.5,1.0)
		_triangle(mesh,root,edge_left,ridge,heel,blade,new_tip,root_uv,left_uv,ridge_uv)
		_triangle(mesh,root,ridge,edge_right,heel,new_tip,blade,root_uv,ridge_uv,right_uv)
		_triangle(mesh,ridge,edge_left,tip,new_tip,blade,new_tip,ridge_uv,left_uv,tip_uv)
		_triangle(mesh,ridge,tip,edge_right,new_tip,new_tip,blade,ridge_uv,tip_uv,right_uv)
		# Close the silhouette with an underside spine and shared edges.
		var underside := stem-normal*float(COVER_DEPTH[kind])
		var shade: Color = blade.darkened(.20)
		_triangle(mesh,root,underside,edge_left,heel,shade,blade,root_uv,ridge_uv,left_uv)
		_triangle(mesh,root,edge_right,underside,heel,blade,shade,root_uv,right_uv,ridge_uv)
		_triangle(mesh,underside,tip,edge_left,shade,new_tip,blade,ridge_uv,tip_uv,left_uv)
		_triangle(mesh,underside,edge_right,tip,shade,blade,new_tip,ridge_uv,right_uv,tip_uv)
	if not field_detail:
		return _finish(mesh,material)
	return _curved_field_cover(kind,material,mesh)

func _curved_field_cover(kind: int, material: Material, coarse: SurfaceTool) -> ArrayMesh:
	var near := SurfaceTool.new()
	near.begin(Mesh.PRIMITIVE_TRIANGLES)
	var narrow := kind in [0,2,5]
	var low: Color=BARK[kind].lerp(STEM[kind],.41).srgb_to_linear()
	var pigment: Color=LEAF[kind].lerp(TIP[kind],.34).srgb_to_linear()
	for i in 3:
		var along := _radial(i,3,.28*kind+.14*sin(i+kind))
		var side := along.cross(Vector3.UP)
		var at := along*.021-Vector3.UP*.018
		var length := float(COVER_REACH[kind])*(.67+.16*i)
		var h := float(COVER_HEIGHT[kind])*(.72+.18*float((i+kind)%3))
		var edge := float(COVER_WIDTH[kind])*(.53+.07*float(i))
		var root := Vector3.UP*.045+along*.004
		var a := at+along*length*.25+Vector3.UP*h*.43
		var b := at+along*length*.72+Vector3.UP*h*.88+side*.031*sin(i*2.1)
		var tip := at+along*length+Vector3.UP*h*(.83 if narrow else .71)+side*.035*sin(i*2.1)
		var rail: Array[PackedVector3Array]=[]
		for row in 2:
			var mid := a if row==0 else b
			var width := edge*(.58 if row==0 else .97)
			var swivel := side.rotated(along,(.24 if row==0 else -.32)*sin(i+kind+.4))
			rail.append(PackedVector3Array([mid-swivel*width,mid+Vector3.UP*width*.42,
				mid+swivel*width*.84,mid-Vector3.UP*width*.17]))
		for j in 4:
			var k := (j+1)%4
			var u0: float = [0.,.5,1.,.5][j]
			var u1: float = [0.,.5,1.,.5][k]
			var pale: Color=low.lerp(pigment,.57 if j==1 else .40)
			var upper: Color=low.lerp(pigment,.89 if j==1 else .71)
			_triangle(near,root,rail[0][k],rail[0][j],low,pale,pale,
				_leaf_uv(.5,0.0),_leaf_uv(u1,.39),_leaf_uv(u0,.39))
			_triangle(near,rail[0][j],rail[0][k],rail[1][j],pale,pale,upper,
				_leaf_uv(u0,.39),_leaf_uv(u1,.39),_leaf_uv(u0,.74))
			_triangle(near,rail[0][k],rail[1][k],rail[1][j],pale,upper,upper,
				_leaf_uv(u1,.39),_leaf_uv(u1,.74),_leaf_uv(u0,.74))
			_triangle(near,rail[1][j],rail[1][k],tip,upper,upper,pigment,
				_leaf_uv(u0,.74),_leaf_uv(u1,.74),_leaf_uv(.5,1.0))
	near.generate_normals()
	coarse.generate_normals()
	var buffers := near.commit_to_arrays()
	var legacy := coarse.commit_to_arrays()
	var high_count := (buffers[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var low_count := (legacy[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for element in Mesh.ARRAY_MAX:
		if buffers[element]!=null and legacy[element]!=null:
			buffers[element].append_array(legacy[element])
	buffers[Mesh.ARRAY_INDEX]=PackedInt32Array(range(high_count))
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers,[],{.061:PackedInt32Array(range(high_count,high_count+low_count))})
	out.surface_set_material(0,material)
	return out

func _finish(surface: SurfaceTool, material: Material, coarse_vertices := 0, lod_error := .125) -> Mesh:
	surface.generate_normals()
	var m: ArrayMesh
	if coarse_vertices > 0:
		# The index buffer for the coarse view draws the original plant.
		# The extra silhouette still shares one surface and one batch.
		var arrays := surface.commit_to_arrays()
		var total := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(range(total))
		m=ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],
			{lod_error:PackedInt32Array(range(coarse_vertices))})
		m.set_meta(&"base_foliage_indices",coarse_vertices)
	else:
		m=surface.commit()
	m.surface_set_material(0,material)
	return m

func _radial(i: int,count: int,yaw: float) -> Vector3:
	var a := TAU*float(i)/float(count)+yaw
	return Vector3(cos(a),0,sin(a))

func _trunk(mesh: SurfaceTool, proxy: SurfaceTool, middle: Vector3, end: Vector3, radius: float, kind: int) -> void:
	# A flared root starts below the soil and narrows into the stalk. Each
	# ring is shared by its two runs, and both ends are closed for close-ups.
	const SIDES := 12
	var rings: Array[PackedVector3Array] = []
	var centers := [Vector3(0,-.072,0),Vector3(0,.075,0),middle,end]
	var widths := [radius*1.46,radius,radius*.79,radius*.39]
	var alignment := [Vector3.UP,middle.normalized(),end.normalized(),(end-middle).normalized()]
	for j in centers.size():
		var frame := Basis(Quaternion(Vector3.UP,alignment[j]))
		var ring := PackedVector3Array()
		for i in SIDES:
			var flare := 1.0+.14*sin(float(i)*TAU/3.0) * (1.0 if j==0 else .19)
			ring.append((centers[j] as Vector3)+frame*_radial(i,SIDES,0.0)*float(widths[j])*flare)
		rings.append(ring)
	for surface: SurfaceTool in [mesh,proxy]:
		for j in rings.size()-1:
			for i in SIDES:
				var n := (i+1)%SIDES
				var low: Color = BARK[kind].lerp(STEM[kind],.17+.09*sin(float(i)*.73)+float(j)*.13)
				var high: Color = BARK[kind].lerp(STEM[kind],.30+.08*sin(float(i)*.97)+float(j)*.11)
				if surface==mesh:
					var u := float(i)*2.0/SIDES
					var next_u := float(i+1)*2.0/SIDES
					var v := (float((centers[j] as Vector3).y)+.072)*3.5
					var next_v := (float((centers[j+1] as Vector3).y)+.072)*3.5
					_triangle(surface,rings[j][i],rings[j][n],rings[j+1][i],low,low,high,
						Vector2(u,v),Vector2(next_u,v),Vector2(u,next_v),0.0,float(kind))
					_triangle(surface,rings[j][n],rings[j+1][n],rings[j+1][i],low,high,high,
						Vector2(next_u,v),Vector2(next_u,next_v),Vector2(u,next_v),0.0,float(kind))
				else:
					_triangle(surface,rings[j][i],rings[j][n],rings[j+1][i],low,low,high,Vector2(-2,-2),Vector2(-2,-2),Vector2(-2,-2),0.0)
					_triangle(surface,rings[j][n],rings[j+1][n],rings[j+1][i],low,high,high,Vector2(-2,-2),Vector2(-2,-2),Vector2(-2,-2),0.0)
		var top := rings.size()-1
		for i in SIDES:
			var n := (i+1)%SIDES
			_triangle(surface,centers[0],rings[0][n],rings[0][i],BARK[kind],BARK[kind],BARK[kind],
				Vector2(-2,-2),Vector2(-2,-2),Vector2(-2,-2),0.0)
			# Only the render crown grows beyond its last ring; the original
			# invisible trunk collision and root position remain byte-identical.
			if surface==mesh and kind!=2:
				var apex := end+(end-middle).normalized()*float([.115,.135,.0,.114,.092,.085][kind])
				apex += Vector3(.016,0.0,-.018)
				var u0 := float(i)*2.0/SIDES
				var u1 := float(i+1)*2.0/SIDES
				_triangle(surface,apex,rings[top][i],rings[top][n],LEAF[kind],STEM[kind],STEM[kind],
					Vector2((u0+u1)*.5,(apex.y+.072)*3.5),Vector2(u0,(end.y+.072)*3.5),
					Vector2(u1,(end.y+.072)*3.5),0.0,float(kind))
			else:
				_triangle(surface,centers[top],rings[top][i],rings[top][n],STEM[kind],STEM[kind],STEM[kind],
					Vector2(-2,-2),Vector2(-2,-2),Vector2(-2,-2),0.0)

# The large canopy blades are solid folded laminae. Their pointed basal
# end is buried along the petiole direction inside the real branch joint,
# so even a backlit binocular view cannot expose a floating sheet edge.
func _crown_blade(surface: SurfaceTool,a: Vector3,b: Vector3,across: Vector3,width: float,
		low: Color,high: Color,bow: float,roll: float,segments: int=5) -> void:
	var axis := (b-a).normalized()
	var span := across.slide(axis).normalized()
	var normal := axis.cross(span).normalized()
	if normal.y<0.0:
		normal=-normal
	var cut := a-axis*minf(width*.24,.021)
	var rows: Array[PackedVector3Array] = []
	var pigment: Array[PackedColorArray] = []
	var stations := [.41] if segments<=3 else [.31,.67]
	for f: float in stations:
		var edge := width*sin(PI*pow(f,.89))
		var center := a.lerp(b,f)+normal*(bow*sin(PI*f))+span*width*.14*sin(TAU*f)
		var rim := span.rotated(axis,roll*f)
		rows.append(PackedVector3Array([center+rim*edge,center+normal*edge*.36,
			center-rim*edge*.89,center-normal*edge*.13]))
		var body := low.lerp(high,.19+.62*f)
		pigment.append(PackedColorArray([body.lerp(high,.23),body,body.lerp(low,.13),body.darkened(.23)]))
	# Correct winding even for saddles with reversed face orientation.
	var reverse := axis.dot((rows[0][0]-cut).cross(rows[0][1]-cut))<0.
	var cross_uv := [0.,.5,1.,.5]
	for j in 4:
		var k := (j+1)%4
		var c0 := _leaf_uv(cross_uv[j],stations[0])
		var c1 := _leaf_uv(cross_uv[k],stations[0])
		_crown_triangle(surface,cut,rows[0][j],rows[0][k],low,pigment[0][j],pigment[0][k],
			_leaf_uv(.5,0.),c0,c1,reverse)
		var last := rows.size()-1
		if last==1:
			var d0 := _leaf_uv(cross_uv[j],stations[1])
			var d1 := _leaf_uv(cross_uv[k],stations[1])
			_crown_triangle(surface,rows[0][j],rows[1][j],rows[0][k],pigment[0][j],pigment[1][j],pigment[0][k],
				c0,d0,c1,reverse)
			_crown_triangle(surface,rows[0][k],rows[1][j],rows[1][k],pigment[0][k],pigment[1][j],pigment[1][k],
				c1,d0,d1,reverse)
		_crown_triangle(surface,rows[last][j],b,rows[last][k],pigment[last][j],high,pigment[last][k],
			_leaf_uv(cross_uv[j],stations[last]),_leaf_uv(.5,1.),_leaf_uv(cross_uv[k],stations[last]),reverse)

func _crown_triangle(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,
		ca: Color,cb: Color,cc: Color,ua: Vector2,ub: Vector2,uc: Vector2,reverse: bool) -> void:
	if reverse:
		_triangle(surface,a,c,b,ca,cc,cb,ua,uc,ub)
	else:
		_triangle(surface,a,b,c,ca,cb,cc,ua,ub,uc)

func _blade(surface: SurfaceTool,a: Vector3,b: Vector3,across: Vector3,width: float,
		low: Color,high: Color,bow: float,roll: float,segments: int=5) -> void:
	# A gently bowed spine, a blade edge that narrows to both attachments,
	# and shared vertex pigments. The shape and normals carry the folds;
	# a solid white border just makes every plant look outlined and hard.
	var rows: Array[PackedVector3Array] = []
	var pigments: Array[PackedColorArray] = []
	var tangent := (b-a).normalized()
	var span_axis := across.slide(tangent).normalized()
	var bend_axis := tangent.cross(span_axis).normalized()
	if bend_axis.y < 0.0:
		bend_axis = -bend_axis
	for j in range(segments+1):
		var f := float(j)/float(segments)
		var belly := sin(PI*pow(f,.89))
		var center := a.lerp(b,f)+bend_axis*(bow*belly)+span_axis*width*.24*sin(TAU*f)
		var span := span_axis.rotated(tangent,roll*(.13+.87*f))
		var edge := maxf(width*.039,width*belly*(.87+.10*sin(f*8.1)))
		var rib := center+bend_axis*(edge*.18)
		var l := center+span*edge
		var r := center-span*edge*(.886+.070*sin(f*7.0))
		rows.append(PackedVector3Array([l,rib,r]))
		var blade := low.lerp(high, .16+f*.66)
		var left := blade.lerp(high,.17+belly*.14)
		var right := blade.lerp(low,.15+belly*.07)
		pigments.append(PackedColorArray([left,blade,right]))
	for i in segments:
		for j in 2:
			var a1 := rows[i][j]
			var a2 := rows[i][j+1]
			var b1 := rows[i+1][j]
			var b2 := rows[i+1][j+1]
			var ta := pigments[i][j]
			var tb := pigments[i][j+1]
			var tc := pigments[i+1][j]
			var td := pigments[i+1][j+1]
			var f0 := float(i)/float(segments)
			var f1 := float(i+1)/float(segments)
			var u0 := float(j)*.5
			var u1 := float(j+1)*.5
			_triangle(surface,a1,a2,b1,ta,tb,tc,_leaf_uv(u0,f0),_leaf_uv(u1,f0),_leaf_uv(u0,f1))
			_triangle(surface,a2,b2,b1,tb,td,tc,_leaf_uv(u1,f0),_leaf_uv(u1,f1),_leaf_uv(u0,f1))

# Negative U reserves leaf coordinates without colliding with bark (U>=0)
# or the existing untextured sentinel (-2,-2).
static func _leaf_uv(across: float,along: float) -> Vector2:
	return Vector2(-3.0-across,along)

func _triangle(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,ta: Color,tb: Color,tc: Color,
		uva: Vector2=Vector2(-2,-2),uvb: Vector2=Vector2(-2,-2),uvc: Vector2=Vector2(-2,-2),flex: float=1.0,bark_kind: float=0.0) -> void:
	s.set_color(ta)
	s.set_uv(uva)
	s.set_uv2(Vector2(flex,bark_kind))
	s.add_vertex(a)
	s.set_color(tb)
	s.set_uv(uvb)
	s.set_uv2(Vector2(flex,bark_kind))
	s.add_vertex(b)
	s.set_color(tc)
	s.set_uv(uvc)
	s.set_uv2(Vector2(flex,bark_kind))
	s.add_vertex(c)

# A continuous wood shoot has shared elbow rings and actual tapered
# terminal geometry, never an open end with a broad cut profile.
func _branch_tip(s: SurfaceTool,base: Vector3,elbow: Vector3,tip: Vector3,base_width: float,
		elbow_width: float,kind: int,short_shoot:=false,mapped_bark:=false) -> void:
	const COUNT := 4
	var points := [base] if short_shoot else [base,elbow,elbow.lerp(tip,.75)]
	var widths := [base_width] if short_shoot else [base_width,elbow_width,elbow_width*.39]
	var frames := [Basis(Quaternion(Vector3.UP,(elbow-base).normalized())),
		Basis(Quaternion(Vector3.UP,(tip-base).normalized())),
		Basis(Quaternion(Vector3.UP,(tip-elbow).normalized()))]
	var colors := [BARK[kind],STEM[kind],STEM[kind].lerp(LEAF[kind],.43)]
	var rings: Array[PackedVector3Array] = []
	for row in points.size():
		var ring := PackedVector3Array()
		for j in COUNT:
			ring.append((points[row] as Vector3)+frames[row]*_radial(j,COUNT,.24)*float(widths[row]))
		rings.append(ring)
	for row in rings.size()-1:
		for j in COUNT:
			var k := (j+1)%COUNT
			if mapped_bark:
				var u := float(j)/COUNT
				var v := float(row)*.55
				var un := float(j+1)/COUNT
				_triangle(s,rings[row][j],rings[row][k],rings[row+1][j],colors[row],colors[row],colors[row+1],
					Vector2(u,v),Vector2(un,v),Vector2(u,v+.55),0.0,float(kind))
				_triangle(s,rings[row][k],rings[row+1][k],rings[row+1][j],colors[row],colors[row+1],colors[row+1],
					Vector2(un,v),Vector2(un,v+.55),Vector2(u,v+.55),0.0,float(kind))
			else:
				_triangle(s,rings[row][j],rings[row][k],rings[row+1][j],colors[row],colors[row],colors[row+1])
				_triangle(s,rings[row][k],rings[row+1][k],rings[row+1][j],colors[row],colors[row+1],colors[row+1])
	var far := rings.size()-1
	for j in COUNT:
		_triangle(s,rings[far][j],rings[far][(j+1)%COUNT],tip,colors[far],colors[far],LEAF[kind])

func _tube(s: SurfaceTool,a: Vector3,b: Vector3,from_width: float,to_width: float,lo: Color,hi: Color,sides: int) -> void:
	var m := Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	for i in sides:
		var e := m*_radial(i,sides,0)
		var f := m*_radial(i+1,sides,0)
		var a1 := a+e*from_width
		var a2 := a+f*from_width
		var b1 := b+e*to_width
		var b2 := b+f*to_width
		_triangle(s,a1,a2,b1,lo,lo,hi)
		_triangle(s,a2,b2,b1,lo,hi,hi)

func _censer_cup(mesh: SurfaceTool, neck: Vector3, axis: Vector3, aperture: float) -> void:
	const SIDES := 6
	var basis := Basis(Quaternion(Vector3.UP,axis))
	var mouth := neck+axis*.125
	var basin := neck+axis*.039
	var rim := TIP[4].lerp(WEATHER[4],.65)
	var wax := STEM[4]
	var inner := BARK[4].darkened(.18)
	for j in SIDES:
		var u := basis*_radial(j,SIDES,0.0)
		var v := basis*_radial(j+1,SIDES,0.0)
		var a := neck+u*.035
		var b := neck+v*.035
		var c := mouth+u*aperture
		var d := mouth+v*aperture
		var e := mouth+u*(aperture-.013)
		var f := mouth+v*(aperture-.013)
		var g := basin+u*.023
		var h := basin+v*.023
		_triangle(mesh,a,b,c,wax,wax,rim,_leaf_uv(0.,0.),_leaf_uv(1.,0.),_leaf_uv(0.,1.))
		_triangle(mesh,b,d,c,wax,rim,rim,_leaf_uv(1.,0.),_leaf_uv(1.,1.),_leaf_uv(0.,1.))
		_triangle(mesh,c,d,e,rim,rim,rim)
		_triangle(mesh,d,f,e,rim,rim,rim)
		_triangle(mesh,e,f,g,rim,rim,inner)
		_triangle(mesh,f,h,g,rim,inner,inner)
		_triangle(mesh,g,h,basin,inner,inner,inner)

func _frond(s: SurfaceTool,a: Vector3,b: Vector3,across: Vector3,width: float,lo: Color,hi: Color,pleated := false) -> void:
	var mid := a.lerp(b,.48)
	var ridge := mid+Vector3.UP*(width*(.43 if pleated else .19))
	var left := mid+across*width
	var right := mid-across*width
	var a_uv := _leaf_uv(.5,0.0)
	var l_uv := _leaf_uv(0.0,.48)
	var r_uv := _leaf_uv(1.0,.48)
	var mid_uv := _leaf_uv(.5,.48)
	var b_uv := _leaf_uv(.5,1.0)
	_triangle(s,a,left,ridge,lo,hi,lo,a_uv,l_uv,mid_uv)
	_triangle(s,a,ridge,right,lo,lo,hi,a_uv,mid_uv,r_uv)
	_triangle(s,left,b,ridge,hi,hi,lo,l_uv,b_uv,mid_uv)
	_triangle(s,ridge,b,right,lo,hi,hi,mid_uv,b_uv,r_uv)

func _filter_stalk(s: SurfaceTool,root: Vector3,elbow: Vector3,tip: Vector3,
		axis: Vector3,phase: float) -> void:
	# Shared elbow vertices prevent gaps where independently tilted tubes meet.
	var frames := [Basis(Quaternion(Vector3.UP,(elbow-root).normalized())),
		Basis(Quaternion(Vector3.UP,(tip-root).normalized())),
		Basis(Quaternion(Vector3.UP,axis))]
	var centers := [root,elbow,tip]
	var widths := [.094,.063,.047]
	var pigments := [BARK[2],STEM[2],Color("#44636c")]
	for row in 2:
		for i in 4:
			var a := _radial(i,4,phase)
			var b := _radial(i+1,4,phase)
			var a0: Vector3 = centers[row]+frames[row]*a*widths[row]
			var b0: Vector3 = centers[row]+frames[row]*b*widths[row]
			var a1: Vector3 = centers[row+1]+frames[row+1]*a*widths[row+1]
			var b1: Vector3 = centers[row+1]+frames[row+1]*b*widths[row+1]
			_triangle(s,a0,b0,a1,pigments[row],pigments[row],pigments[row+1])
			_triangle(s,b0,b1,a1,pigments[row],pigments[row+1],pigments[row+1])

func _filter_crown(s: SurfaceTool,origin: Vector3,axis: Vector3,foot: float,
		lip: float,rise: float,phase: float,flagship: bool) -> void:
	# Skin rises into asymmetric gills rather than nested straight cones.
	# Individual flutes lean away from the shared stalk, with deep tinted cavities.
	const SIDES := 8
	var rings: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array(),
		PackedVector3Array(),PackedVector3Array()]
	var frame := Basis(Quaternion(Vector3.UP,axis))
	for i in SIDES:
		var ray := _radial(i,SIDES,phase)
		var scallop := 1.0 if i%2==0 else .76
		var wave := sin(float(i)*TAU/float(SIDES)+phase)
		rings[0].append(origin+frame*(ray*foot))
		rings[1].append(origin+frame*(ray*lerpf(foot,lip,.53)+Vector3.UP*(rise*.54)))
		rings[2].append(origin+frame*(ray*lip*scallop+Vector3.UP*(rise*(1.0+wave*.29+
			(.14 if i%2==0 else -.17)))))
		rings[3].append(origin+frame*(ray*foot*.53+Vector3.UP*(rise*.18)))
	var oxide := Color("#44636c")
	var wax := Color("#89b5b3")
	var rim := Color("#bfdbce")
	var throat := Color("#253f52")
	for i in SIDES:
		var n := (i+1)%SIDES
		var high := rim if i%2==0 else wax
		var next_high := wax if i%2==0 else rim
		_triangle(s,rings[0][i],rings[0][n],rings[1][i],oxide,oxide,wax,_leaf_uv(0.,0.),_leaf_uv(1.,0.),_leaf_uv(0.,.54))
		_triangle(s,rings[0][n],rings[1][n],rings[1][i],oxide,LEAF[2],wax,_leaf_uv(1.,0.),_leaf_uv(1.,.54),_leaf_uv(0.,.54))
		# Leave narrow gaps in the upper crown, especially the broad top sail.
		# Real silhouettes and shadows, not alpha-cut materials.
		if i==5 or (flagship and i==1):
			continue
		_triangle(s,rings[1][i],rings[1][n],rings[2][i],LEAF[2],wax,high,_leaf_uv(0.,.54),_leaf_uv(1.,.54),_leaf_uv(0.,1.))
		_triangle(s,rings[1][n],rings[2][n],rings[2][i],wax,next_high,high,_leaf_uv(1.,.54),_leaf_uv(1.,1.),_leaf_uv(0.,1.))
		_triangle(s,rings[2][n],rings[3][i],rings[2][i],next_high,throat,high)
		_triangle(s,rings[2][n],rings[3][n],rings[3][i],next_high,throat,throat)

func _spindle_arm(s: SurfaceTool,base: Vector3,elbow: Vector3,tip: Vector3) -> void:
	var dirs := [(elbow-base).normalized(),(tip-base).normalized(),(tip-elbow).normalized()]
	var centers := [base,elbow,tip]
	var radii := [.042,.029,.012]
	var shades := [BARK[5],STEM[5],LEAF[5]]
	var rings: Array[PackedVector3Array] = []
	for row in 3:
		var basis := Basis(Quaternion(Vector3.UP,dirs[row]))
		var ring := PackedVector3Array()
		for i in 4:
			ring.append((centers[row] as Vector3)+basis*_radial(i,4,.28)*float(radii[row]))
		rings.append(ring)
	for row in 2:
		for i in 4:
			var n := (i+1)%4
			_triangle(s,rings[row][i],rings[row][n],rings[row+1][i],shades[row],shades[row],shades[row+1])
			_triangle(s,rings[row][n],rings[row+1][n],rings[row+1][i],shades[row],shades[row+1],shades[row+1])

func _seed_cage(s: SurfaceTool,hinge: Vector3,tail: Vector3,width: float,
		span: Vector3,has_seed: bool) -> void:
	# Crossed ribs leave real negative space even in silhouette. Four ribs
	# share tiny welds at either end: no alpha tests or transparent draw passes.
	var axis := (tail-hinge).normalized()
	var across := span.slide(axis).normalized()
	var away := axis.cross(across).normalized()
	var mid := hinge.lerp(tail,.47)
	var root_oxide := Color("#5d647d")
	var rind := Color("#a3aac6")
	var umber := Color("#7f698d")
	for ray: Vector3 in [across,away,-across,-away]:
		var normal := ray.cross(axis)
		var shoulder := hinge.lerp(tail,.28)+ray*width*.84
		var hip := hinge.lerp(tail,.64)+ray*width*.96
		var a := shoulder-normal*width*.15
		var b := shoulder+normal*width*.15+ray*width*.22
		var c := hip-normal*width*.10
		var d := hip+normal*width*.10+ray*width*.16
		_triangle(s,hinge,a,b,root_oxide,umber,rind,_leaf_uv(.5,0.),_leaf_uv(0.,.28),_leaf_uv(1.,.28))
		_triangle(s,a,c,b,umber,root_oxide,rind,_leaf_uv(0.,.28),_leaf_uv(0.,.64),_leaf_uv(1.,.28))
		_triangle(s,b,c,d,rind,root_oxide,rind,_leaf_uv(1.,.28),_leaf_uv(0.,.64),_leaf_uv(1.,.64))
		_triangle(s,c,tail,d,root_oxide,umber,rind,_leaf_uv(0.,.64),_leaf_uv(.5,1.),_leaf_uv(1.,.64))
	if has_seed:
		# Internal seed is shaped as two crossed nacre slivers.
		var a := hinge.lerp(tail,.14)
		var b := hinge.lerp(tail,.83)
		for ray: Vector3 in [across,away]:
			_triangle(s,a,mid-ray*width*.29,b,TIP[5],rind,umber)
			_triangle(s,a,b,mid+ray*width*.32,TIP[5],umber,rind)

func _pod(s: SurfaceTool,at: Vector3,radius: float,height: float,kind: int) -> void:
	_tube(s,at-Vector3.UP*height*.55,at,radius*.20,radius,BARK[kind],LEAF[kind],6)
	_tube(s,at,at+Vector3.UP*height*.45,radius,radius*.26,LEAF[kind],TIP[kind],6)
