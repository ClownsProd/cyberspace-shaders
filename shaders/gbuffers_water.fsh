#version 150
uniform sampler2D gtexture; uniform sampler2D lightmap;
in vec2 texcoord; in vec4 glcolor;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;
void main() {
    vec4 t = texture(gtexture, texcoord) * glcolor;
    if (t.a < 0.01) discard;
    t.rgb = mix(t.rgb, vec3(0.0, 0.8, 1.0), 0.3);
    color = t * texture(lightmap, texcoord);
    color.a = 0.7;
}
