shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_add;
uniform float progress = 0.0;
uniform bool compact_ascent = true;
uniform bool compact_bloom = true;
uniform float gain = 0.0;
uniform int burst_style = 0;
uniform float burst_scale = 1.0;
uniform float effect_view_far = 0.0;
uniform float effect_width = 195.0;
uniform float remote_min_angle = 0.0;
uniform vec4 tint : source_color = vec4(1.0,0.8,0.3,1.0);

varying vec4 burst_timing;
varying vec4 burst_motion;
varying vec2 effect_uv;

void vertex(){
	// A cosmetic camera-facing billboard. Nothing collides or applies force.
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	float center_depth=-MODELVIEW_MATRIX[3].z;
	float distance_to_effect=length(MODELVIEW_MATRIX[3].xyz);
	float min_screen_scale=max(1.0,distance_to_effect*remote_min_angle/max(1.0,effect_width));
	float size_gain=mix(1.0,min_screen_scale,smoothstep(2000.0,7000.0,distance_to_effect));
	// The initial decorative streak occupies a narrow central region.
	// Preserve the original UV coordinates while cropping unused quad area.
	float burst=clamp((progress-.23)/.77,0.0,1.0);
	float wave=smoothstep(0.0,.56,sqrt(burst));
	float elapsed_squared=burst*burst;
	vec2 crop=vec2(1.0);
	if (compact_ascent && progress<.23) {
		crop=vec2(.30,.60);
	} else if (compact_bloom && progress>=.23) {
		// Crop only the empty outside of the expanding decorative pattern.
		// Keep four Gaussian widths of margin (exp(-16)) and the complete
		// flash support, then include the authored downward shift.
		float flash_radius=.40;
		float radius;
		if (burst_style==1) {
			float skirt_radius=wave*.62+.11;
			crop=min(vec2(1.0),max(vec2(flash_radius,flash_radius+elapsed_squared*.24),
				vec2(skirt_radius,skirt_radius/.88+elapsed_squared*.41)));
		} else {
			if (burst_style==2) {
				radius=max(wave*.73+.228,wave*.42+.164);
			} else if (burst_style==3) {
				radius=max(wave*.888+.292,wave*.68+.13);
			} else {
				radius=max(max(wave*.888+.292,wave*.52+.24),wave*.768+.48);
			}
			radius=max(radius,flash_radius);
			crop=min(vec2(1.0),vec2(radius,radius+elapsed_squared*.24));
		}
	}
	effect_uv=(UV-.5)*crop+.5;
	vec3 billboard_vertex=VERTEX;
	billboard_vertex.xy*=crop;
	vec4 view_vertex=MODELVIEW_MATRIX*vec4(billboard_vertex*(burst_scale*size_gain),1.0);
	// Preserve the bearing and angular size beyond the ordinary far plane
	// without asking the terrain renderer to draw more of the map.
	if (effect_view_far>0.0 && center_depth>0.0){
		view_vertex.xyz*=min(1.0,effect_view_far*.92/(center_depth+.1));
	}
	POSITION=PROJECTION_MATRIX*view_vertex;
	// These values depend only on the per-instance clock, not the pixel.
	// Compute them on the four billboard vertices instead of every fragment.
	burst_timing=vec4(burst,wave,1.0-smoothstep(.39,.97,burst),1.0-smoothstep(0.0,.18,burst));
	burst_motion=vec4(elapsed_squared*.24,elapsed_squared*.41,smoothstep(0.0,.035,progress),burst*1.2);
}

// Gaussian arguments can be negative; multiplication is defined on both sides.
float gaussian(float x){ return exp(-x*x); }
float seventh(float x){ float x2=x*x; return x2*x2*x2*x; }
void fragment(){
	// This additive effect writes no depth: an invisible volley can skip shading.
	if (gain<=0.0 || progress<=0.0 || progress>=.9769) { discard; }
	vec2 p=effect_uv*2.0-1.0;
	float ink=0.0;
	float gold=0.0;
	if (progress<.23){
		float core=exp(-dot(p,p)*480.0);
		float trail=0.0;
		if (p.y>0.0 && p.y<.48) {
			trail=gaussian(p.x/.023)*smoothstep(0.0,.06,p.y)*(1.0-smoothstep(.12,.48,p.y));
		}
		ink=(core+trail*.78)*burst_motion.z;
	} else {
		float burst=burst_timing.x;
		if (burst>=.97) { discard; }
		vec2 fall=p-vec2(0.0,burst_motion.x);
		float wave=burst_timing.y;
		float envelope=burst_timing.z;
		float flash=0.0;
		if (burst_timing.w>0.0) {
			flash=exp(-dot(fall,fall)*100.0)*burst_timing.w;
		}
		if (burst_style==1){
			// Willow: long gold branches curve down as the tips cool.
			vec2 willow=p-vec2(0.0,burst_motion.y);
			float wr=length(vec2(willow.x,willow.y*.88));
			float skirts=smoothstep(.13,.31,wr)*(1.0-smoothstep(wave*.62,wave*.62+.11,wr));
			ink=flash;
			if (skirts>0.0) {
				float wa=atan(willow.y,willow.x);
				float spokes=.5+.5*cos(wa*15.0-wr*7.0);
				float spokes_squared=spokes*spokes;
				spokes=spokes_squared*spokes_squared;
				ink=spokes*skirts*.82+flash;
			}
			gold=.7;
		} else if (burst_style==2){
			// Double halo: a broad bright outer ring and a tighter inner one.
			float radius=length(fall);
			float angle=atan(fall.y,fall.x);
			float rays=seventh(.5+.5*cos(angle*19.0+burst_motion.w));
			float outer=gaussian((radius-wave*.73)/.057);
			float inner=gaussian((radius-wave*.42)/.041);
			ink=outer*(.44+.56*rays)+inner*.73+flash;
		} else if (burst_style==3){
			// Palm: fewer, much wider curved sprays with hotter tips.
			float radius=length(fall);
			float angle=atan(fall.y,fall.x);
			float variation=1.0+.12*cos(angle*7.0)+.08*sin(angle*11.0);
			float ring=gaussian((radius-wave*.74*variation)/.073);
			float s=.5+.5*cos((angle+radius*.38)*6.0);
			float s2=s*s;
			float spoke=s2*s2*s;
			float leaf=smoothstep(.075,.20,radius)*(1.0-smoothstep(wave*.68,wave*.68+.13,radius));
			ink=spoke*(leaf*.82+ring*.58)+flash;
			gold=.33;
		} else {
			// Only the default chrysanthemum uses the inner rays and tail.
			float radius=length(fall);
			float angle=atan(fall.y,fall.x);
			float variation=1.0+.12*cos(angle*7.0)+.08*sin(angle*11.0);
			float ring=gaussian((radius-wave*.74*variation)/.073);
			float rays=seventh(.5+.5*cos(angle*19.0+burst_motion.w));
			float smaller=gaussian((radius-wave*.52)/.060)*seventh(.5+.5*cos(angle*13.0-.6));
			float tail=gaussian((radius-wave*.64*variation)/.12)*rays*.32;
			ink=ring*rays+smaller*.77+tail+flash;
		}
		ink*=envelope;
	}
	ALBEDO=mix(mix(tint.rgb,vec3(1.0,.63,.22),gold),vec3(1.0),clamp(ink-.46,0.0,.44));
	ALPHA=clamp(ink*gain*.88,0.0,1.0);
}
