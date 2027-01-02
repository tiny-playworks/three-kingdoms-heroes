shader_type canvas_item;
render_mode unshaded;
uniform sampler2D mountain : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D trail : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D terrace : source_color, filter_linear;
varying vec2 ground;

void vertex() {
	ground = VERTEX;
}

float edge(vec2 p, vec2 center, vec2 extent) {
	vec2 q = abs(p-center)-extent;
	return max(q.x,q.y);
}

void fragment() {
	vec2 xy = ground-vec2(3400.,1700.);
	vec2 uv = xy*vec2(1.,1.45);
	vec2 p = vec2(xy.y+xy.x*.5,xy.y-xy.x*.5);
	vec3 rock = texture(mountain,uv/532.).rgb;
	vec3 dust = texture(earth,uv/455.).rgb;
	vec3 sand = texture(trail,uv/399.).rgb;
	vec3 bed = texture(soil,uv/350.).rgb;
	float r = edge(p,vec2(890.,0.),vec2(1000.,180.));
	float w = edge(p,vec2(-520.,0.),vec2(520.,116.));
	float e = edge(p,vec2(0.,-520.),vec2(116.,520.));
	float court = min(edge(p,vec2(-1040.,0.),vec2(350.)),min(edge(p,vec2(0.,-1040.),vec2(350.)),edge(p,vec2(1100.,-85.),vec2(350.,265.))));
	float noise = (rock.r-.47)*38.+(dust.g-.52)*40.+sin(uv.x*.021+uv.y*.018)*5.;
	float path = min(r+57.,min(w,e)+46.);
	float wilderness = smoothstep(-42.,38.,min(min(r,min(w,e)),court)+noise);
	vec3 base = mix(dust,rock*vec3(.80,.91,.8),wilderness);
	base = mix(base,sand,1.-smoothstep(-32.,32.,path+noise));
	// Subtle worn earth shoulder along the three trails so embedded stones sit flush.
	float shoulder = 1. - smoothstep(-10., 46., abs(path + noise * 0.45));
	base = mix(base, mix(dust, rock * vec3(.78,.84,.76), 0.35), shoulder * 0.22);
	base = mix(base,bed,.62*(1.-smoothstep(-28.,36.,edge(p,vec2(220.,-1040.),vec2(66.,100.))+noise*.36)));
	// Use only the top stone courses of the existing terrace. The cliff,
	// baked stairs and distant backdrop do not cross the three paths.
	vec2 top = (ground-vec2(3400.,1542.))+vec2(800.,452.);
	float rim = edge(p,vec2(-158.),vec2(296.));
	vec3 stone = texture(terrace,top/vec2(1600.,900.)).rgb;
	base = mix(base,stone,1.-smoothstep(-32.,4.,rim+noise*.45));
	COLOR = vec4(base,1.);
}
