// FeatherLux - small math helpers.
#ifndef FL_COMMON
#define FL_COMMON

const float FL_PI = 3.14159265;
// Alpha of the glow buffer where lava is; other solid surfaces stay below, water has 1.
const float LAVA_MARK = 0.48;

float saturate(float x) { return clamp(x, 0.0, 1.0); }
vec3 saturate(vec3 x) { return clamp(x, vec3(0.0), vec3(1.0)); }

float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

// A cubic that stays within one step of 255 of the exact curve and needs no pow().
vec3 toLinear(vec3 c) {
    c = max(c, vec3(0.0));
    return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

vec3 toDisplay(vec3 c) {
    c = max(c, vec3(0.0));
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

// Interleaved gradient noise (Jimenez 2014): cheap, even screen-space dither.
float screenNoise(vec2 pixel) {
    return fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
}

// The game draws lightning bolts without a texture, always in this one colour.
bool isBolt(vec4 tint) {
    return all(lessThan(abs(tint - vec4(0.45, 0.45, 0.50, 0.30)), vec4(0.004)));
}

// Turns raw lightmap coordinates (0..240) into 0..1.
vec2 lightLevels(vec2 raw) {
    return clamp(vec2(raw) / 240.0, 0.0, 1.0);
}

#endif
