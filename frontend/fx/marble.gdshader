// 由 Gerardo LCDF 的 Warped Rotating Liquid Stripes (MIT) 的正弦扭曲思路改写。
// 保留原来的三处漩涡与朱砂、暗红、烟紫色带。
shader_type canvas_item;
render_mode unshaded;

vec2 turn(vec2 point, float a) {
    return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a))) * point;
}
void fragment() {
    vec2 p = (floor(UV * vec2(640.,432.)) + .5) / 432. - vec2(.69,.49);
    // 让纹理沿各自的流向卷动。36 秒闭环，固定亮度，不移动前景。
    float t = TIME * (6.2831853 / 36.);
    vec2 st = vec2(sin(t),sin(2.*t));
    p += .028 * vec2(st.x,st.y) + .013 * vec2(sin(3.*t),sin(4.*t));
    vec2 a1 = p - vec2(-.585,.19);
    vec2 a2 = p - vec2(.66,-.16);
    vec2 a3 = p - vec2(.12,-.45);
    p += turn(a1, (3.35+.84*st.y)*exp(-19.0*dot(a1,a1))) - a1;
    p += turn(a2, (-3.65+.69*sin(3.*t))*exp(-14.0*dot(a2,a2))) - a2;
    p += turn(a3, (3.5-.78*st.y)*exp(-24.0*dot(a3,a3))) - a3;
    p = turn(p, -.68) * 4.2;
    p.y += .34*sin(2.35*p.x+.7*sin(p.y*1.8+t)-2.*t);
    p.x += .26*cos(2.9*p.y+1.6*p.x+2.*t);
    p.y += .19*cos(4.3*p.x+.73*p.y - .57-t);
    p.x += .16*sin(p.y*5.7-.82*p.x+.68*sin(p.x*3.2+t));
    p.y += .06*cos(9.*p.x+1.6*p.y);
    float a = .39*sin(p.y*4.75+sin(p.x*2.71)+.51*cos(p.y*3.8+p.x))
            + .5*cos(4.3*p.x-2.2*p.y)+.16*sin(p.x*6.8+5.*p.y);
    vec3 ink = vec3(.191,.066,.074);
    vec3 red = vec3(.438,.105,.083);
    vec3 wash = vec3(.48,.225,.225);
    vec3 c = mix(ink,vec3(.31,.115,.109),smoothstep(-.75,-.29,a));
    c = mix(c,red,smoothstep(-.16,.06,a));
    c = mix(c,vec3(.581,.125,.075),smoothstep(.18,.41,a));
    c = mix(c,wash,smoothstep(.49,.62,a));
    c = mix(c,vec3(.354,.129,.118),smoothstep(.71,.97,a));
    COLOR = vec4(c*(.96+.045*sin(p.x*3.8)+.02*sin(23.*a)),1.);
}
