shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 mist : source_color;
varying vec2 world_uv;
void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	world_uv = center.xz*.133;
	VERTEX.x += .16 * sin(.3*TIME + world_uv.x);
	VERTEX.y += .13 * sin(.38*TIME + world_uv.y);
}
void fragment() {
	vec2 q = UV*2.-1.;
	float edge = max(.0,1.-dot(q,q));
	float n = texture(grain, world_uv + UV*vec2(.92,.6) - vec2(.03,.007)*TIME).r;
	ALBEDO = mist;
	ALPHA = edge * edge * smoothstep(.18,.68,n) * .24;
}
