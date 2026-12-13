shader_type spatial;
// UV stores material attributes: forged metal and luminous power. A negative
// second component marks foliage and cloth, whose tips flex in the wind.
render_mode cull_disabled;
uniform sampler2D leaves : repeat_enable, filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 caustic : source_color;
uniform vec3 moss : source_color;
uniform vec4 participants[9];
uniform int actor_count;
uniform float damp = 0.75;
varying vec3 wp;
varying float clearance;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV.y < 0.0) {
		VERTEX.x -= UV.y * (0.083 * sin(TIME*1.9 + wp.x + wp.z) + 0.048 * sin(TIME + wp.z*2.0));
	}
	// Open a sightline to the hero through trunks, roofs and overhanging
	// boughs. The cut follows the camera in both overhead and vista views.
	vec3 hero = participants[0].xyz + vec3(0,1.,0);
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	vec3 axis = normalize(eye - hero);
	vec3 v = wp-hero;
	float forward = dot(v,axis);
	float vista = 1.-smoothstep(.42,.66,axis.y);
	float radius = 0.59*max(forward-1.65,0.)*vista;
	clearance = max(length(v-forward*axis)-radius, 3.94-1.57*forward);
	clearance = min(clearance, distance(eye,wp)-5.25);
	clearance = max(clearance,2.15-1.85*v.y);
	// Also protect each foe individually. Project onto their sightline
	// and taper the width with distance to preserve the surrounding trees.
	if (dot(v,v)<625. && forward>-11.) {
		for (int i=1; i<actor_count; i++) {
			vec4 unit = participants[i];
			vec3 ray = eye-unit.xyz-vec3(0.,unit.w,0.);
			vec3 q = wp-eye;
			float t = -dot(q,ray)/max(.1,dot(ray,ray));
			if (t>=.96) continue;
			float away = length(q+t*ray)/max(.12,t);
			float gap = max(away/unit.w, (t-.84)*22.);
			clearance = min(clearance,gap);
		}
	}
}

void fragment() {
	if (clearance<2.4) {
		float dither = fract(52.982 * fract(dot(FRAGCOORD.xy,vec2(.06711,.005839))));
		if (dither > smoothstep(1.56,2.4,clearance)) discard;
	}
	vec2 p = wp.xz + wp.y * vec2(0.73, -0.73);
	vec4 rock = texture(grain, p / 6.2);
	float cloud = texture(grain, p.yx / 19.0).r;
	float shade = texture(grain, p.yx / 44.0 + vec2(.003,.0018)*TIME).r;
	float metal = UV.x;
	float lum = max(UV.y, 0.0);
	float slick = smoothstep(0.51, 0.86, cloud * 0.84 + rock.r * 0.28) * damp;
	float age = (1.0 - metal) * clamp(1.0 - lum + min(UV.y, 0.0), 0.0, 1.0);
	vec3 color = COLOR.rgb;
	color *= mix(1.0, (0.50 + 0.64*rock.r + 0.34*cloud) * (.33+.67*rock.a), age);
	color = mix(color, moss, smoothstep(.54, .73, rock.r - cloud * 0.29) * age * .53);
	if (UV.y<0. && UV.x<.05) {
		vec2 leaf = texture(leaves,vec2(wp.x,.68*wp.z-.74*wp.y)*.31).rg;
		if (leaf.g<min(-UV.y*.28,.39)) discard;
		color *= .46+leaf.r*1.27;
		slick = .0;
	}
	vec3 ambient = mix(vec3(.64,.77,1.), vec3(1.), smoothstep(.2,.74,shade));
	color *= (0.57 + .43*smoothstep(.17,.89,shade))*ambient;
	color *= mix(.83,.98,metal) * mix(.25,1.,smoothstep(-4.8,.1,wp.y));
	ALBEDO = color * (1.0 - age * slick * .3);
	ROUGHNESS = mix(.89 - slick*.52, .4, metal);
	METALLIC = metal * .62;
	vec2 grit = rock.gb - 0.5;
	vec3 bumped = vec3(grit.x, dot(grit, vec2(.73, -.73)), grit.y);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * bumped * mix(.22, .44, age) * (1.0-.68*slick));
	float under = 1.0 - smoothstep(-5.5,-1.0,wp.y);
	float ripple = .5 + .5*sin(4.6*wp.y + rock.r*7. + cloud*6. + TIME*1.78);
	EMISSION = COLOR.rgb * lum + color * clamp(-UV.y*.058,0.,.063) + caustic * under * (.019 + .027*ripple*ripple);
}
