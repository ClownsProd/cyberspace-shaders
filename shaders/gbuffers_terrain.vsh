#version 150

in vec3 vaPosition;
in vec2 vaUV0;
in vec4 vaColor;
in vec3 vaNormal;

uniform mat4 modelViewMatrix;
uniform mat4 projectionMatrix;
uniform mat3 normalMatrix;
uniform vec3 chunkOffset;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 glcolor;
out vec3 normal;

void main() {
    vec3 modelPos = vaPosition + chunkOffset;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(modelPos, 1.0);
    texcoord = vaUV0;
    lmcoord = vaUV0;
    glcolor = vaColor;
    normal = normalize(normalMatrix * vaNormal);
}
