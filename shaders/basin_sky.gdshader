shader_type sky;

// Packed scalar optical fields: bank mass, billow fringe, edge erosion,
// and an independent cirrus layer. No color-space conversion.
uniform sampler2D cloud_projection : filter_linear_mipmap, repeat_enable;
// Independent, twice-resolution detail packet: bank rim, relief, erosion.
uniform sampler2D cloud_detail_projection : filter_linear_mipmap, repeat_enable;
uniform float cloud_detail_strength : hint_range(0.0,1.0) = 1.0;
uniform sampler2D planet_detail : filter_linear_mipmap, repeat_disable;
uniform float planet_detail_strength : hint_range(0.0,1.0) = 1.0;
uniform float rain_overcast : hint_range(0.0,1.0) = 0.0;
uniform float radio_storm : hint_range(0.0,1.0) = 0.0;
// Normalized shared Basin clock (0 = midnight). Keep uniforms controllable
// by Arena so captures are deterministic and radiance is not rebuilt per frame.
uniform float cycle_phase : hint_range(0.0, 1.0) = 0.5208333333;
uniform float cloud_phase : hint_range(0.0, 1.0) = 0.0;
uniform float party_motion = 0.0;
// Update the displayed sky between the slower IBL clock samples. Never
// reference TIME: that would dirty the radiance cubemap every frame.
global uniform float crackshot_basin_sky_substep;
uniform float ring_body_shadow : hint_range(0.0, 1.0) = 1.0;
uniform float verdant_planet_visibility : hint_range(0.0, 1.0) = 1.0;
// Production Arena explicitly enables motion when its clock is active.
uniform float planetary_motion : hint_range(0.0,1.0) = 0.0;


float sky_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

float sky_noise(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sky_hash(i), sky_hash(i + vec2(1, 0)), f.x),
		mix(sky_hash(i + vec2(0, 1)), sky_hash(i + vec2(1, 1)), f.x), f.y);
}

float disc(float d, float r) {
	return 1.0 - smoothstep(r - 0.0015, r + 0.0015, d);
}

vec4 cloud_packet(vec2 at) {
	return texture(cloud_projection, (at + vec2(5.0, 7.4)) / vec2(22.0, 17.2));
}

// A depression measured on the surface normal sphere, rather than ink
// stamped at a constant radius in screen space. The lip catches light on
// the opposite side from its shaded floor, and foreshortens at the limb.
float crater(vec3 surface, vec3 center, float radius, vec3 light_dir) {
	vec3 offset = surface - center;
	float radial = length(offset) / radius;
	float floor_ink = (1.0 - smoothstep(0.34, 0.92, radial)) * -0.12;
	float rim = smoothstep(0.67, 0.87, radial) * (1.0 - smoothstep(0.88, 1.09, radial));
	float relief = dot(offset, light_dir) / radius;
	return floor_ink + rim * (0.035 - clamp(relief, -1.0, 1.0) * 0.16);
}

vec3 planet_packet(vec2 sphere_xy, float slot, float pixel_angle, float radius) {
	// Lower mip of one compact atlas. The screen ray footprint is captured
	// outside the planet branch so outlines remain safe under WebGL quad
	// derivatives. Leave wide clamped gutters between the two projections.
	vec2 interior = clamp(sphere_xy * 0.468 + vec2(0.5), vec2(0.031), vec2(0.969));
	vec2 address = vec2((interior.x+slot)*0.5,interior.y);
	float mip = clamp(log2(max(1.0,pixel_angle*240.0/radius)),0.0,6.0);
	return textureLod(planet_detail,address,mip).rgb;
}

