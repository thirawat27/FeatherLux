// FeatherLux - tiny camera shift per frame; the TAA pass turns it into smooth edges.
#ifndef FL_JITTER
#define FL_JITTER

uniform int frameCounter;

// Low-discrepancy offsets in pixels, -0.5..0.5.
vec2 jitterPixels() {
    float n = float(frameCounter - (frameCounter / 16) * 16) + 1.0;
    return fract(n * vec2(0.7548777, 0.5698403)) - 0.5;
}

vec4 jitterClip(vec4 clip, vec2 screen) {
#ifdef TAA
    clip.xy += jitterPixels() * 2.0 / screen * clip.w;
#endif
    return clip;
}

// Per-pixel noise that changes every frame only when TAA can average it.
float movingNoise(vec2 pixel) {
#ifdef TAA
    pixel += 5.588238 * float(frameCounter - (frameCounter / 64) * 64);
#endif
    return screenNoise(pixel);
}

#endif
