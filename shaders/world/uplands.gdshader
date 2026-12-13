shader_type spatial;
// Raised riverbanks and fallen flagstones share a low-res trail mask. The
// breakup and micro-normal layers stay in world metres as the map grows.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D cobbles : repeat_enable, filter_linear_mipmap;
uniform sampler2D district : repeat_disable, filter_linear_mipmap;
uniform vec4 region;
uniform vec3 turf : source_color;
uniform vec3 ash : source_color;
uniform vec3 loam : source_color;
uniform vec3 verge : source_color;
uniform vec3 fissure : source_color;
uniform float damp;
uniform float paving;
uniform float heat;
uniform vec4 participants[9];
uniform int actor_count;
varying vec3 wp;
varying float contact;

void vertex() {
	wp = VERTEX;
	contact = 0.;
	// Diffuse contact at the feet supplements the sun's shadow map.
	vec2 to_hero = wp.xz - participants[0].xz;
	if (dot(to_hero,to_hero)<484.) {
		for (int i=0; i<actor_count; i++) {
			vec2 d = (wp.xz - participants[i].xz)/participants[i].w;
			contact = max(contact,1.-dot(d,d)*.48);
		}
	}
}

void fragment() {
	vec2 p = wp.xz;
	vec2 mask_uv = (p - region.xy) * region.zw;
	vec4 stamp = texture(district, mask_uv);
	vec4 soft = textureLod(district, mask_uv, 2.8);
	vec4 detail = texture(grain, p * .22);
	vec4 cracks = texture(grain, p.yx * .078);
	vec4 tile = texture(cobbles, mat2(vec2(.91,.414),vec2(-.414,.91)) * p * .096);
	float cloud = texture(grain, p * .019 + TIME * vec2(.0038,.0024)).r;
	float drift = texture(grain, p * .031 - .05).r;
	float line = .23*soft.b + .77*stamp.b;
	float d = (cracks.r-.49)*.60 + (detail.r-.48)*.27 + .22*(drift-.5);
	float exposed = smoothstep(.05,.55,line + d);
	float boundary = smoothstep(.635, .998, soft.r);
	float wear = .43 + .39 * (cracks.r - .5) + (.45-drift) * .39;
	float built = smoothstep(.23,.45,line*.75 + paving - wear + d*.22) * boundary;
	float chip = smoothstep(.31,.70,tile.a + .12*detail.r);
	float bush = clamp(1.-exposed+.43*stamp.g,0.,1.);
	float glint = smoothstep(.54,.89,cracks.r*.66 + .40*detail.r + stamp.b*.12) * damp;
	float rim = (1.-boundary) * (.43 + cracks.r * .38);
	float dusk = smoothstep(.26,.8,cloud);
	vec3 soil = mix(loam, ash, .3*cracks.r + chip*.46);
	vec3 stems = mix(turf, verge, smoothstep(.12,.96, drift + d));
	vec3 ground = mix(soil, stems, bush*(.41+.46*detail.r));
	ground *= (detail.r * .61 + cracks.r*.33 + .55) * (.73 + .87*tile.a);
	ground = mix(ground, ash * (.14 + 1.55*tile.r) * (.73+.43*detail.r), built);
	ground = mix(ground, mix(ash * .64, turf, .6), rim);
	ground *= (1.-stamp.g*.93) * (1.-.27*glint);
	ground *= mix(vec3(.57,.67,.78),vec3(1.03,1.02,1.),dusk);
	ALBEDO = ground * mix(.32,.63,boundary) * (1.-.56*contact);
	ROUGHNESS = .91 - .58*glint - .16*built;
	SPECULAR = .28 + .28*glint;
	vec2 n = detail.gb-.5;
	vec2 groove = mat2(vec2(.91,-.414),vec2(.414,.91)) * (tile.gb-.5);
	vec2 bump = n*.43 + groove*(.12+.59*built);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(bump.x,.0,bump.y) * (1.-.67*glint));
	EMISSION = heat * fissure * (1.-cracks.a) * smoothstep(.4,.7,detail.r) * (1.-built*.64) * 2.2;
}
