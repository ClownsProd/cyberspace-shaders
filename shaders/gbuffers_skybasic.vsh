#version 150
in vec3 vaPosition;
uniform mat4 modelViewMatrix; uniform mat4 projectionMatrix;
out vec3 skyPos;
void main() {
    gl_Position = projectionMatrix * modelViewMatrix * vec4(vaPosition, 1.0);
    skyPos = vaPosition;
}
