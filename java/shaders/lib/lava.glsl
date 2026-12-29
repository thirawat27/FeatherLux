// FeatherLux - molten rock: dark, cooled plates drift on a bright, slow current and tear open along glowing seams.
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
// Colour of rock at a heat of 0..1, from crust over red and orange to yellow.
vec3 lavaColour(float heat) {
    vec3 c = mix(vec3(0.030, 0.012, 0.010), vec3(0.42, 0.030, 0.004), smoothstep(0.08, 0.38, heat));
    c = mix(c, vec3(1.0, 0.200, 0.012), smoothstep(0.32, 0.66, heat));
    return mix(c, vec3(1.0, 0.430, 0.050), smoothstep(0.66, 1.0, heat));
}

// normal = side of the block, detail = brightness of the texture.
void moltenRock(inout Surface s, vec3 world, vec3 normal, float detail) {
    bool top = abs(normal.y) > 0.5;
    vec2 p = top ? world.xz : vec2(world.x + world.z, world.y * 0.45);
    float fall = top ? 0.0 : 1.0;
    // The current bends everything that floats on it.
    vec2 bend = vec2(softNoise(p / 41.0 + vec2(lavaDrift(9.0), 0.0)), softNoise(p.yx / 37.0 + vec2(0.37, lavaDrift(7.0)))) - 0.5;
    vec2 q = p + bend * 9.0;
    float plates = softNoise(q / 29.0 + vec2(lavaDrift(11.0), lavaDrift(6.0 + 61.0 * fall)));
    float cracks = softNoise(q.yx / 13.0 + vec2(lavaDrift(5.0 + 137.0 * fall), 0.21));
    // Seams run where two patterns meet; between them the crust closes.
    float seam = 1.0 - smoothstep(0.0, 0.17, abs(plates - cracks));
    float open = smoothstep(0.48, 0.80, plates);
    float heat = max(seam * 0.92, open) * 0.80 + 0.12 + (detail - 0.5) * 0.22;
    if (!top) heat = heat * 0.75 + 0.22;
    heat = saturate(heat + 0.06 * sin(frameTimeCounter * 0.799361 + plates * 20.0));

    s.albedo = lavaColour(heat);
    s.emission = (0.30 + 3.3 * heat * heat) * EMISSIVE_STRENGTH;
    s.smoothness = 0.28; // a sheen of the sky; from 0.30 on the water pass would search for a mirror image
    if (top) s.normal = normalize(vec3(bend.x * 0.30 + (cracks - 0.5) * 0.16, 1.0, bend.y * 0.30 + (plates - 0.5) * 0.16));
}
#endif

#endif
