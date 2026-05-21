#version 150
in vec3 vaPosition; in vec2 vaUV0; in vec4 vaColor;
uniform mat4 modelViewMatrix; uniform mat4 projectionMatrix; uniform vec3 chunkOffset;
out vec2 texcoord; out vec4 glcolor;
void main() {
    vec3 p = vaPosition + chunkOffset;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(p, 1.0);
    texcoord = vaUV0; glcolor = vaColor;
}
