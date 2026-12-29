shader_type canvas_item;
render_mode unshaded;

uniform sampler2D earth : source_color, repeat_enable, filter_linear;
uniform sampler2D verge : source_color, repeat_enable, filter_linear;
uniform sampler2D stone : source_color, repeat_enable, filter_linear;
uniform bool courtyard;
uniform float surface_density = 1.0;
varying vec2 ground;

void vertex() {
	ground = VERTEX;
}

float grain(vec2 coord) {
	vec3 n = fract(coord.xyx * vec3(.1031,.1030,.0973));
	n += dot(n,n.yzx+33.33);
	return fract((n.x+n.y)*n.z);
}

float strip(vec2 p,vec2 center,vec2 span) {
	vec2 q = abs(p-center)-span;
	return max(q.x,q.y);
}

void fragment() {
	// Both maps use the same slant, joints and diffuse light. Only path extents differ.
	vec2 xy = ground - (courtyard ? vec2(0.) : vec2(4250.,575.));
	vec2 p = vec2(xy.y + xy.x*.5,xy.y - xy.x*.5);
	float edge;
	float road;
	if (courtyard) {
		edge = strip(p,vec2(144.),vec2(149.));
		road = strip(p,vec2(170.,147.),vec2(203.,52.));
	} else {
		edge = strip(p,vec2(1080.,800.),vec2(1220.,1030.));
		road = abs(p.y-800.)-100.;
		road = min(road,min(abs(p.x-450.),abs(p.x-1425.))-80.);
		road = min(road,strip(p,vec2(1180.,1640.),vec2(810.,51.)));
		road = min(road,strip(p,vec2(870.,-76.),vec2(684.,42.)));
		road = min(road,strip(p,vec2(336.,318.),vec2(145.,52.)));
		road = min(road,strip(p,vec2(336.,1232.),vec2(145.,52.)));
		road = min(road,strip(p,vec2(1320.,274.),vec2(138.,52.)));
		road = min(road,strip(p,vec2(1850.,697.),vec2(53.,134.)));
	}
	// Road widths remain in map units. Texels, joints and edge wear follow the camera.
	vec2 uv = xy*vec2(1.,1.35)*surface_density;
	p *= surface_density;
	road *= surface_density;
	edge *= surface_density;
	vec3 soil = texture(earth, uv/427.).rgb;
	vec3 grass = texture(verge, uv/464.).rgb;
	vec3 grit = texture(stone, uv/362.).rgb;
	float wear = (soil.g-.53)*33. + (grit.r-.54)*12.;
	float lawn = smoothstep(-30.,63.,min(edge,road-35.)+wear*2.0);
	vec3 base = mix(soil*vec3(.98,.96,.92),grass*vec3(.97,.96,.84),lawn);
	// The rows continue across the junctions. Dust fills the joints near the verge.
	float row = floor(p.y/26.);
	vec2 cell = vec2(p.x+mod(row,2.)*31.+grain(vec2(row,1.))*9.,p.y)/vec2(62.,26.);
	float hue = grain(floor(cell));
	vec2 joint = (0.5-abs(fract(cell)-0.5))*vec2(62.,26.);
	float gap = min(joint.x,joint.y) + (grit.g-.47)*1.5;
	float bevel = smoothstep(.25,1.65,gap);
	float shade = (hue-.5)*.066 + (grit.r-.5)*.21 + (soil.g-.55)*.25;
	vec3 slab = vec3(.718,.646,.535) + shade;
	slab += .062*(1.-smoothstep(1.1,2.6,gap))*bevel;
	slab *= mix(.74,1.,bevel);
	float worn = road + wear + (hue-.5)*11.;
	float paved = 1.-smoothstep(-26.,16.,worn);
	base = mix(base,base*1.055,smoothstep(-32.,6.,worn)*(1.-smoothstep(6.,53.,worn)));
	COLOR = vec4(mix(base,slab,paved*.92),1.);
}
