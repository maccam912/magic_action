shader_type spatial;
render_mode cull_disabled, unshaded;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D district : repeat_disable, filter_linear_mipmap;
uniform vec4 region;
uniform vec3 deep : source_color;
uniform vec3 shallow : source_color;
uniform vec3 crest : source_color;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	vec2 d = vec2(.027,-.017) * TIME;
	float a = texture(grain, p / 18.0 + d*.14).r;
	float b = texture(grain, p * vec2(.054,.125) + d + .035*a).r;
	float c = texture(grain, p * vec2(.095,.22) - d*.67 + .045*b).r;
	float lines = abs(b-c);
	float f = (1.0-smoothstep(.0,.12,lines));
	vec3 col = mix(deep, shallow, smoothstep(.24,.92, a*.72 + b*.14 + c*.14));
	col += crest * f * (.07 + smoothstep(.63,.98,a)*.2);
	col += crest * smoothstep(.8,1.0, (b + c) * .5) * .68;
	vec2 map = (wp.xz-region.xy)*region.zw;
	float coast = textureLod(district, map, 3.9).r;
	float near_wall = textureLod(district, map, 1.65).r;
	col *= max(.12,.48 - coast*.67);
	col += crest * smoothstep(.19,.53,near_wall + (b-.5)*.55)*.225;
	ALBEDO = col;
}
