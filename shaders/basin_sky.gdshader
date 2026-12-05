shader_type sky;

// Packed scalar optical fields: bank mass, billow fringe, edge erosion,
// and an independent cirrus layer. No color-space conversion.
uniform sampler2D cloud_projection : filter_linear_mipmap, repeat_enable;
// Normalized shared Basin clock (0 = midnight). Keep uniforms controllable
// by Arena so captures are deterministic and radiance is not rebuilt per frame.
uniform float cycle_phase : hint_range(0.0, 1.0) = 0.5208333333;
uniform float cloud_phase : hint_range(0.0, 1.0) = 0.0;
// Update the displayed sky between the slower IBL clock samples. Never
// reference TIME: that would dirty the radiance cubemap every frame.
global uniform float crackshot_basin_sky_substep;
uniform float ring_body_shadow : hint_range(0.0, 1.0) = 1.0;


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

void sky() {
	vec3 d = normalize(EYEDIR);
	float upper = smoothstep(-0.014, 0.83, d.y);
	const float orbit = 6.28318530718;
	float render_substep = AT_CUBEMAP_PASS ? 0.0 : crackshot_basin_sky_substep;
	float theta = (fract(cycle_phase + render_substep) - 0.25) * orbit;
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
		vec2 star_grid = SKY_COORDS * vec2(368.0, 183.0);
		vec2 cell = floor(star_grid);
		float star_seed = sky_hash(cell);
		vec2 place = vec2(sky_hash(cell + 38.0), sky_hash(cell + 87.0)) * 0.56 + 0.22;
		vec2 star_at = fract(star_grid) - place;
		float star = step(0.976, star_seed) * (1.0 - smoothstep(0.035, 0.18, length(star_at)));
		sky += vec3(0.63, 0.77, 1.0) * star * (1.0 - smoothstep(0.01, 0.42, daylight))
			* smoothstep(0.035, 0.25, d.y) * (0.58 + 0.32 * sky_hash(cell - 73.0));
	}

	vec3 primary = normalize(vec3(0.40, 0.37, -0.82));
	vec3 axis = normalize(vec3(0.33, 0.92, 0.18));
	vec3 east = normalize(cross(axis, primary));
	vec3 up = normalize(cross(primary, east));
	vec2 p = vec2(dot(d, east), dot(d, up));
	float front = step(0.7, dot(d, primary));
	float moon = disc(length(p), 0.142) * front;
	float ring_distance = length(vec2(p.x * 0.64 + p.y * 0.65, (p.y * 0.64 - p.x * 0.65) * 2.95));
	float annulus = smoothstep(0.112, 0.128, ring_distance) * (1.0 - smoothstep(0.226, 0.239, ring_distance)) * front;
	// Distinct broad ice lanes and a dark division, rather than razor-thin
	// lines that flicker at low render scales.
	float inner_belt = smoothstep(0.125, 0.140, ring_distance) * (1.0 - smoothstep(0.170, 0.183, ring_distance));
	float outer_belt = smoothstep(0.179, 0.189, ring_distance) * (1.0 - smoothstep(0.214, 0.225, ring_distance));
	float division = smoothstep(0.177, 0.181, ring_distance) * (1.0 - smoothstep(0.184, 0.190, ring_distance));
	float bands = 0.25 + 0.35 * inner_belt + 0.43 * outer_belt - 0.16 * division;
	float arc = (p.x * 0.65 - p.y * 0.64);
	// Broad lane widths survive browser downscaling. The far ice
	// scatters cool light; the near section catches the warm terminator.
	bands += sin(ring_distance * 254.0 + arc * 2.6) * 0.037 + sin(ring_distance * 155.0) * 0.062;
	float forward = smoothstep(-0.009, 0.009, p.x * 0.65 - p.y * 0.64);
	float rings = annulus * (1.0 - moon + moon * forward) * bands;
	float globe = sqrt(max(0.0, 1.0 - dot(p, p) / (0.143 * 0.143)));
	float phase = smoothstep(-0.85, 0.55, -p.x * 6.0 + globe * 0.50);
	vec3 outer = mix(vec3(0.12, 0.14, 0.22), vec3(0.64, 0.70, 0.92), phase);
	if (moon > 0.0) {
		// Wind-sheared atmospheric ribbons follow the sphere toward its limb.
		vec2 sphere_uv = vec2(p.x + 0.038 * globe, p.y + p.x * 0.26);
		float storms = sky_noise(sphere_uv * vec2(24.0, 66.0) + vec2(8.3, 7.7));
		vec2 eddy = (sphere_uv - vec2(-0.014, 0.011)) * vec2(22.0, 38.0);
		float vortex = exp(-dot(eddy, eddy) * 1.95);
		float turbulence = sin(sphere_uv.x * 46.0 + globe * 2.2);
		float latitude = sphere_uv.y * 118.0 + 0.72 * turbulence + storms * 1.45 + vortex * 2.6;
		float belts = sin(latitude);
		float stratum = sin(latitude * 2.11 + 0.40 * turbulence);
		outer *= 0.84 + 0.093 * belts + 0.036 * stratum + (storms - 0.5) * 0.090;
		outer += vec3(0.20, 0.084, 0.058) * vortex * phase * (0.67 + 0.33 * belts);
		float limb = pow(1.0 - globe, 1.95) * phase;
		outer += vec3(0.10, 0.17, 0.28) * limb * 0.67;

		// Let the inner ice lane cast a shadow onto the illuminated atmosphere.
		// Coordinates use the same ellipse as ring_distance above: the
		// projected ring minor axis is (0.65, -0.64), with 1/2.95 tilt.
		// The art-directed light agrees with this planet's existing phase.
		const vec3 ring_normal = vec3(-0.67038, 0.66006, 0.33898);
		const vec3 planet_light = vec3(-0.73390, 0.21480, 0.64440);
		const float inverse_light_angle = 1.17341766;
		vec3 surface = vec3(p, 0.143 * globe);
		float path_to_ice = -dot(surface, ring_normal) * inverse_light_angle;
		float ice_radius = length(surface + max(0.0, path_to_ice) * planet_light) * 0.91220;
		// A broad penumbra keeps the shadow legible at low resolution
		// without adding fine contrast to the rest of the sky.
		float ice_band = smoothstep(0.128, 0.145, ice_radius) * (1.0 - smoothstep(0.169, 0.183, ice_radius));
		float ice_shadow = (0.28 * ice_band) * smoothstep(0.0, 0.012, path_to_ice);
		outer *= 1.0 - ice_shadow * phase * ring_body_shadow;
	}
	sky = mix(sky, outer * mix(0.68, 1.0, daylight), moon * 0.84);
	vec3 ice = mix(vec3(0.48, 0.61, 0.73), vec3(0.85, 0.63, 0.71), smoothstep(0.162, 0.216, ring_distance));
	float ring_shadow = smoothstep(0.014, 0.060, arc) * smoothstep(0.114, 0.17, ring_distance)
		* (1.0 - smoothstep(0.181, 0.215, ring_distance));
	sky = mix(sky, ice * (1.0 - 0.24 * ring_shadow), rings * (0.53 + 0.09 * forward));

	vec3 satellite = normalize(vec3(-0.63, 0.41, -0.70));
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
		vec3 light_dir = normalize(vec3(-0.78, 0.31, 0.35));
		float incident = dot(surface, light_dir);
		float sunlight = smoothstep(-0.18, 0.88, incident);
		float relief = crater(surface, vec3(-0.31, 0.22, 0.925), 0.25, light_dir);
		relief += crater(surface, vec3(0.37, 0.38, 0.85), 0.18, light_dir);
		relief += crater(surface, vec3(0.46, -0.34, 0.82), 0.23, light_dir);
		relief += crater(surface, vec3(-0.55, -0.43, 0.72), 0.16, light_dir);
		float basin_variation = sky_noise(surface.xy * 5.3 + surface.z * vec2(1.3, 2.7));
		float granular = sky_noise(surface.xy * 19.4 + surface.z * vec2(9.2, -3.1));
		vec3 dust = mix(vec3(0.42, 0.25, 0.22), vec3(0.98, 0.62, 0.40), sunlight);
		dust *= 0.86 + basin_variation * 0.23 + (granular - 0.50) * 0.10 + relief * (0.30 + 0.70 * sunlight);
		float limb = pow(1.0 - max(0.0, surface.z), 4.0);
		vec3 earthshine = vec3(0.12, 0.16, 0.24) * limb * (0.18 + 0.82 * (1.0 - sunlight));
		sky = mix(sky, dust + earthshine, smaller);
	}

	// Lower billows advect primarily east; high filaments travel along a
	// separate northbound pressure front. Integer tile periods guarantee
	// cyclic continuity without reversing the winds or shifting the horizon.
	vec2 plane = d.xz / max(0.11, d.y + 0.10);
	vec2 lower_uv = plane * vec2(1.31, 1.02) + vec2(5.8, 1.2);
	vec2 upper_uv = plane * vec2(1.68, 1.94) + vec2(1.6, 7.8);
	float rendered_wind = fract(cloud_phase + render_substep);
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
	float feather = smoothstep(0.41,0.49,broad_mass) * (1.0 - smoothstep(0.61,0.70,broad_mass));
	float cloud = broad_mass + (density_sample.b - 0.5) * fade * mix(0.07,0.22,feather);
	float opacity = smoothstep(0.435, 0.665, cloud) * smoothstep(0.018, 0.16, d.y);
	vec2 toward = sun_vector.xz - d.xz;
	vec2 light_step = toward / max(0.22, length(toward)) * 0.23;
	vec4 upwind = cloud_packet(lower_uv - bank_drift + light_step);
	float slope = (density_sample.r - upwind.r) * 0.77 + (density_sample.g - upwind.g) * 0.21;
	float density = smoothstep(0.455, 0.75, cloud);
	float relief = clamp(0.31 + density * 0.40 + slope * 5.2 +
		(density_sample.g-0.5)*0.18 + (density_sample.b-0.5)*fade*0.11, 0.0, 1.0);
	vec3 shadow = mix(vec3(0.039, 0.072, 0.145), vec3(0.36, 0.52, 0.70), daylight);
	vec3 lit = mix(vec3(0.19, 0.25, 0.38), vec3(0.94, 0.965, 0.99), daylight);
	shadow = mix(shadow, vec3(0.24, 0.25, 0.39), twilight * 0.53);
	lit = mix(lit, horizon_glow, twilight * (0.23 + 0.64 * sunward));
	float rim_shell = smoothstep(0.442, 0.52, cloud) * (1.0 - smoothstep(0.52, 0.62, cloud));
	float scattering = max(slope,0.0) * 0.76 + rim_shell * (0.07 + fade*density_sample.b*0.11);
	vec3 cloud_ink = mix(shadow, lit, relief);
	cloud_ink += scattering * mix(vec3(0.056,0.08,0.13), solar_glow, max(daylight * 0.36, twilight * sunward * 0.64));
	sky = mix(sky, cloud_ink, opacity * 0.89);
	COLOR = max(sky,vec3(0.0));
}
