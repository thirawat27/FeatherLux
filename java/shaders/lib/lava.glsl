// FeatherLux - lava: warmer and cooler patches drift slowly through the game's own texture, in its big pixels.
// Requires common, settings, noise, wind, blocks.
#ifndef FL_LAVA
#define FL_LAVA

// Whole tiles of the pattern per hour, so nothing jumps when the clock starts anew.
float lavaDrift(float turns) { return frameTimeCounter * turns / 3600.0; }

#ifdef FL_VERTEX
// Height of the thick, lazy swell. It only sinks below the resting surface, like that of water.
float lavaSwell(vec2 world) {
    float t = frameTimeCounter; // both waves roll a whole number of times per hour
    float roll = sin(dot(world, vec2(0.41, 0.23)) - t * 0.549779) + sin(dot(world, vec2(-0.27, 0.52)) + t * 0.420624) * 0.8;
    return roll * 0.022 - 0.045;
}

#else
// Colour of lava at a heat of 0..1, from deep red over orange to yellow, as in the game's own texture.
vec3 lavaColour(float heat) {
    vec3 c = mix(vec3(0.30, 0.030, 0.004), vec3(0.74, 0.115, 0.008), smoothstep(0.10, 0.40, heat));
    c = mix(c, vec3(1.0, 0.260, 0.016), smoothstep(0.40, 0.68, heat));
    return mix(c, vec3(1.0, 0.480, 0.070), smoothstep(0.72, 1.0, heat));
}

// normal = side of the block, detail = brightness of the texture.
void moltenRock(inout Surface s, vec3 world, vec3 normal, float detail) {
    bool top = abs(normal.y) > 0.5;
    // Everything is worked out once per pixel of a block, and in a few steps of heat, so lava looks made of the
    // same squares as the land around it.
    vec2 p = (floor((top ? world.xz : vec2(world.x + world.z, world.y)) * 16.0) + 0.5) / 16.0;
    if (!top) p.y *= 0.45;
    float fall = top ? 0.0 : 1.0;
    // Wide patches of warmer and cooler lava drift past each other; the texture draws the rest.
    float wide = softNoise(p / 29.0 + vec2(lavaDrift(11.0), lavaDrift(6.0 + 61.0 * fall)));
    float small = softNoise(p.yx / 11.0 + vec2(lavaDrift(5.0 + 137.0 * fall), 0.21));
    float heat = 0.40 + (wide - 0.5) * 0.55 + (small - 0.5) * 0.35 + (detail - 0.45) * 0.80;
    heat = (floor(saturate(heat) * 8.0) + 0.5) / 8.0;

    s.albedo = lavaColour(heat);
    s.emission = (0.60 + 1.9 * heat * heat) * EMISSIVE_STRENGTH;
}
#endif

#endif
