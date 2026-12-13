shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 crest : source_color;

void fragment() {
	vec2 d = vec2(0.0,-.41) * TIME;
	float s = texture(grain, vec2(UV.x * 2., UV.y) + d).r;
	float t = texture(grain, vec2(UV.x, UV.y*.38) + d*.48).r;
	ALBEDO = crest;
	ALPHA = smoothstep(.2,1., s*.4+t*.6) * (.22 + .24*UV.y)
		* smoothstep(.0,.13, min(UV.x,1.-UV.x))
		* (1.0-smoothstep(.885, .987, UV.y + .028*t));
}
