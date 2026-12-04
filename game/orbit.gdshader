shader_type sky;

float hash(vec3 p) {
	p = fract(p * 0.3194 + vec3(0.19, 0.83, 0.53));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 field = d * 260.0;
	vec3 lattice = floor(field);
	float star_seed = hash(lattice);
	vec3 star_offset = vec3(hash(lattice + vec3(12.0)), hash(lattice + vec3(26.0)), hash(lattice + vec3(45.0))) * 0.58 + 0.21;
	float star = (1.0 - smoothstep(0.032, 0.21, length(fract(field) - star_offset))) * step(0.963, star_seed);
	vec3 base = vec3(0.0028, 0.006, 0.013);
	float lane = exp(-abs(dot(d, normalize(vec3(0.26, 0.81, 0.27)))) * 8.5);
	base += vec3(0.006, 0.013, 0.021) * lane;
	base += mix(vec3(0.44, 0.68, 1.0), vec3(1.0, 0.80, 0.62), star_seed) * star * (0.8 + lane);
	vec3 planet_center = normalize(vec3(-0.49, -0.58, -0.89));
	float radial = length(d - planet_center);
	float planet_mask = 1.0 - smoothstep(0.460, 0.465, radial);
	float atmosphere = exp(-abs(radial - 0.460) * 55.0) * smoothstep(0.18, 0.88, -d.x - d.z);
	float contour = sin(d.x * 19.0 + d.y * 41.0 + sin(d.z * 31.0) * 1.5) * 0.5 + 0.5;
	vec3 planet = mix(vec3(0.009, 0.025, 0.047), vec3(0.030, 0.071, 0.103), contour * 0.46 + 0.3);
	planet *= 0.55 + smoothstep(0.1, 0.7, 0.62 - abs(d.x + 0.42));
	base = mix(base, planet, planet_mask);
	base += vec3(0.025, 0.082, 0.130) * atmosphere;
	COLOR = base;
}
