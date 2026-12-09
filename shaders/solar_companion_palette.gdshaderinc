// Canonical surface colors for the three offworld planets. Both the title
// orrery and the Basin sky can share these without sharing their lighting.
vec3 solar_giant_surface(vec3 storm) {
	return mix(vec3(.24,.39,.65),vec3(.86,.64,.42),smoothstep(.22,.68,storm.g))*(.64+.69*storm.r);
}

vec3 solar_ochre_surface(vec3 rock) {
	return mix(vec3(.41,.15,.091),vec3(.92,.50,.24),smoothstep(.22,.71,rock.r))*(.70+.43*rock.r);
}

vec3 solar_verdant_ocean(float detail) {
	return mix(vec3(.029,.10,.19),vec3(.10,.43,.38),detail);
}

vec3 solar_verdant_forest(float detail) {
	return mix(vec3(.08,.24,.07),vec3(.48,.66,.26),detail);
}
