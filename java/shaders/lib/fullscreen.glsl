// FeatherLux - vertex stage shared by every full-screen pass.
in vec3 vaPosition;
in vec2 vaUV0;

uniform mat4 modelViewMatrix;
uniform mat4 projectionMatrix;

out vec2 vUV;

#ifdef FL_SEND_LIGHT
#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/screenlight.glsl"
#endif

void main() {
    vUV = vaUV0;
#ifdef FL_SEND_LIGHT
    sendEnvironment();
#endif
    gl_Position = projectionMatrix * modelViewMatrix * vec4(vaPosition, 1.0);
}
