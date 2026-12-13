// A single opaque draw per rig. Vertex alpha identifies the finish, including
// the three parts a relic can recolour. RGB is linear glTF vertex paint.
shader_type spatial;
render_mode cull_disabled;

uniform float hit : hint_range(0.0, 1.0) = 0.0;
uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform vec4 crown : source_color = vec4(0.0);
uniform vec4 focus : source_color = vec4(0.0);
uniform vec4 mantle : source_color = vec4(0.0);
uniform vec4 charm : source_color = vec4(0.0);
uniform vec4 ailment : source_color = vec4(0.0);

void fragment() {
	vec3 base = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		base = max(vec3(0.0), 1.055 * pow(base, vec3(0.41667)) - 0.055);
	}
	float luminous = float(COLOR.a < 0.4);
	float brass = float(COLOR.a > 0.55 && COLOR.a < 0.75);
	if (COLOR.a < 0.14) {
		base = mix(base, focus.rgb * (0.8 + 1.8 * base.r), focus.a);
	} else if (abs(COLOR.a - 0.88) < 0.04) {
		base = mix(base, mantle.rgb, mantle.a);
	} else if (abs(COLOR.a - 0.32) < 0.04) {
		base = mix(base, charm.rgb, charm.a);
	}
	METALLIC = brass * 0.38;
	ROUGHNESS = 0.81 - brass * 0.48;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float stain = ailment.a * (1.0 - luminous);
	// A restrained rim holds the guardian silhouette through status colours.
	base = mix(base, base * vec3(.82,.74,.70), crown.a * (1.0 - luminous));
	vec3 tinted = ailment.rgb * (0.22 + dot(base, vec3(0.28, 0.53, 0.19)));
	ALBEDO = mix(base, tinted, stain);
	ROUGHNESS *= 1.0 - 0.83 * stain;
	EMISSION = base * (0.11 + edge * 0.39 + luminous * (1.65 + 4.2 * charge));
	EMISSION += crown.rgb * crown.a * (edge * (0.55 + .42 * charge) + .18 * luminous);
	EMISSION += ailment.rgb * (0.26 + edge * 1.23) * stain;
	EMISSION += vec3(0.72, 0.50, 0.42) * hit * (0.58 + edge);
}