// Apparent elliptical paths in each planet's tangent plane. Keep the
// bodies in separate sky sectors; these are stylized, not a physical orbit
// simulation. Integer cycles share the clock's continuous midnight seam.
vec3 moving_body(vec3 home, float phase, vec2 extent, float offset) {
	vec3 center = normalize(home);
	vec3 east = normalize(cross(vec3(0.0,1.0,0.0),center));
	vec3 north = normalize(cross(center,east));
	float angle = phase*6.28318530718+offset;
	return normalize(center+planetary_motion*(east*(extent.x*sin(angle))+north*(extent.y*cos(angle))));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float pixel_angle = 0.0;
	if (!AT_CUBEMAP_PASS) {
		pixel_angle = max(length(dFdx(d)),length(dFdy(d)));
	}
	float upper = smoothstep(-0.014, 0.83, d.y);
	const float orbit = 6.28318530718;
	float render_substep = AT_CUBEMAP_PASS ? 0.0 : crackshot_basin_sky_substep;
	float body_phase = fract(cycle_phase + render_substep);
	float theta = (body_phase - 0.25) * orbit;
	float moving_phase=fract(body_phase+party_motion);
	// An inclined orbit with sunrise in the Basin's west-facing panorama
	// and sunset on its opposite shoulder. Arena uses exactly this same vector.
	vec3 sun_vector = normalize(vec3(0.18 * sin(theta) - 0.93 * cos(theta), sin(theta) * 0.78, 0.81 * sin(theta) + 0.37 * cos(theta)));
	float sunward = max(0.0, dot(d, sun_vector));
	float solar_height = sun_vector.y;
	float daylight = smoothstep(-0.085, 0.32, solar_height);
	float twilight = exp(-abs(solar_height) * 6.9);
	float evening = smoothstep(-0.38, 0.38, -cos(theta));
	vec3 blue_top = mix(vec3(0.018, 0.035, 0.100), vec3(0.075, 0.35, 0.69), daylight);
	vec3 blue_base = mix(vec3(0.062, 0.105, 0.20), vec3(0.48, 0.70, 0.89), daylight);
	vec3 sky = mix(blue_base, blue_top, upper);
	float horizon = exp(-abs(d.y - 0.026) * 6.5);
	float scattering_tint = twilight * horizon * (0.46 + 0.54 * pow(sunward, 1.8));
	vec3 horizon_glow = mix(vec3(0.84, 0.55, 0.64), vec3(0.97, 0.50, 0.30), evening);
	sky = mix(sky, horizon_glow, scattering_tint * 0.78);
	sky = mix(sky, mix(vec3(0.024, 0.039, 0.081), vec3(0.28, 0.45, 0.60), daylight),
		smoothstep(0.012, 0.63, -d.y));
	float sun_dist = length(d-sun_vector);
	float sun_visible = smoothstep(-0.055, 0.023, solar_height);
	vec3 solar_glow = mix(vec3(1.0, 0.53, 0.29), vec3(1.0, 0.96, 0.77), daylight);
	sky += solar_glow * sun_visible * (disc(sun_dist, 0.0105) * 0.82 + exp(-sun_dist * 15.0) * 0.19);
	if (daylight < 0.42 && d.y > 0.035) {
		vec2 star_grid = vec2(fract(SKY_COORDS.x+party_motion),SKY_COORDS.y) * vec2(368.0, 183.0);
		vec2 cell = floor(star_grid);
		float star_seed = sky_hash(cell);
		vec2 place = vec2(sky_hash(cell + 38.0), sky_hash(cell + 87.0)) * 0.56 + 0.22;
		vec2 star_at = fract(star_grid) - place;
		float star = step(0.976, star_seed) * (1.0 - smoothstep(0.035, 0.18, length(star_at)));
		sky += vec3(0.63, 0.77, 1.0) * star * (1.0 - smoothstep(0.01, 0.42, daylight))
			* smoothstep(0.035, 0.25, d.y) * (0.58 + 0.32 * sky_hash(cell - 73.0));
	}

	// Intersect the actual sphere and inclined ring plane in one common
	// planet space. This makes occlusion and the curved shadow track the
	// camera ray instead of painting an ellipse over a translucent disc.
	vec3 primary = moving_body(vec3(0.40,0.37,-0.82),moving_phase,vec2(.14,.065),.0);
	vec3 axis = normalize(vec3(0.33, 0.92, 0.18));
	vec3 east = normalize(cross(axis, primary));
	vec3 up = normalize(cross(primary, east));
	float center = dot(d, primary);
	if (center > 0.952) {
		const float radius = 0.142;
		const vec3 eye = vec3(0.0, 0.0, 1.0);
		const vec3 ring_normal = vec3(-0.67038, 0.66006, 0.33898);
		const vec3 planet_light = vec3(-0.73390, 0.21480, 0.64440);
		vec2 projected = vec2(dot(d, east), dot(d, up));
		vec3 ray = vec3(projected, -center);
		float radial = length(projected);
		float body = disc(radial, radius);
		float body_t = center - sqrt(max(0.0, radius * radius - dot(projected, projected)));
		float ring_dot = dot(ray, ring_normal);
		float ring_t = -ring_normal.z / min(-0.001, ring_dot);
		vec3 ring_at = eye + ring_t * ray;
		float ring_r = length(ring_at) * 0.91220;
		float ice_mask = smoothstep(0.113, 0.127, ring_r) * (1.0 - smoothstep(0.224, 0.239, ring_r));
		float ring_front = 1.0 - smoothstep(body_t - 0.001, body_t + 0.001, ring_t);
		float ring_visibility = ice_mask * mix(1.0, ring_front, body);
		if (body > 0.0) {
			vec3 normal = normalize(eye + body_t * ray);
			float light = max(0.0, dot(normal, planet_light));
			float twilight_band = smoothstep(-0.09, 0.14, dot(normal, planet_light));
			vec3 polar = normalize(vec3(-0.67038, 0.66006, 0.33898));
			float latitude = dot(normal, polar);
			float longitude = dot(normal, vec3(0.710, 0.700, 0.0));
			vec2 sphere_uv = vec2(longitude + 0.23 * normal.z, latitude);
			float eddies = sky_noise(sphere_uv * vec2(8.0, 16.0) + vec2(8.3, 7.7));
			vec2 plume = (sphere_uv - vec2(-0.17, -0.13)) * vec2(4.7, 11.8);
			float vortex = exp(-dot(plume, plume)) * (0.65 + 0.35 * sin(length(plume) * 17.0 + plume.x * 3.0));
			float band_angle = latitude * 24.0 + (eddies - 0.5) * 1.7 + vortex * 0.83;
			float belts = sin(band_angle);
			float fine_belts = sin(band_angle * 2.8 + longitude * 3.1);
			vec3 gas = mix(vec3(0.40, 0.51, 0.76), vec3(0.91, 0.77, 0.65), 0.34 + 0.32 * belts + 0.09 * fine_belts);
			gas += vec3(0.17, 0.080, 0.043) * vortex;
			if (!AT_CUBEMAP_PASS && planet_detail_strength > 0.001) {
				vec3 clouds = planet_packet(sphere_uv,1.0,pixel_angle,radius);
				vec3 storm_bands = mix(vec3(0.32,0.48,0.73), vec3(0.98,0.77,0.57), smoothstep(0.22,0.68,clouds.g));
				storm_bands *= (0.64 + 0.69*clouds.r);
				storm_bands += vec3(0.25,0.29,0.39)*clouds.b*0.26;
				gas = mix(gas,storm_bands,0.74*planet_detail_strength);
				// Nested fine jets, storm filaments and a second oval cyclone.
				// Attenuate subpixel detail at the ordinary field of view.
				float resolve = 1.0-smoothstep(.00035,.0025,pixel_angle);
				float shear = sky_noise(sphere_uv*vec2(16.0,46.0)+vec2(4.6,3.1));
				float jet = sin(latitude*111.0+longitude*4.0+(shear-.5)*3.6);
				float filament = sky_noise(sphere_uv*vec2(38.0,95.0)+vec2(1.6,8.0));
				vec2 cyclone = (sphere_uv-vec2(.34,.28))*vec2(7.8,13.3);
				float storm = exp(-dot(cyclone,cyclone));
				float spiral = sin(length(cyclone)*21.0+atan(cyclone.y,cyclone.x)*2.0);
				gas *= 1.0+planet_detail_strength*resolve*(.065*jet+.10*(filament-.5)+.12*storm*spiral);
				gas += vec3(.12,.055,.027)*storm*planet_detail_strength*.48;
				float elevation=sky_noise(sphere_uv*6.4+vec2(7.1,2.6))+.24*(sky_noise(sphere_uv*19.0)-.5);
				float solid_land=smoothstep(.43,.52,elevation);
				float ridge=1.0-abs(2.0*sky_noise(sphere_uv*vec2(31.0,47.0)+4.2)-1.0);
				float highlands=smoothstep(.54,.75,elevation)*ridge;
				vec3 rocky=mix(vec3(.34,.30,.24),vec3(.77,.65,.47),highlands);
				float slope=sky_noise(sphere_uv*26.0+vec2(-.25,.13))-sky_noise(sphere_uv*26.0+vec2(.25,-.13));
				// Continental shelves, alpine snow and eroded ridges remain
				// attached to the projected sphere, not the screen.
				float mountain=smoothstep(.57,.78,elevation)*ridge;
				float alpine=smoothstep(.69,.83,elevation+.09*abs(latitude))*solid_land;
				rocky*=1.0+resolve*.52*slope;
				rocky=mix(rocky,vec3(.68,.72,.73),alpine*.72);
				rocky*=1.0-resolve*mountain*.14;
				vec3 sea=mix(vec3(.055,.16,.25),vec3(.24,.48,.54),smoothstep(.28,.46,elevation));
				float shelf=smoothstep(.36,.43,elevation)*(1.0-smoothstep(.47,.52,elevation));
				sea=mix(sea,vec3(.25,.49,.47),shelf*.64);
				sea+=vec3(.24,.32,.36)*pow(max(0.0,dot(normal,normalize(planet_light+eye))),32.0);
				float clear_sky=1.0-smoothstep(.47,.73,clouds.b);
				gas=mix(gas,mix(sea,rocky,solid_land),planet_detail_strength*(.42+.39*clear_sky));
			}
			float penumbra_t = -dot(normal * radius, ring_normal) / dot(planet_light, ring_normal);
			float shadow_r = length(normal * radius + max(0.0, penumbra_t) * planet_light) * 0.91220;
			float shadow_lane = smoothstep(0.12, 0.14, shadow_r) * (1.0 - smoothstep(0.21, 0.235, shadow_r));
			float belt_shadow = 0.48 * shadow_lane * smoothstep(0.0, 0.016, penumbra_t) * ring_body_shadow;
			vec3 night_side = vec3(0.092, 0.117, 0.181) * (0.91 + 0.18 * belts);
			vec3 diffuse = gas * (0.18 * twilight_band + 0.76 * sqrt(light)) * (1.0 - belt_shadow);
			vec3 limb = vec3(0.11, 0.18, 0.31) * pow(1.0 - max(normal.z, 0.0), 2.4) * (0.22 + 0.78 * light);
			sky = mix(sky, (night_side + diffuse + limb) * mix(0.74, 1.0, daylight), body);
		}
		if (ring_visibility > 0.0) {
			float inner_belt = smoothstep(0.129, 0.144, ring_r) * (1.0 - smoothstep(0.170, 0.183, ring_r));
			float outer_belt = smoothstep(0.184, 0.192, ring_r) * (1.0 - smoothstep(0.215, 0.226, ring_r));
			float division = smoothstep(0.174, 0.178, ring_r) * (1.0 - smoothstep(0.181, 0.187, ring_r));
			float band = 0.24 + 0.43 * inner_belt + 0.51 * outer_belt - 0.19 * division;
			// Irregular radial lanes and broad arcs use actual ring-plane
			// coordinates, rather than repeating a uniform screen texture.
			vec3 ring_x=normalize(cross(ring_normal,eye));
			vec3 ring_y=normalize(cross(ring_normal,ring_x));
			vec2 ring_plane=vec2(dot(ring_at,ring_x),dot(ring_at,ring_y));
			float arc=sky_noise(ring_plane*13.0+vec2(7.1,2.8));
			float radial_density=sky_noise(vec2(ring_r*155.0,3.7));
			float detail=planet_detail_strength;
			if (!AT_CUBEMAP_PASS) {
				// Vary density at several radial scales, with nonperiodic broad arcs.
				float broad_arc=sky_noise(ring_plane*6.3+vec2(19.1,4.2));
				float lane=sky_noise(vec2(ring_r*81.0,12.3));
				float lane_break=smoothstep(.31,.56,lane);
				band*=mix(1.0,(.46+.79*arc)*(.72+.48*broad_arc),detail);
				band+=detail*((radial_density-.5)*.24-(1.0-lane_break)*.15);
			}
			vec3 debris_color=vec3(0.0);
			float debris_strength=0.0;
			band += sin(ring_r * 251.0) * 0.05 + sin(ring_r * 144.0) * 0.06;
			if (!AT_CUBEMAP_PASS) {
				// Fine ice lanes become resolvable in optics but don't alias at
				// normal movement or require extra texture/geometry work.
				float grains = cos(ring_r*1217.0+0.58*sin(313.0*ring_r));
				grains += cos(ring_r*733.0)*0.53;
				float resolved = planet_detail_strength*(1.0-smoothstep(0.00035,0.0017,pixel_angle));
				float narrow_gap = smoothstep(.197,.198,ring_r)*(1.0-smoothstep(.200,.202,ring_r));
				float fine_lane = cos(ring_r*1783.0+cos(ring_r*157.0)*.4);
				band += resolved*(.115*grains+.037*fine_lane-.11*narrow_gap);
				// Larger silhouettes share a warped ring-plane lattice. Skipped
				// cells and staggered rows keep it from reading as a dotted grid.
				float cluster=sky_noise(ring_plane*45.0+vec2(3.8,8.4));
				vec2 debris_uv=ring_plane*265.0 + vec2(arc-.5,radial_density-.5)*1.8;
				debris_uv.x+=.83*sky_hash(vec2(floor(debris_uv.y),17.1));
				vec2 debris_cell=floor(debris_uv);
				float seed=sky_hash(debris_cell+18.0);
				vec2 jitter=vec2(sky_hash(debris_cell+71.0),sky_hash(debris_cell-37.0))-.5;
				vec2 at=fract(debris_uv)-vec2(.5)-jitter*.34;
				float angle=seed*6.2831853;
				vec2 stone=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*at;
				bool frozen=seed>.43;
				stone.x*=mix(.84,1.28,abs(jitter.y)*2.0);
				float grain_radius=mix(.10,.26,abs(jitter.x)*2.0)*mix(.78,1.05,cluster);
				// Non-opposing cuts give the ice shards and rock wedges distinct
				// asymmetric outlines without adding a neighboring-cell search.
				float facet=max(abs(stone.x),abs(stone.y)*1.04);
				facet=max(facet,length(at)*.88); // Keep outlines inside their cell after jitter.
				facet=max(facet,abs(stone.x+stone.y*.92)*mix(.69,1.14,seed));
				facet=max(facet,(stone.y-stone.x*.78)*mix(.85,1.55,abs(jitter.y)*2.0));
				facet=max(facet,-stone.y+stone.x*mix(.10,.75,seed));
				float edge=clamp(pixel_angle*150.0,.018,.085);
				float pebble=1.0-smoothstep(grain_radius-edge,grain_radius,facet);
				float debris_resolved=detail*(1.0-smoothstep(.00082,.00245,pixel_angle));
				float occupancy=smoothstep(.19,.38,abs(jitter.y)*2.0+cluster*.34);
				debris_strength=pebble*debris_resolved*.92*occupancy*smoothstep(.17,.57,cluster);
				float face_light=.67+.52*smoothstep(-.07,.09,-stone.x+stone.y);
				float frost_glint=1.0-smoothstep(.019,.075,abs(stone.x+stone.y*.45));
				debris_color=mix(vec3(.27,.22,.19),vec3(.91,.97,1.0),float(frozen))*face_light;
				debris_color+=vec3(.16,.20,.24)*frost_glint*float(frozen)*debris_resolved;
			}
			float shadow_depth = -dot(ring_at, planet_light);
			float shade = 1.0 - smoothstep(radius - 0.013, radius + 0.012, length(ring_at + max(0.0, shadow_depth) * planet_light));
			shade *= smoothstep(0.001, 0.04, shadow_depth);
			vec3 ice = mix(vec3(0.52, 0.67, 0.88), vec3(0.92, 0.71, 0.63), smoothstep(0.158, 0.226, ring_r));
			ice=mix(ice,debris_color,debris_strength);
			if (!AT_CUBEMAP_PASS) {
				ice=mix(ice,mix(vec3(.42,.49,.56),vec3(.97,.92,.82),arc),detail*.24);
			}
			sky = mix(sky, ice * (1.0 - 0.55 * shade) * mix(0.67, 1.0, daylight), ring_visibility * clamp(band,0.0,1.0) * 0.89);
		}
	}

	vec3 satellite = moving_body(vec3(-0.63,0.41,-0.70),fract(moving_phase*2.0),vec2(.19,.09),1.2);
	const float satellite_radius = 0.037;
	float small_d = length(d - satellite);
	float smaller = disc(small_d, satellite_radius);
	// Low-angle atmospheric scattering is deliberately faint and localized;
	// use an opaque body silhouette so stars and background cannot bleed through.
	sky += exp(-abs(small_d - satellite_radius) * 183.0) * vec3(0.028, 0.046, 0.075) * (1.0 - smaller);
	if (smaller > 0.0) {
		vec3 moon_x = normalize(cross(vec3(0.0, 1.0, 0.0), satellite));
		vec3 moon_y = normalize(cross(satellite, moon_x));
		float projected_center = dot(d, satellite);
		float depth = sqrt(max(0.0, satellite_radius * satellite_radius - (1.0 - projected_center * projected_center)));
		// Use the near ray-sphere intersection. Its real perspective normal
		// drives the terminator, limb light and crater compression.
		vec3 n = (d * (projected_center - depth) - satellite) / satellite_radius;
		vec3 surface = normalize(vec3(dot(n, moon_x), dot(n, moon_y), -dot(n, satellite)));
		vec3 light_dir = normalize(vec3(-0.75, 0.34, 0.42));
		float incident = dot(surface, light_dir);
		// Lit dust, a narrow grazing terminator, and a faint visible night
		// hemisphere. Position-dependent normals keep the contrast rounded.
		float sunlight = sqrt(max(0.0, incident));
		float grazing = smoothstep(-0.07, 0.11, incident);
		float relief = crater(surface, vec3(-0.31, 0.22, 0.925), 0.25, light_dir);
		relief += crater(surface, vec3(0.37, 0.38, 0.85), 0.18, light_dir);
		relief += crater(surface, vec3(0.46, -0.34, 0.82), 0.23, light_dir);
		relief += crater(surface, vec3(-0.55, -0.43, 0.72), 0.16, light_dir);
		vec2 land = surface.xy + surface.z * vec2(0.32, -0.24);
		float basin_variation = sky_noise(land * 5.6 + vec2(2.1, 4.8));
		float granular = sky_noise(land * 28.3 + vec2(9.2, -3.1));
		float basalt = smoothstep(0.36, 0.64, basin_variation + (granular - 0.5) * 0.26);
		vec3 dust = mix(vec3(0.97, 0.58, 0.34), vec3(0.57, 0.24, 0.17), basalt * 0.78);
		dust *= 0.94 + (granular - 0.5) * 0.19 + relief * 1.22;
		if (!AT_CUBEMAP_PASS && planet_detail_strength > 0.001) {
			vec3 ground = planet_packet(surface.xy,0.0,pixel_angle,satellite_radius);
			vec3 slope = vec3((ground.gb-vec2(0.5)) * 2.42,0.0);
			vec3 bumped = normalize(surface-slope+surface*dot(surface,slope));
			float relief_light = sqrt(max(0.0,dot(bumped,light_dir)));
			// Keep the actual optical terminator and shadow falloff; the
			// crater lip bends local light rather than brightening the night.
			sunlight = mix(sunlight,relief_light,planet_detail_strength*grazing*0.94);
			vec3 dust_fields = mix(vec3(0.53,0.22,0.145),vec3(0.99,0.62,0.36),smoothstep(0.29,0.66,ground.r));
			dust = mix(dust,dust_fields*(0.76+0.47*ground.r),planet_detail_strength*0.84);
			float resolve = 1.0-smoothstep(.00013,.0012,pixel_angle);
			float local_relief = crater(surface,normalize(vec3(-.10,-.49,.86)),.095,light_dir);
			local_relief += crater(surface,normalize(vec3(.14,.13,.98)),.067,light_dir);
			local_relief += crater(surface,normalize(vec3(-.42,-.09,.90)),.082,light_dir);
			local_relief += crater(surface,normalize(vec3(.58,.10,.81)),.054,light_dir);
			float veins = sky_noise(land*vec2(52.0,77.0)+vec2(3.0,12.0));
			float dust_ridges = (1.0-abs(2.0*veins-1.0));
			dust *= 1.0+planet_detail_strength*resolve*(local_relief*1.32+(dust_ridges-.55)*.13);
			float canyon=1.0-smoothstep(.018,.11,abs(2.0*sky_noise(land*vec2(13.0,21.0)+6.3)-1.0));
			float plateau=smoothstep(.57,.81,ground.r);
			dust=mix(dust,dust*vec3(.57,.48,.43),canyon*resolve*planet_detail_strength*.62);
			dust+=vec3(.18,.13,.09)*plateau*planet_detail_strength*resolve;
			sunlight*=1.0-canyon*resolve*planet_detail_strength*.27;
			// Directional relief of the broad escarpments and smaller ridges.
			// Keep it sphere-local, screen-footprint limited and on the lit side.
			vec2 rock_at=land*vec2(20.0,32.0)+vec2(7.2,14.5);
			vec2 sun_step=normalize(light_dir.xy)*.34;
			float uphill=sky_noise(rock_at+sun_step);
			float downhill=sky_noise(rock_at-sun_step);
			float slope_shade=clamp((uphill-downhill)*2.0,-1.0,1.0);
			float ridge_detail=(1.0-abs(2.0*sky_noise(rock_at*2.1)-1.0));
			float relief_mix=planet_detail_strength*resolve*grazing;
			dust*=1.0+relief_mix*(slope_shade*.27+(ridge_detail-.5)*.14);
			sunlight*=1.0+relief_mix*slope_shade*.10;
		}
		float limb = pow(1.0 - max(0.0, surface.z), 3.4);
		vec3 night_side = vec3(0.092, 0.054, 0.060) * (0.85 + basin_variation * 0.34);
		vec3 glow = vec3(0.22, 0.11, 0.050) * limb * (0.14 + 0.86 * sunlight);
		sky = mix(sky, night_side + dust * (0.14 * grazing + 0.81 * sunlight) + glow, smaller);
	}

	// A third, green terrestrial world follows its own apparent path.
	// Preserve the existing two planets, cloud occlusion and IBL budget.
	vec3 verdant = moving_body(vec3(.24,.42,.87),moving_phase,vec2(.16,.085),2.4);
	if (!AT_CUBEMAP_PASS && verdant_planet_visibility > 0.0 && dot(d,verdant)>0.985) {
		const float green_radius=0.118;
		float center_dot=dot(d,verdant);
		vec3 east_green=normalize(cross(vec3(0.0,1.0,0.0),verdant));
		vec3 north_green=normalize(cross(verdant,east_green));
		vec2 xy=vec2(dot(d,east_green),dot(d,north_green));
		float r=length(xy);
		float mask=disc(r,green_radius);
		if (mask>0.0) {
			float depth=sqrt(max(0.0,green_radius*green_radius-dot(xy,xy)));
			vec3 n=normalize(vec3(xy,depth));
			vec2 terrain=n.xy+n.z*vec2(0.31,-0.19);
			float strength=planet_detail_strength;
			float fine=strength*(1.0-smoothstep(.0003,.0030,pixel_angle));
			vec2 warped=terrain+strength*.16*vec2(sky_noise(terrain*6.0+vec2(9.1,4.3))-.5,sky_noise(terrain*8.0+vec2(1.6,5.9))-.5);
			float continent=sky_noise(warped*5.7+vec2(4.3,8.6));
			continent+=0.36*(sky_noise(warped*15.0)-0.5);
			continent+=fine*.17*(sky_noise(warped*39.0+vec2(8.3,2.2))-.5);
			continent+=fine*.070*(sky_noise(warped*93.0+2.0)-.5);
			float land=smoothstep(mix(.39,.49,strength),mix(.60,.52,strength),continent);
			float strata=sky_noise(warped*31.0+2.8);
			float shelf=smoothstep(.29,.49,continent)*(1.0-land);
			vec3 ocean=mix(vec3(.029,.10,.19),vec3(.10,.36,.29),strata*.52+shelf*.48);
			ocean=mix(ocean,vec3(.20,.61,.49),shelf*.69*strength);
			float latitude=abs(dot(n,normalize(vec3(.23,.95,.17))));
			float moisture=sky_noise(warped*11.0+vec2(19.0,1.4));
			vec3 forest=mix(vec3(.10,.28,.074),vec3(.49,.70,.24),strata*.48+moisture*.52);
			float ridges=1.0-abs(2.0*sky_noise(warped*vec2(27.0,38.0)+4.3)-1.0);
			float highland=smoothstep(.53,.79,continent)*smoothstep(.53,.91,ridges);
			// Directional terrain relief, not another flat color overlay.
			// Sample along the projected light direction only when the disk
			// is resolved; leave cubemap/radiance and coarse silhouettes alone.
			float relief_shade=1.0;
			if (fine>.001) {
				vec2 relief_at=warped*vec2(27.0,38.0)+4.3;
				vec2 light_offset=vec2(-.32,.19);
				float upslope=1.0-abs(2.0*sky_noise(relief_at+light_offset)-1.0);
				float downslope=1.0-abs(2.0*sky_noise(relief_at-light_offset)-1.0);
				float slope=clamp((downslope-upslope)*2.1,-1.0,1.0);
				relief_shade=1.0+fine*land*(.12+.33*highland)*slope;
			}
			vec3 upland=mix(vec3(.43,.45,.23),vec3(.68,.67,.49),strata);
			forest=mix(forest,upland,highland*strength*.82);
			// More legible regional vegetation and exposed layered rock.
			float biome=sky_noise(warped*8.0+vec2(42.3,17.1));
			float drylands=smoothstep(.52,.79,biome)*(1.0-moisture)*(1.0-smoothstep(.64,.92,latitude));
			forest=mix(forest,vec3(.52,.43,.19),drylands*strength*.75);
			float terraces=.5+.5*sin(continent*85.0+strata*4.0);
			forest*=1.0+fine*highland*(terraces-.5)*.24;
			float river=1.0-smoothstep(.015,.065,abs(2.0*sky_noise(warped*vec2(15.0,22.0)+8.1)-1.0));
			float valley=river*(1.0-highland)*fine;
			forest=mix(forest,vec3(.045,.24,.22),valley*.52);
			forest+=vec3(.12,.10,.065)*highland*fine*max(0.0,relief_shade-1.0);
			float snow=smoothstep(.70,.91,latitude+highland*.24+(strata-.5)*.07);
			forest=mix(forest,vec3(.81,.88,.76),snow*strength*.96);
			float shore=smoothstep(.48,.51,continent)*(1.0-smoothstep(.52,.55,continent));
			vec3 pigment=mix(ocean,forest*relief_shade,land);
			pigment=mix(pigment,vec3(.65,.67,.37),shore*strength*.35);
			float wisps=smoothstep(.60,.78,sky_noise(terrain*vec2(11.0,27.0)+vec2(7.0,3.0)));
			vec2 cloud_at=terrain*vec2(7.0,19.0)+vec2(5.1,9.2);
			float banks=sky_noise(cloud_at+(sky_noise(terrain*9.0)-.5)*vec2(2.0,1.0));
			float fringe=sky_noise(cloud_at*3.7+vec2(4.5,2.0));
			float cloud=smoothstep(.51,.76,banks+(fringe-.5)*.26);
			float cloud_shadow=smoothstep(.51,.76,sky_noise(cloud_at+vec2(.34,-.20)))*(1.0-cloud);
			pigment*=1.0-cloud_shadow*strength*.34;
			const vec3 sun_dir=vec3(-.611,.368,.698);
			float incidence=dot(n,sun_dir);
			float lit=sqrt(max(0.0,incidence));
			// Separate ocean reflection and raised cloud lighting from the
			// terrain. The same illumination controls all three layers.
			float glint=pow(max(0.0,dot(n,normalize(sun_dir+vec3(0.0,0.0,1.0)))),36.0);
			pigment+=vec3(.23,.34,.32)*glint*(1.0-land)*(1.0-cloud)*strength;
			vec3 cloud_ink=mix(vec3(.43,.53,.52),vec3(.92,.97,.90),smoothstep(-.08,.75,incidence));
			pigment=mix(pigment,cloud_ink,mix(wisps*.38,cloud*.73,strength));
			float rim=pow(1.0-max(0.0,n.z),3.0);
			float facet=sky_noise(warped*64.0+vec2(17.0,3.0));
			pigment*=1.0+fine*land*(facet-.5)*.18;
			float terminator=smoothstep(-.12,.37,incidence);
			float diffuse=mix(.15+.85*lit,.085+.915*lit*terminator,strength*.68);
			vec3 atmosphere=vec3(.08,.25,.16)*rim*(.38+.62*max(0.0,incidence));
			vec3 body=pigment*diffuse+atmosphere;
			sky=mix(sky,body*mix(0.80,1.0,daylight),mask*verdant_planet_visibility);
		}
	}

	// Lower billows advect primarily east; high filaments travel along a
	// separate northbound pressure front. Integer tile periods guarantee
	// cyclic continuity without reversing the winds or shifting the horizon.
	vec2 plane = d.xz / max(0.11, d.y + 0.10);
	vec2 lower_uv = plane * vec2(1.31, 1.02) + vec2(5.8, 1.2);
	vec2 upper_uv = plane * vec2(1.68, 1.94) + vec2(1.6, 7.8);
	float rendered_wind = fract(cloud_phase + render_substep + party_motion);
	vec2 bank_drift = rendered_wind * vec2(44.0, 0.0);
	vec2 cirrus_drift = rendered_wind * vec2(-22.0, 17.2);
	float cirrus = smoothstep(0.52, 0.76, cloud_packet(upper_uv - cirrus_drift).a);
	cirrus *= smoothstep(0.055, 0.32, d.y) * (1.0 - smoothstep(0.93, 0.995, d.y) * 0.40);
	vec3 cirrus_ink = mix(vec3(0.12, 0.18, 0.31), vec3(0.87, 0.92, 0.96), daylight);
	cirrus_ink = mix(cirrus_ink, horizon_glow, twilight * (0.40 + 0.34 * sunward));
	sky = mix(sky, cirrus_ink, cirrus * 0.40);

	float fade = smoothstep(0.045, 0.23, d.y);
	vec4 density_sample = cloud_packet(lower_uv - bank_drift);
	float broad_mass = density_sample.r;
	float feather = smoothstep(0.38, 0.52, broad_mass) * (1.0 - smoothstep(0.64, 0.76, broad_mass));
	vec2 toward = sun_vector.xz - d.xz;
	vec2 light_step = toward / max(0.22, length(toward)) * 0.23;
	vec4 upwind = cloud_packet(lower_uv - bank_drift + light_step);
	// Sample a dedicated fine atlas for nested billows at binocular scale.
	// This replaces the prior fine lookup, with no additional reads, and
	// remains limited to visible clouds and omitted in IBL passes;
	// no march, geometry, noise texture, or extra radiance update is needed.
	float tuft = density_sample.b;
	float micro_relief = 0.0;
	float micro_rim = 0.0;
	if (!AT_CUBEMAP_PASS && cloud_detail_strength>.001) {
		vec2 detail_uv = ((lower_uv - bank_drift) * 5.0 + vec2(13.2, 10.1)) / vec2(22.0, 17.2);
		vec2 detail_dx = dFdx(detail_uv);
		vec2 detail_dy = dFdy(detail_uv);
		// Filter the new detail using its atlas footprint rather than
		// amplifying unresolved grain when the field of view widens.
		vec2 atlas_size = vec2(textureSize(cloud_detail_projection,0));
		float footprint = max(length(detail_dx*atlas_size),length(detail_dy*atlas_size));
		float resolved = cloud_detail_strength*(1.0-smoothstep(1.5,6.0,footprint));
		float cloud_mask = fade*smoothstep(.36,.48,broad_mass);
		if (d.y > 0.065 && cloud_mask*resolved>.001) {
			vec4 detail = textureGrad(cloud_detail_projection, detail_uv, detail_dx, detail_dy);
			tuft = mix(tuft, detail.b, 0.66*resolved);
			// The same lookup also contains independent billow and erosion
			// channels: shade nested interiors as well as feathered edges.
			micro_relief = (detail.g-.5)*cloud_mask*resolved;
			micro_rim = (detail.r-.5)*cloud_mask*resolved;
		}
	}
	float cloud = broad_mass + (density_sample.b - 0.5) * fade * mix(0.09, 0.25, feather);
	cloud += (tuft - 0.5) * fade * feather * 0.105;
	cloud += micro_rim*feather*.085;
	float opacity = smoothstep(0.422, 0.669, cloud) * smoothstep(0.018, 0.16, d.y);
	float slope = (density_sample.r - upwind.r) * 0.74 + (density_sample.g - upwind.g) * 0.34;
	float density = smoothstep(0.455, 0.75, cloud);
	float relief = clamp(0.28 + density * 0.43 + slope * 6.2 +
		(density_sample.g - 0.5) * 0.24 + (tuft - 0.5) * fade * 0.27 + micro_relief*.24, 0.0, 1.0);

	vec3 shadow = mix(vec3(0.039, 0.072, 0.145), vec3(0.36, 0.52, 0.70), daylight);
	vec3 lit = mix(vec3(0.19, 0.25, 0.38), vec3(0.94, 0.965, 0.99), daylight);
	shadow = mix(shadow, vec3(0.24, 0.25, 0.39), twilight * 0.53);
	lit = mix(lit, horizon_glow, twilight * (0.23 + 0.64 * sunward));
	float rim_shell = smoothstep(0.442, 0.52, cloud) * (1.0 - smoothstep(0.52, 0.62, cloud));
	float scattering = max(slope,0.0) * 0.76 + rim_shell * (0.07 + fade*density_sample.b*0.11 + .05*micro_rim);
	vec3 cloud_ink = mix(shadow, lit, relief);
	cloud_ink += scattering * mix(vec3(0.056,0.08,0.13), solar_glow, max(daylight * 0.36, twilight * sunward * 0.64));
	sky = mix(sky, cloud_ink, opacity * 0.86);
	// A continuous low cloud deck obscures the sun, stars and planets
	// together. Reuse the same moving density field and daylight cycle.
	if (rain_overcast > 0.001) {
		float bank = smoothstep(.23,.78,cloud);
		vec3 gray = mix(vec3(.045,.052,.068),vec3(.43,.46,.48),daylight);
		gray *= mix(.76,1.18,bank);
		gray *= mix(1.08,.90,smoothstep(0.0,.85,d.y));
		float veil = rain_overcast*mix(.88,.98,smoothstep(-.08,.25,d.y));
		sky = mix(sky,gray,veil);
	}
	// Distant lightning silhouette and a restrained cloud glow, visible
	// only in the sky pass. Long, gentle envelope rather than a strobe.
	if (!AT_CUBEMAP_PASS && radio_storm>.001 && rain_overcast>.2) {
		float timer=fract(cloud_phase*100.0);
		float pulse=smoothstep(.20,.37,timer)*(1.0-smoothstep(.42,.72,timer));
		float height=smoothstep(.08,.14,d.y)*(1.0-smoothstep(.45,.57,d.y));
		float zig=.13+.035*sin(d.y*43.0)+.014*sin(d.y*91.0);
		float bolt=(1.0-smoothstep(.003,.009,abs(d.x-zig)))*height*smoothstep(.1,.6,d.z);
		float branch=(1.0-smoothstep(.002,.007,abs(d.x-zig-.4*(d.y-.27))))*smoothstep(.23,.27,d.y)*(1.0-smoothstep(.34,.40,d.y))*smoothstep(.1,.6,d.z);
		sky+=vec3(.52,.65,.83)*pulse*rain_overcast*radio_storm*(max(bolt,branch*.65)*.44+height*.035);
	}
	COLOR = max(sky,vec3(0.0));
}
