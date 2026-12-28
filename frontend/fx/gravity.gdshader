shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform float elapsed = -1.0;
uniform float horizon = 0.0;

// 铜褐暗部、琥珀中间色、浅金高光。色阶固定，避免缩放时产生零散亮斑。
vec3 metal(float v) {
	if (v < 0.080) return vec3(0.095,0.068,0.093);
	if (v < 0.155) return vec3(0.152,0.095,0.136);
	if (v < 0.235) return vec3(0.267,0.136,0.149);
	if (v < 0.315) return vec3(0.410,0.194,0.138);
	if (v < 0.406) return vec3(0.576,0.303,0.125);
	if (v < 0.515) return vec3(0.757,0.462,0.140);
	if (v < 0.642) return vec3(0.894,0.627,0.192);
	if (v < 0.765) return vec3(0.974,0.773,0.277);
	if (v < 0.920) return vec3(1.000,0.861,0.420);
	if (v < 1.085) return vec3(1.000,0.917,0.605);
	return vec3(1.000,0.964,0.752);
}

vec4 accretion(vec2 pos, float core, float t, float reflection) {
	// 每个色块占 3×3 渲染像素。中心保持圆形，外缘逐渐倾斜。
	vec2 px = (floor(pos/1.5)+vec2(0.5,0.5))*1.5;
	float r0 = length(px)/core;
	float tilt = 0.24-0.16*smoothstep(0.07,0.94,t);
	float cs = cos(tilt);
	float sn = sin(tilt);
	vec2 disk = vec2(cs*px.x+sn*px.y,-sn*px.x+cs*px.y)/core;
	disk.y *= 1.0+0.62*(1.0-exp(-0.90*max(0.0,r0-1.0)));
	float d = length(disk);
	float a = atan(disk.y,disk.x);
	float slide = 3.00*t+0.85*t*t+0.84*smoothstep(0.85,1.01,t);
	float spin = a+slide;
	float x = max(0.0,d-1.0);
	float h = (1.0-cos(a+0.43))*0.5;
	float key = h*h;
	float fade = smoothstep(0.01,0.092,t)*smoothstep(0.7,4.2,core);
	// 缩小至几像素时，把密集的细纹过渡成整块暗金色，避免闪烁。
	float detail = smoothstep(10.0,29.0,core);
	// 两条旋臂围绕同一中心卷入，边缘的亮线与暗纹以不同角速度滑动。
	float bend = 0.135*sin(3.0*spin-2.7*x)+0.055*sin(7.0*spin-5.2*x-3.1*t);
	bend += 0.08*sin(a+1.1*slide-1.2*x);
	float flow = spin-0.92*x-1.20*log(max(1.0,d))+bend+0.82;
	float crest = cos(2.0*flow);
	float arm = smoothstep(-0.40,0.91,crest);
	float ridge = smoothstep(0.77,1.0,crest);
	float ripple = sin(4.0*a-5.1*x+6.9*t)+0.37*sin(8.0*a+2.3*x+4.2*t);
	float eddy = sin(5.0*flow-1.2*x+1.1*t+0.51*sin(3.0*a-3.2*x+2.0*t));
	float silk = 0.5+0.5*cos(6.0*flow+0.95*eddy-2.0*x-2.8*t);
	float fold = 0.5+0.5*sin(9.0*flow-2.4*x+0.52*eddy+3.5*t+0.77*ripple);
	float streak = mix(0.32,smoothstep(0.53,0.98,silk),detail);
	float fine = detail*smoothstep(0.62,0.98,fold);
	// 受光侧较宽，远侧保留暗金轮廓。外侧逐层断开，留出能看见棋盘的间隙。
	float spread = 1.0-smoothstep(1.45,4.22,d+0.18*sin(3.0*flow));
	float bulk = exp(-1.24*x)*(0.090+0.514*key);
	float tone = bulk+spread*(0.073+arm*(0.19+0.090*h)+ridge*0.084+0.048*eddy);
	tone += (0.370*streak+0.154*fine)*(0.4+0.6*arm)*(0.77+0.23*h);
	// 分段的窄金边沿着旋臂扫过，暗纹始终跟随本体，外侧不额外撒点。
	float channel = sin(2.0*flow+0.42*eddy+0.26*ripple+0.30*sin(6.0*a-3.5*x+5.3*t));
	float ribbon = 1.0-smoothstep(0.06,0.45,abs(channel));
	float gleam = smoothstep(0.04,0.96,0.49+0.39*sin(3.0*a+1.4*x+4.5*t)-0.22*ripple);
	tone += ribbon*arm*(0.205+0.385*gleam)*smoothstep(0.09,0.34,x)*(0.6+0.4*detail);
	tone += 0.120*ripple*spread*arm;
	tone += 0.128*exp(-4.0*x)+0.25*reflection;
	float bridge = spread*0.74+0.56*arm+0.26*streak+0.08*fine+0.07*eddy;
	float mask = smoothstep(0.47,0.73,bridge)*(1.0-smoothstep(3.12,4.14,d+0.17*eddy-0.18*arm));
	float opacity = max(1.0-smoothstep(1.73,3.07,d),mask);
	float veil = 0.72*spread;
	vec3 gold = mix(vec3(0.083,0.046,0.058),metal(tone),opacity);
	// 内沿最亮的一道光向右渐暗，视界内部保留纯净的深黑。
	float edge = length(px)-core;
	float arc = 1.0-smoothstep(0.0,0.91,abs(edge-1.12)/(2.1+3.8*key));
	gold = mix(gold,metal(0.69+0.50*h),arc);
	if (edge < 0.0) gold = vec3(0.024,0.015,0.035);
	return vec4(gold,max(veil,opacity)*fade);
}

