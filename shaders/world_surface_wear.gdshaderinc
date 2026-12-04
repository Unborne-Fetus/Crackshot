// Campaign time; supplied by the game rather than shader TIME so pause,
// Continue and first load are deterministic. Borrow each surface's existing
// mask instead of adding texture samples or a second material pass.
global uniform float crackshot_surface_age;
global uniform float crackshot_hub_surface_age;
float wear_at_age(float age, float patch, float exposure) {
	age = clamp(age * exposure, 0.0, 1.0);
	float threshold = mix(0.53, 0.08, clamp(patch, 0.0, 1.0));
	return smoothstep(threshold, threshold + .39, age);
}
float surface_wear(float patch, float exposure) {
	return wear_at_age(crackshot_surface_age, patch, exposure);
}
float hub_surface_wear(float patch, float exposure) {
	return wear_at_age(crackshot_hub_surface_age, patch, exposure);
}
