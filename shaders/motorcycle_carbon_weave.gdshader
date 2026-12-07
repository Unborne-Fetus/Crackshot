shader_type spatial;
render_mode cull_disabled;
// Fine two-over-two weave, antialiased in UV space; no texture or extra draw.
void fragment() {
	vec2 p = UV * vec2(112.0,24.0);
	vec2 tile = floor(p);
	vec2 local = fract(p);
	float vertical = step(1.5,mod(tile.x+tile.y,4.0));
	float strand = mix(local.y,local.x,vertical);
	float distance_fade = 1.0 - smoothstep(0.22,0.85,max(fwidth(p.x),fwidth(p.y)));
	float ridge = smoothstep(0.03,0.25,strand)*(1.0-smoothstep(0.70,0.97,strand));
	// Integral of the smooth-edged strand ridge: .11+.45+.135=.695.
	// Preserve its mean pigment as the weave becomes subpixel.
	float grain = .6219+.42*(ridge-.695)*distance_fade;
	ALBEDO = mix(vec3(.018,.024,.029),vec3(.058,.068,.073),grain);
	METALLIC = .28;
	// Retain the mean strand roughness instead of whitening distant rims.
	ROUGHNESS = .40405-.21*(ridge-.695)*distance_fade;
}
