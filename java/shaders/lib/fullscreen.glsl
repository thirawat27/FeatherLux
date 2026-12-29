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

#ifdef FL_NETHER_LIFE
#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/space.glsl"
#include "/lib/embers.glsl"
#endif

#ifdef FL_SEND_HEAT
uniform sampler2D colortex2;
flat out float vHeat;

// 0..1, how much lava the picture holds, from a coarse grid. Without any the last pass need not look for hot air.
float lavaInView() {
    float found = 0.0;
    for (int i = 0; i < 384; i++) {
        vec2 at = (vec2(float(i - (i / 24) * 24), float(i / 24)) + 0.5) / vec2(24.0, 16.0);
        if (abs(textureLod(colortex2, at, 0.0).a - LAVA_MARK) < 0.005) found += 1.0;
    }
    return smoothstep(0.0, 6.0, found);
}
#endif

void main() {
    vUV = vaUV0;
#ifdef FL_SEND_LIGHT
    sendEnvironment();
#endif
    gl_Position = projectionMatrix * modelViewMatrix * vec4(vaPosition, 1.0);
#ifdef FL_AREA
    // A pass that fills only a corner of its buffer does not touch the rest.
    vUV *= FL_AREA;
    gl_Position.xy = (gl_Position.xy + 1.0) * FL_AREA - 1.0;
#endif
#ifdef FL_SEND_HEAT
    vHeat = lavaInView();
#endif
#ifdef FL_NETHER_LIFE
    sendEmbers();
#endif
}
