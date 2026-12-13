shader_type spatial;
// UV stores material attributes: forged metal and luminous power. Negative
// power marks foliage, whose tips are free to move with the wind.
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D district : repeat_disable, filter_linear_mipmap;
uniform vec4 region;
uniform vec3 caustic : source_color;
uniform vec3 moss : source_color;
uniform float damp = 0.75;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV.y < 0.0) {
		VERTEX.x -= UV.y * (0.065 * sin(TIME*1.9 + wp.x + wp.z) + 0.048 * sin(TIME + wp.z*2.0));
	}
}

void fragment() {
	vec2 p = wp.xz + wp.y * vec2(0.73, -0.73);
	vec4 rock = texture(grain, p / 8.0);
	float cloud = texture(grain, p.yx / 19.0).r;
	vec2 map = (wp.xz-region.xy)*region.zw;
	vec2 footprint = textureLod(district, map, 3.2).rg;
	float contact = textureLod(district, map, 0.0).g;
	float outer = smoothstep(.28,.99,footprint.r);
	float shade = texture(grain, p.yx / 44.0 + vec2(.003,.0018)*TIME).r;
	float metal = UV.x;
	float lum = max(UV.y, 0.0);
	float slick = smoothstep(0.51, 0.86, cloud * 0.84 + rock.r * 0.28) * damp;
	float age = (1.0 - metal) * clamp(1.0 - lum + min(UV.y, 0.0), 0.0, 1.0);
	vec3 color = COLOR.rgb;
	color *= mix(1.0, (0.60 + 0.56*rock.r + 0.25*cloud) * rock.a, age);
	color = mix(color, moss, smoothstep(.62, .88, rock.r - cloud * 0.45) * age * .44);
	float falloff = mix(.53,1.,outer) * (1. - contact*.86 - footprint.g*.09);
	float relief = mix(falloff,1.,smoothstep(.0,1.42,wp.y));
	vec3 ambient = mix(vec3(.64,.77,1.), vec3(1.), smoothstep(.2,.74,shade));
	color *= (0.42 + .58*smoothstep(.17,.89,shade))*ambient;
	color *= relief * mix(.64,.98,metal) * mix(.33,1.,smoothstep(-2.2,.08,wp.y));
	ALBEDO = color * (1.0 - age * slick * .3);
	ROUGHNESS = mix(.89 - slick*.52, .4, metal);
	METALLIC = metal * .62;
	vec2 grit = rock.gb - 0.5;
	vec3 bumped = vec3(grit.x, dot(grit, vec2(.73, -.73)), grit.y);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * bumped * mix(.22, .44, age) * (1.0-.68*slick));
	// Faint reflected light picks out submerged masonry on the south wall.
	float under = 1.0 - smoothstep(-3.72,-.16,wp.y);
	float ripple = .5 + .5*sin(4.6*wp.y + rock.r*7. + cloud*6. + TIME*1.78);
	EMISSION = COLOR.rgb * lum + caustic * under * (.019 + .027*ripple*ripple);
}
