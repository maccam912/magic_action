shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform float floating = 0.;
uniform float fire = 0.;

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	VERTEX.y += floating * sin(TIME*1.3 + p.x + p.y) * 0.82;
	VERTEX.x += floating * sin(TIME*0.74 + p.z*0.89 + p.x*.32) * 0.94;
	COLOR.rgb *= (1.0 + sin(p.x*3.4 + p.z + TIME*(2.2 + fire*9.0)) * (floating*.93 + fire*.13));
}

void fragment() {
	float r = max(0., 1.-length(UV*2.-1.0));
	ALBEDO = COLOR.rgb;
	ALPHA = r*r*r * COLOR.a;
}
