// FeatherLux - water surface shape and light patterns below it.
// Requires common, settings, noise, wind.
#ifndef FL_WATER_LIB
#define FL_WATER_LIB

// One rolling wave: heading, length and speed. The six waves fan out around the wind,
// so the water visibly travels with it. x = height, yz = slope.
vec3 wave(vec2 p, float turn, float size) {
    vec2 heading = mat2(cos(turn), sin(turn), -sin(turn), cos(turn)) * WIND_DIR;
    float phase = dot(p, heading) * size - frameTimeCounter * sqrt(size * 9.8) * 0.42;
    // exp(sin) has narrow crests and wide, calm troughs.
    float crest = exp(sin(phase) - 1.0);
    return vec3(crest - 0.47, heading * cos(phase) * crest * size);
}

// Long swell that really lifts the surface. Also used by the vertex stage.
vec3 swell(vec2 p) {
    return (wave(p, 0.25, 0.55) * 0.55 + wave(p, -0.42, 0.93) * 0.45) * 0.060 * WAVE_HEIGHT * windForce();
}

// blur = blocks per pixel; ripples finer than that would only flicker.
vec2 waterSlope(vec2 p, float dist, float blur) {
    vec2 warp = vec2(softNoise(p / 210.0), softNoise(p.yx / 170.0 + 0.4)) * 9.0;
    vec2 slope = swell(p).yz;
    // Gusts roughen the small ripples in passing patches.
    float rough = (0.95 + 1.15 * gustAt(p)) * WAVE_HEIGHT * windForce();
    p += warp;
    float turn = 0.7;
    float size = 1.55;
    float height = 0.027;
    for (int i = 0; i < 5; i++) {
        vec2 part = wave(p, turn, size).yz * height;
        slope += part * rough / (1.0 + dist * size * 0.006) * (1.0 - smoothstep(2.0, 6.3, size * blur));
        p += part * 0.9;
        turn = -turn * 1.17 + 0.13;
        size *= 1.67;
        height *= 0.58;
    }
    return slope;
}

vec3 waterNormal(vec2 p, float dist, float blur) {
#ifdef WATER_WAVES
    vec2 slope = waterSlope(p, dist, blur);
    return normalize(vec3(-slope.x, 1.0, -slope.y));
#else
    return vec3(0.0, 1.0, 0.0);
#endif
}

// What the water pass must know about a surface: sky light in 6 bits and the distance from the eye in 10 bits.
// The distance tells whether something was drawn in front of the water afterwards.
float packWater(float skyLight, float dist) {
    float far10 = clamp(floor(log2(max(dist, 0.05) / 0.05) * 64.0 + 0.5), 2.0, 1021.0);
    return (floor(skyLight * 63.0 + 0.5) * 1024.0 + far10) / 65535.0;
}

// x = sky light, y = distance.
vec2 unpackWater(float stored) {
    float whole = floor(stored * 65535.0 + 0.5);
    float sky = floor(whole / 1024.0);
    return vec2(sky / 63.0, 0.05 * exp2((whole - sky * 1024.0) / 64.0));
}

// Is water the nearest thing here? Glass, ice and portals in front of it wipe out the normal, which leaves the mark
// at 1 because blending cannot lower it. Particles and the like only show by their distance.
bool waterInFront(vec4 surface, float dist) {
    return surface.a > 0.5 && surface.r + surface.g > 0.001 && dist > unpackWater(surface.b).y * 0.96;
}

// Plain water, blended over the ground when it is drawn, so that it does not vanish behind glass.
// Where water is the nearest thing, the water pass takes it off again and paints the real one.
const float WATER_VEIL = 0.72;

// Both programs must come to exactly the same colour: only pass what is the same for the whole picture.
vec3 waterVeil(float skyLight, vec3 direct, vec3 ambient, vec3 horizon) {
    float open = skyLight * skyLight;
    vec3 body = mix(WATER_SHORE, WATER_DEEP, 0.35) * vec3(0.4, 1.0, 1.0) * ((luminance(ambient) * 0.85 + luminance(direct) * 0.30) * open + 0.012);
    return body + horizon * 0.10 * open;
}

vec3 withoutVeil(vec3 colour, float skyLight, vec3 direct, vec3 ambient, vec3 horizon) {
    return max(colour - waterVeil(skyLight, direct, ambient, horizon) * WATER_VEIL, vec3(0.0)) / (1.0 - WATER_VEIL);
}

// Bright net of light on the ground under water, average close to 1.
float caustics(vec3 world, vec3 lightDir) {
    vec2 p = world.xz - lightDir.xz / max(lightDir.y, 0.25) * world.y;
    float t = frameTimeCounter * 0.9;
    float a = softNoise((p + WIND_DIR * -t) / 23.0);
    float b = softNoise((p.yx + WIND_DIR.yx * -t * 0.6) / 17.0);
    float net = 1.0 - abs(a - b) * 2.6;
    return 0.62 + 2.1 * pow(saturate(net), 7.0);
}

#endif
