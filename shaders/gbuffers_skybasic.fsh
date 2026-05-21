#version 150
uniform vec3 skyColor; uniform vec3 fogColor; uniform float blindness;
in vec3 skyPos;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;
void main() {
    vec3 d = normalize(skyPos);
    float up = max(d.y, 0.0);
    vec3 top = vec3(0.0, 0.01, 0.04);
    vec3 bot = vec3(0.0, 0.0, 0.02);
    vec3 horiz = vec3(0.0, 0.4, 0.6) * 0.15;
    vec3 c = mix(bot, top, up);
    c += horiz * exp(-abs(d.y) * 5.0);
    if (blindness > 0.0) c *= 1.0 - blindness;
    color = vec4(c, 1.0);
}
