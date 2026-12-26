// CRT Lite (Dimension Almios, MIT) 与 Minimal CRT (blitpxl, CC0) 的曲面与采样思路。
// 细横纹与缓慢移动的亮度波叠加，避免强光扫过整个棋盘。
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D picture : hint_screen_texture, filter_linear, repeat_disable;
uniform float curve : hint_range(0., 0.08) = 0.022;
uniform float line_pitch : hint_range(3., 12.) = 5.46;
uniform float line_depth : hint_range(0., 0.2) = 0.084;
uniform float shift : hint_range(0., 1.5) = 0.59;

// 屏幕像素坐标参与散列，避免整行亮度一起改变。
float grain(vec2 pos, float frame) {
    vec3 v = fract(vec3(pos, frame) * vec3(.1031, .1137, .0973));
    v += dot(v, v.yzx + 19.19);
    return fract((v.x + v.y) * v.z) - .5;
}

void fragment(){
    vec2 centered = SCREEN_UV * 2.0 - vec2(1.);
    vec2 bent = centered * (vec2(1.) + curve * centered.yx * centered.yx);
    vec2 coord = bent * .5 + .5;
    vec2 px = SCREEN_PIXEL_SIZE;
    vec2 edge = (abs(bent)-1.)*.5/px + vec2(24.);
    float mask = 1. - smoothstep(23., 25., length(max(edge, vec2(0.))));

    // 像素边缘稍微扩散，保留数字和矿石切面的轮廓。
    vec2 dx = vec2(px.x,0.) * shift * (.65 + .30*dot(centered,centered));
    vec3 base = texture(picture,coord).rgb;
    vec3 left = texture(picture,coord-dx).rgb;
    vec3 right = texture(picture,coord+dx).rgb;
    vec3 spread = (texture(picture,coord+px).rgb + texture(picture,coord-px).rgb
      + texture(picture,coord+vec2(px.x,-px.y)).rgb + texture(picture,coord-vec2(px.x,-px.y)).rgb)*.25;
    vec3 rgb = mix(base, vec3(right.r,left.g,right.b),vec3(.86,.85,.58));
    rgb = mix(rgb,spread,.28) + max(spread-.50,vec3(0.))*.055;

    // 各通道的亮区略微错开，宽亮部之间用柔和的暗部过渡。
    float row = mix(SCREEN_UV.y,coord.y,.32) / (px.y * line_pitch);
    float clock = TIME;
    float travel = row - clock*.48 + .11*sin(row*.074 - clock*1.15);
    vec3 distance_to_beam = abs(fract(row + vec3(.39,.60,.50)) - .5);
    vec3 beam = 1. - smoothstep(vec3(.02),vec3(.46),distance_to_beam);
    float light = dot(base,vec3(.25,.65,.10));
    float depth = line_depth * (1.32 - .75 * light);
    vec3 stripe = (beam-.48)*.69;
    // 一层固定的荧光点打底，第二层细线以每秒约半格的速度向下漂移。
    stripe += .215*cos(6.2831853*travel) + .075*sin(row*.37-clock*2.5);
    rgb *= 1. + stripe*depth;

    // 在同一条亮带内保留极浅的荧光点纹理。
    float dots = cos(coord.x / px.x * 2.0943951);
    rgb *= 1. + .012 * dots * beam;
    float radius = dot(centered*centered,centered*centered);
    rgb *= 1.027 - .076 * radius;
    float speck = grain(floor(FRAGCOORD.xy), floor(TIME * 24.));
    rgb += speck * (.004 + .004 * light);
    COLOR = vec4(mix(vec3(.017,.018,.023),rgb,mask),1.);
}
