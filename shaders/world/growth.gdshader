shader_type spatial;
// UV.x = wind amplitude, UV.y = emissive tint. Wind travels in pulses
// through neighbouring tufts, following the same gust over long slopes.
render_mode cull_disabled, diffuse_lambert_wrap, world_vertex_coords;
varying float sparkle;

void vertex() {
	vec3 p = VERTEX;
	float t = TIME * 1.67;
	float gust = sin(dot(p.xz,vec2(.34,.21))-t)*.44+.56;
	// Loose leaves spiral down at different speeds. Bury the start of
	// the loop in the turf and taper the top away to avoid a visible jump.
	if (UV.x<0.) {
		vec3 base = MODEL_MATRIX[3].xyz;
		float phase = fract(TIME*(.123-.018*UV.x) + dot(base.xz,vec2(.07,.29)) + UV.x*.31);
		float spin = dot(base.xz,vec2(.06,.9)) + phase*14.;
		vec3 blade = p-base;
		blade.xy = mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin))) * blade.xy;
		p = base + blade * smoothstep(.0,.19,phase);
		p.y += 5.5-6.24*phase;
		p.xz += vec2(phase*2.7,sin(spin*.5)*.77);
	}
	float bend = sin(t*1.81 - dot(p.xz,vec2(1.04,.45))) * (.05+.18*gust);
	p.xz += vec2(.65*.19+gust*.19+bend,.37*bend)*max(.0,UV.x);
	VERTEX = p;
	sparkle = UV.y*(.72+.28*gust);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	SPECULAR = .13;
	ROUGHNESS = .92;
	EMISSION = COLOR.rgb * sparkle;
}
