shader_type sky;
uniform vec3 zenith : source_color = vec3(.08,.22,.39);
uniform vec3 horizon : source_color = vec3(1.,.65,.36);
uniform vec3 glow : source_color = vec3(1.,.52,.21);
uniform vec3 disc = vec3(.24,.22,-1.);
uniform float night = 0.;
uniform float cloud_cover = .55;
uniform sampler2D clouds : repeat_enable,filter_linear_mipmap;

void sky() {
	vec3 dir = EYEDIR;
	float h = max(.001,dir.y);
	float sun = distance(dir,normalize(disc));
	vec2 p = dir.xz / (h+.055) * vec2(.052,.12);
	vec2 warp = texture(clouds,p*.73).rg*.052;
	float n = texture(clouds,p+warp).r*.55 + texture(clouds,p*2.9+warp).r*.24 + texture(clouds,p*7.).r*.13 + texture(clouds,p*16.).r*.08;
	float band = smoothstep(.02,.2,h);
	vec3 tint = mix(horizon,zenith,1.-exp(-h*3.7));
	float density = smoothstep(.42,.63,n+.35*(cloud_cover-.5))*band;
	vec3 lit = mix(glow,zenith,smoothstep(.36,.73,n));
	float rim = density*(1.-smoothstep(.46,.64,n));
	float shafts = texture(clouds,vec2((dir.x-disc.x)*.81/(.32+h),.15)).r;
	lit *= .72 + .38*(1.-smoothstep(.33,.76,n));
	tint = mix(tint,lit,density);
	tint += glow*rim*(.34+1.4*exp(-sun*3.9));
	tint += glow*(shafts-.45)*exp(-sun*2.5)*(1.-night)*.46;
	tint += glow*exp(-sun*3.3)*.68 + vec3(1.,.74,.41)*exp(-sun*11.)*(1.-night*.8);
	float radius = mix(.066,.041,night);
	float halo = 1.-smoothstep(radius-.001,radius+.001,sun);
	vec2 star = dir.xy*380./(abs(dir.z)+.6);
	float seed = fract(sin(dot(floor(star),vec2(43.34,19.43)))*8713.23);
	float spark = 1.-smoothstep(.01,.21,length(fract(star)-.5));
	tint += vec3(step(.982,seed)*spark*night*band*.92);
	COLOR = mix(tint,mix(vec3(1.6,1.35,.92),vec3(.86,.94,1.2),night),halo*(1.-density*.53));
}
