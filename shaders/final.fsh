#version 150

uniform sampler2D colortex0;
uniform float viewWidth;
uniform float viewHeight;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform int isEyeInWater;

in vec2 texcoord;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;

vec3 aces(vec3 x) {
    float a = 2.51, b = 0.03, c = 2.43, d = 0.59, e = 0.14;
    return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

vec3 grade(vec3 c) {
    vec3 shadows = vec3(0.02, 0.08, 0.2);
    c = max(c, shadows * (1.0 - max(c.r, max(c.g, c.b))));
    c.g = pow(c.g, 0.92);
    c.b = pow(c.b, 0.95);
    c.r = pow(c.r, 1.08);
    c = (c - 0.5) * 1.15 + 0.5;
    return c;
}

vec3 chromatic(vec2 uv) {
    vec2 c = uv - 0.5;
    vec2 d = normalize(c);
    float l = length(c);
    float s = 0.0025 * l * l;
    return vec3(
        texture(colortex0, uv + d * s).r,
        texture(colortex0, uv).g,
        texture(colortex0, uv - d * s).b
    );
}

float scanline(vec2 uv) {
    float s = sin(uv.y * viewHeight * 1.5 + frameTimeCounter * 2.0) * 0.5 + 0.5;
    return mix(1.0, 0.96 + s * 0.04, 0.25);
}

float grain(vec2 uv) {
    vec3 p = fract(vec3(uv.xyx) * 0.1031 + frameTimeCounter);
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}

void main() {
    vec3 c = chromatic(texcoord);
    c = grade(c);
    c = aces(c);
    c *= scanline(texcoord);
    c += (grain(texcoord) - 0.5) * 0.025;
    if (rainStrength > 0.0) c *= 1.0 - rainStrength * 0.15;
    if (isEyeInWater == 1) c = mix(c, c * vec3(0.4, 0.7, 1.0), 0.3);
    color = vec4(c, 1.0);
}
