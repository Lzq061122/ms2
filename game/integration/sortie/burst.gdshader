shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_add;

uniform float age = 0.0;
uniform float seed = 0.0;
varying vec3 location;

float hash(vec3 p) {
	p = fract(p*.1031);
	p += dot(p, p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

float noise3(vec3 q) {
	vec3 cell = floor(q);
	vec3 w = smoothstep(vec3(0.),vec3(1.),fract(q));
	vec3 u = vec3(1,0,0);
	vec3 v = vec3(0,1,0);
	vec3 z = vec3(0,0,1);
	return mix(mix(mix(hash(cell),hash(cell+u),w.x),mix(hash(cell+v),hash(cell+u+v),w.x),w.y),
		mix(mix(hash(cell+z),hash(cell+z+u),w.x),mix(hash(cell+z+v),hash(cell+u+v+z),w.x),w.y),w.z);
}

void vertex() {
	location = VERTEX*2.;
	float wobble = noise3(location*3.+seed+age*2.);
	VERTEX *= 1.25+1.2*wobble;
}

void fragment() {
	vec3 q = location*(3.+age*2.)+seed-age*1.3;
	float turbul = noise3(q)*.51+noise3(q*2.3)*.32+noise3(q*5.9)*.17;
	float glow = clamp(turbul*1.6+dot(NORMAL,VIEW)*.21-age*1.12,0.,1.);
	ALBEDO = mix(vec3(.73,.029,.005),vec3(1.,.55,.08),glow);
	EMISSION = mix(ALBEDO,vec3(1.,.98,.67),smoothstep(.64,.96,glow))*glow*3.;
	ALPHA = smoothstep(.02,.45,glow)*(1.-age);
}
