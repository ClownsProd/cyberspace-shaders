#version 150
uniform sampler2D gtexture; uniform sampler2D lightmap;
in vec2 texcoord; in vec4 glcolor; in vec3 normal;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;
void main() {
    vec4 t = texture(gtexture, texcoord) * glcolor;
    if (t.a < 0.1) discard;
    color = t * texture(lightmap, texcoord);
    color.a = 1.0;
}