// 只提亮暗色格缝，不给宝石染色。
float grid_rim(vec2 pos, vec3 tint) {
	vec2 tile = abs(fract(pos/46.0+vec2(0.5,0.5))-vec2(0.5,0.5))*46.0;
	float dark = 1.0-smoothstep(0.082,0.15,max(tint.r,max(tint.g,tint.b)));
	return (1.0-smoothstep(0.34,1.46,min(tile.x,tile.y)))*dark;
}

// 以棋盘中心为原点，按逻辑像素反向采样。外缘保持原位，越靠近核心旋转越快。
void fragment(){
	vec2 p = (UV - vec2(0.5,0.5)) * 390.0;
	float r = length(p);
	COLOR = texture(TEXTURE, UV);
	if (elapsed >= 0.0 && r < 183.0) {
		float t = elapsed;
		float edge = 1.0 - smoothstep(148.0,183.0,r);
		float inward = 1.0 - smoothstep(24.0,184.0,r);
		// 采样角只向前走。收尾改变的是两层棋盘的可见度，不把角度退回零。
		float force = smoothstep(0.0,0.255,t);
		float collapse = smoothstep(0.88,1.01,t);
		float sweep = t+0.096*smoothstep(8.0,152.0,r);
		float restore = smoothstep(0.975,1.073,sweep);
		float twist = (0.82+1.74*smoothstep(0.09,0.925,t)+0.30*collapse)*inward*sqrt(inward)*force;
		float c = cos(twist);
		float s = sin(twist);
		vec2 ray = vec2(c*p.x - s*p.y, s*p.x + c*p.y) / max(r,0.001);

		// 旧格线继续向内收，直到被平整的棋盘覆盖。
		float radius = r + (33.0+12.0*collapse)*force*inward*smoothstep(0.0,66.0,r);
		float pulse = clamp((t-0.949)/0.265,0.0,1.0);
		float w = (r-183.0*pulse)/20.0;
		float wave = sin(pulse*3.14159265)*exp(-w*w*0.76)*edge*smoothstep(0.0,27.0,r);
		float front = (r-176.0*smoothstep(0.0,0.47,t))/25.0;
		radius += 11.0*front*exp(-front*front)*edge*force;
		vec2 source = ray * clamp(radius,0.0,182.99);
		vec2 uv = vec2(0.5,0.5) + source/390.0;
		vec4 ink = texture(TEXTURE, uv);

		float rim = grid_rim(source,ink.rgb);
		float stretch = force * (1.0-smoothstep(47.0,179.0,r))*(1.0-smoothstep(0.880,0.996,t));
		ink.rgb += mix(vec3(0.11,0.085,0.18),vec3(0.65,0.37,0.10),inward)*stretch*rim;
		// 外圈先露出，中心最后露出。余波只沿半径传播，格线方向始终不变。
		if (restore > 0.0) {
			vec2 flat_pos = p/max(r,0.001)*clamp(r+21.0*w*wave,0.0,182.99);
			vec2 flat_uv = vec2(0.5,0.5)+flat_pos/390.0;
			vec4 settled = texture(TEXTURE, flat_uv);
			float border = grid_rim(flat_pos,settled.rgb);
			settled.rgb += vec3(0.52,0.33,0.13)*wave*(0.11+border);
			// 先把旧缝隐入格面，再显出直线，避免两套格缝相互交叉。
			vec3 face = vec3(0.092,0.088,0.126);
			ink.rgb = mix(ink.rgb,face,smoothstep(0.0,0.57,restore));
			ink.rgb = mix(ink.rgb,settled.rgb,smoothstep(0.43,1.0,restore));
		}
		// 视界边缘映出背面宝石的倒像，压成一条沿圆周移动的细弧。
		float reflection = 0.0;
		float arc = (r-horizon-2.0)/max(1.0,horizon*0.32);
		if (arc > 0.0 && arc < 1.0 && horizon > 18.0) {
			float distance_behind = 174.0-111.0*arc;
			float roll = twist+0.42*arc+0.83*t;
			vec2 back = vec2(cos(roll)*ray.x-sin(roll)*ray.y,sin(roll)*ray.x+cos(roll)*ray.y);
			vec2 mirror_uv = vec2(0.5,0.5)-back*(distance_behind/390.0);
			vec3 reflected = texture(TEXTURE, mirror_uv).rgb;
			float band = sin(3.14159265*arc)*force*smoothstep(18.0,45.0,horizon);
			vec3 tint = max(reflected-vec3(0.075,0.075,0.090),vec3(0.0,0.0,0.0));
			reflection = band*max(tint.r,max(tint.g,tint.b));
		}
		// 棋盘先被拉弯，金色旋臂在其上绕行。字母仍然独立绘制。
		if (horizon > 0.5 && r < 4.88*horizon+2.0) {
			vec4 disk = accretion(p, horizon, t, reflection);
			ink.rgb = mix(ink.rgb,disk.rgb,disk.a);
		}
		COLOR = ink;
	}
}
