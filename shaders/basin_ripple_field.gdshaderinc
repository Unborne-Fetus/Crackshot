// One continuous, world-space wave field for the clear water and for
// shallow-bed texture correction. xy is local optical slope, z is the
// compressed crest and w is a slow cross-current. No resource reads.
vec4 basin_ripple_field(vec2 p, float t) {
	float slow = sin(dot(p,vec2(.053,-.071))+t*.19);
	float drift = sin(dot(p,vec2(.084,.064))-t*.22);
	vec2 forward = vec2(.78,.625);
	vec2 cross_axis = vec2(-.625,.78);
	float primary = dot(p,forward)*1.77 + slow*.83 + drift*.52 - t*1.22;
	float crossing = dot(p,cross_axis)*2.71 + drift*.73 + t*.91;
	// Harmonics round the trough but compress a narrow, rounded crest.
	float ridge = sin(primary);
	float second = sin(primary*2.0+.48);
	float grade = .029*cos(primary)+.013*cos(2.0*primary+.48);
	float cross_grade = .014*cos(crossing)+.007*cos(crossing+primary);
	vec2 slope = forward*grade+cross_axis*cross_grade;
	return vec4(slope,.5+.5*(ridge*.73+second*.27),drift);
}
