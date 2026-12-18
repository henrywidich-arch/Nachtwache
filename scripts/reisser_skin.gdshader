shader_type spatial;

varying vec3 rest;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031,0.1099,0.1379));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

float tissue(vec3 p) {
	vec3 i = floor(p);
	vec3 u = smoothstep(vec3(0.0),vec3(1.0),fract(p));
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),u.x),
		mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),u.x),u.y),
		mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),u.x),
		mix(hash(i+vec3(0,1,1)),hash(i+vec3(1)),u.x),u.y),u.z);
}

void vertex() {
	rest = VERTEX;
	VERTEX += NORMAL * (tissue(rest*17.0)-0.5)*0.024;
}

void fragment() {
	float mottling = tissue(rest * 9.0);
	float sinew = tissue(rest*vec3(48,13,48)+mottling*2.7);
	float pores = tissue(rest*125.0);
	float vein = 1.0-smoothstep(0.025,0.095,abs(mottling+0.14*sinew-0.48));
	float wounds = smoothstep(0.5,0.77,mottling*0.68+sinew*0.32);
	vec3 skin = pow(COLOR.rgb,vec3(2.23))*vec3(0.87,0.87,0.84);
	skin *= (0.25+sinew*0.65+pores*0.49);
	skin = mix(skin,vec3(0.086,0.006,0.005)*pores, wounds*0.89);
	ALBEDO = skin*(1.0-vein*0.55);
	ROUGHNESS = 0.69-wounds*0.39+0.08*pores;
	SPECULAR = 0.32;
}
