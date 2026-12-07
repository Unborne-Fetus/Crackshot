shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The finish lives on the moving chassis, never in world coordinates.
uniform bool sugilite = true;
uniform float finish_value : hint_range(.0,1.0) = 1.0;
uniform float polish_roughness : hint_range(.12,.85) = .235;

varying vec3 part_metres;
varying vec3 part_normal;

void vertex() {
	// Bake the instanced/model-axis scales into the sample coordinates;
	// the procedural lines don't jump during movement or wheel rotation.
	part_metres = VERTEX*vec3(length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	part_normal = NORMAL;
}

float speck(vec2 q) {
	vec3 p = fract(q.xyx*vec3(.1031,.11369,.13787));
	p += dot(p,p.yzx+19.91);
	return fract((p.x+p.y)*p.z);
}

float cloud(vec2 q) {
	vec2 cell = floor(q);
	vec2 mix_at = fract(q);
	mix_at = mix_at*mix_at*(3.0-2.0*mix_at);
	return mix(mix(speck(cell),speck(cell+vec2(1,0)),mix_at.x),
		mix(speck(cell+vec2(0,1)),speck(cell+vec2(1,1)),mix_at.x),mix_at.y);
}

// A marble-like vein cut: thin overlapping, curved bands, not geometric
// flakes or a self-lit decal. Secondary lilac wisps trace only some seams.
vec3 stone_tint(vec2 q, vec2 seed, float footprint) {
	// The caller measures derivatives before selecting active projections.
	// Avoid both undefined branch-local derivatives and invisible noise work.
	// Area mean of the resolved vein field (150000 stratified samples).
	vec3 mean_stone = vec3(.08469,.03240,.13221);
	float grain_detail=1.0-smoothstep(.035,.15,footprint);
	if (grain_detail<=.001) {
		return mean_stone;
	}
	vec2 at=q+seed;
	float low=cloud(at*2.8);
	float curl=cloud(at*5.1+vec2(low*3.5,-low*2.8));
	float band=at.x*5.83+at.y*4.40 + (low-.5)*2.18 + (curl-.5)*1.30;
	float edge=abs(fract(band)-.50);
	float aa=clamp(footprint*9.0,.012,.16);
	float intact = smoothstep(.19,.65,cloud(at*vec2(5.1,1.5)+vec2(-low*2.2,low)));
	float halo = (1.0-smoothstep(.082,.34,edge))*.63*intact;
	float thread = (1.0-smoothstep(.016,.092+aa,edge))*.69*intact;
	float wisp_at = abs(fract(band*1.62 + .27*curl+.11)-.5);
	float wisp = (1.0-smoothstep(.017,.060+aa,wisp_at))
		* smoothstep(.44,.73,cloud(at*vec2(4.1,3.5))) * .31;
	vec3 vein_mix = mix(vec3(.014,.005,.027),vec3(.065,.017,.109),low*.56+curl*.38);
	vein_mix = mix(vein_mix,vec3(.232,.081,.342),halo);
	return mix(mean_stone,mix(vein_mix,vec3(.387,.218,.565),max(thread,wisp)),grain_detail);
}

void fragment() {
	vec3 footprint = fwidth(part_metres);
	vec3 axis = abs(normalize(part_normal));
	vec3 weights = axis*axis*axis*axis;
	weights /= max(dot(weights,vec3(1)),.001);
	if (sugilite) {
		// Smoothly exclude nearly invisible axes. Most pixels need only
		// one projection; curved transitions use two or three without seams.
		weights = max(weights-vec3(.018),vec3(0.));
		weights /= max(dot(weights,vec3(1)),.001);
		vec3 field = vec3(0.);
		if (weights.x>.0) {
			field += stone_tint(part_metres.zy,vec2(1.22,8.52),max(length(footprint.zy),.0001))*weights.x;
		}
		if (weights.y>.0) {
			field += stone_tint(part_metres.xz,vec2(4.61,2.73),max(length(footprint.xz),.0001))*weights.y;
		}
		if (weights.z>.0) {
			field += stone_tint(part_metres.xy,vec2(8.11,4.18),max(length(footprint.xy),.0001))*weights.z;
		}
		ALBEDO = field*finish_value;
		float rough_detail=1.0-smoothstep(.004,.017,length(footprint.xz));
		float rough_grain = rough_detail>.001 ? (cloud(part_metres.xz*61.0)-.5)*rough_detail : 0.0;
		ROUGHNESS = polish_roughness + .015*rough_grain;
		METALLIC = .045;
		SPECULAR = .72; // broad actual grazing reflection, no emission
	} else {
		// Same copper-toned steel family as Meridian's copper panels. A
		// quiet directional grain is moved with the assembly, never aged by
		// the stationary hub's polisher state.
		vec2 u = part_metres.zy;
		float close_detail = 1.0-smoothstep(.18,.85,length(footprint.zy*vec2(31.0,326.0)));
		float grind = close_detail>.001 ? (cloud(u*vec2(31.0,326.0))-.5)*close_detail : 0.0;
		float bloom_detail = 1.0-smoothstep(.23,1.15,length(footprint.xz*11.1));
		float bloom = bloom_detail>.001 ? (cloud(part_metres.xz*11.1+vec2(1.39,5.11))-.5)*bloom_detail : 0.0;
		vec3 gold_copper = vec3(.724,.390,.231);
		vec3 rose_copper = vec3(.616,.297,.177);
		vec3 alloy = mix(gold_copper,rose_copper,.52+.64*bloom);
		ALBEDO = alloy*(.95+.060*grind+.10*bloom)*finish_value;
		ROUGHNESS = polish_roughness+.075*grind+.067*bloom;
		METALLIC = .79;
		SPECULAR = .68;
	}
}
