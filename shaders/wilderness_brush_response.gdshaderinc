// Small decorative bend around an existing player position. Never changes
// a terrain surface, actor collider, or authored foliage transform.
global uniform vec4 crackshot_leaf_brush_body;
global uniform vec4 crackshot_leaf_brush_tail;

vec2 wild_brush_from(vec3 at, vec3 feet, float height, float max_reach, vec2 fallback) {
	vec2 bend=at.xz-feet.xz;
	float dist2=dot(bend,bend);
	if (dist2>max_reach*max_reach) return vec2(0.0);
	float rise=at.y-feet.y;
	float vertical=smoothstep(-.10,.22,rise)*(1.0-smoothstep(height,height+.42,rise));
	vec2 out_dir=bend+fallback*(1.0-smoothstep(.00,.18,length(bend)))*.098;
	float weight=1.0-smoothstep(max_reach*.2,max_reach,sqrt(dist2));
	return out_dir/max(.045,length(out_dir))*weight*vertical;
}

void wilderness_brush_bend(inout vec3 p, mat4 model, vec3 at, float flex, float displacement) {
	vec4 body=crackshot_leaf_brush_body;
	if (body.w<=0.0 || flex<.005) return;
	vec4 wake=crackshot_leaf_brush_tail;
	vec2 motion=body.xz-wake.xz;
	vec2 fallback=length(motion)>.022 ? normalize(motion) : vec2(.813,.582);
	vec2 brush=wild_brush_from(at,body.xyz,body.w,1.21,fallback);
	brush+=wild_brush_from(at,wake.xyz,body.w,1.06,fallback)*min(.52,wake.w*.45);
	vec2 x=model[0].xz;
	vec2 z=model[2].xz;
	vec2 offset=vec2(dot(brush,x)/max(dot(x,x),.001),dot(brush,z)/max(dot(z,z),.001));
	p.xz+=offset*displacement*flex*flex;
	p.y-=min(length(offset),1.0)*displacement*flex*flex*.13;
}
