// FeatherLux - one wind for everything: plants, water, clouds and rain all follow it.
// Requires settings, noise.
#ifndef FL_WIND
#define FL_WIND

#include "/lib/time.glsl"

uniform float rainStrength;

// The wind blows towards this direction (x = east, y = south).
const vec2 WIND_DIR = vec2(0.8480, 0.5299);

// Storms push harder. Only strength changes with rain; changing speed would make motion jump.
float windForce() {
    return WIND_STRENGTH * (1.0 + 1.1 * rainStrength);
}

// Gust fronts that roll over the land with the wind, 0..1.
float gustAt(vec2 world) {
    float t = frameTimeCounter * WAVING_SPEED;
    vec2 p = world - WIND_DIR * t * 7.0;
    float front = softNoise(p / 150.0);
    float eddy = softNoise((p.yx - WIND_DIR.yx * t * 2.0) / 55.0);
    return smoothstep(0.20, 0.90, front * 0.68 + eddy * 0.32);
}

#endif
