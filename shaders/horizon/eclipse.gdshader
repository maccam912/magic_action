shader_type sky;
render_mode disable_fog;

// Project onto a curved cloud ceiling. Three slices of the same tileable
// stone noise give the cloud banks, edge wisps and embossed silver lining.
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 zenith : source_color;
uniform vec3 air : source_color;
uniform vec3 fire : source_color;
uniform vec3 light_dir;
uniform float phase;
uniform float radius;
uniform int season;

float grain_star(vec2 pin) {
	vec2 cell=floor(pin);
	float value=fract(sin(dot(cell,vec2(76.64,29.43)))*1785.223);
	float crystal=length(fract(pin)-vec2(.5));
	return smoothstep(.974,1.,value)*(1.-smoothstep(.031,.24,crystal));
}

void sky() {
	vec3 ray = EYEDIR;
	float elevation = max(0.,ray.y);
	float delta = distance(light_dir,ray);
	float disk = delta / radius;
	float warm = exp(-delta*3.8);
	vec3 bronze = pow(fire,vec3(1.7)) * 1.4;
	vec3 haze = air * (1.1 + .62*exp(-elevation*6.5));
	vec3 sky = mix(haze,zenith,pow(smoothstep(-.06,.62,elevation),.58));
	sky += bronze * (.69*warm + .21*exp(-elevation*7.));
	// Concentric rays, bright umbra and the very thin burning rim of the disc.
	float theta = atan(ray.y-light_dir.y,ray.x-light_dir.x+.00001);
	float corona = .85 + .095*sin(11.*theta+sin(42.*theta)) + .03*sin(79.*theta);
	float ring = exp(-abs(disk-1.)*4.);
	sky += fire*(corona*exp(-max(disk-1.,0.)*1.6)*.82 + ring*.88 + 4.*exp(-abs(disk-1.)*50.));
	vec3 dark = zenith*.46 + haze*.08 + bronze*(.039+pow(disk,.5)*.028);
	sky = mix(mix(dark,fire*3.,phase),sky,smoothstep(.95,1.,disk));
	// The Cistern is below a second moon and a thin boreal curtain.
	if (season==3) {
		float bite=distance(light_dir+vec3(-.033,.012,.0),ray)/radius;
		sky*=mix(.15,.52,exp(-elevation*8.));
		vec2 az=ray.xy/max(.28,abs(ray.z));
		float curtain=texture(grain,vec2(az.x*3.,az.y*.08)).r;
		float arc=.133+.042*sin(az.x*6.4)+.009*sin(az.x*19.);
		float belt=exp(-abs((az.y-arc)*18.))*smoothstep(-.15,.5,az.x);
		sky+=vec3(.12,.95,.62)*(.18+curtain*.76)*belt;
		sky+=vec3(.13,.35,.69)*exp(-abs(az.y-arc-.042)*18.)*curtain;
		sky+=fire*grain_star(az*70.)*1.45;
		sky=mix(sky,fire*1.9,1.-smoothstep(.96,1.,disk));
		sky=mix(zenith+haze*.072,sky,smoothstep(.964,1.,bite));
	}
	// The glass sky scatters the eclipse into two concentric halos.
	if (season==4) {
		float chroma=abs(disk-2.58);
		sky+=vec3(.24,.36,.69)*exp(-chroma*77.)+vec3(.47,.16,.22)*exp(-abs(disk-2.62)*63.);
		sky+=fire*.51*exp(-abs(disk-2.25)*46.);
	}

	vec2 p = (ray.xz / (.21+elevation)) * .41;
	p.y += phase+float(season)*.37;
	if (season==2) p*=vec2(.54,1.34);
	if (season==5) p*=vec2(.74,1.6);
	float billow = texture(grain,p*.53).r;
	float curl = texture(grain,p*1.9+billow*.054).r;
	vec3 mist = texture(grain,p*3.4+curl*.079).rgb;
	float rolls = (billow*.66+curl*.28+mist.r*.18);
	float gap = smoothstep(.6,3.2,disk);
	rolls -= (1.-gap)*.33;
	float coverage = smoothstep(.39,.68,rolls) * smoothstep(.0,.042,elevation);
	float edge = (1.-smoothstep(.46,.78,rolls)) * (.37+.63*mist.b);
	vec3 lining = mix(haze*1.65,bronze*2.,.28+warm);
	vec3 clouds = mix(zenith*.38,air*.43,clamp(.21+curl*.51+mist.b*.36,0.,1.));
	clouds += lining*(edge*.8+.14*warm + max(.0,mist.b-.56)*.42);
	clouds += haze*.32*exp(-elevation*5.);
	if (season==2) {
		clouds*=mix(vec3(.86,.41,.31),vec3(.13,.065,.14),smoothstep(.48,.91,rolls));
		coverage=smoothstep(.3,.64,rolls)*smoothstep(.08,.21,elevation);
	} else if (season==3) {
		clouds*=.32;
		coverage*=.41;
	}
	sky = mix(sky,clouds,coverage*.91);
	COLOR = mix(air*.65,sky,smoothstep(-.08,.045,ray.y));
}
