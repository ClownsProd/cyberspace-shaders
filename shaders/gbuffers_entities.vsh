#version 150
in vec3 vaPosition; in vec2 vaUV0; in vec4 vaColor; in vec3 vaNormal;
uniform mat4 modelViewMatrix; uniform mat4 projectionMatrix; uniform mat3 normalMatrix; uniform vec4 entityColor;
out vec2 texcoord; out vec4 glcolor; out vec3 normal; out vec4 eColor;
void main() {
    gl_Position = projectionMatrix * modelViewMatrix * vec4(vaPosition, 1.0);
    texcoord = vaUV0; glcolor = vaColor; normal = normalize(normalMatrix * vaNormal); eColor = entityColor;
}
