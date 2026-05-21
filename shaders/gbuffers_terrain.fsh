#version 150

uniform sampler2D gtexture;
uniform sampler2D lightmap;

in vec2 texcoord;
in vec2 lmcoord;
in vec4 glcolor;
in vec3 normal;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;

void main() {
    vec4 texColor = texture(gtexture, texcoord) * glcolor;
    if (texColor.a < 0.1) discard;
    vec4 lightColor = texture(lightmap, lmcoord);
    color = texColor * lightColor;
    color.a = 1.0;
}
