// FeatherLux - lightning. The game's own strikes set the time: flFlash and flStorm in
// shaders.properties read them from the sky colour, so "Hide Lightning Flashes" switches all of it off.
// Requires common, settings, palette, wind.
#ifndef FL_STORM
#define FL_STORM

// Colour of the game's own bolt. It is added with its alpha as strength; the tiny alpha
// leaves the amount of rain alone, which is kept in the same channel.
vec4 boltLight() {
    return vec4(STORM_FLASH * 2600.0, 0.003);
}

float stormHash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

#if defined FL_OVERWORLD && defined LIGHTNING
uniform float flFlash; // 1 while the game lights the sky, then fades within a moment
uniform float flStorm; // 1 after a strike, fades out over a minute without one

const float STRIKE_PAUSE = 3.1; // seconds between two chances for a far strike

// A far strike between the game's own ones. x = brightness, y = heading, z = its number.
vec3 farStrike() {
    float turn = floor(frameTimeCounter / STRIKE_PAUSE);
    float age = frameTimeCounter - turn * STRIKE_PAUSE - 1.4 * stormHash(vec2(turn, 3.0));
    if (age < 0.0 || flStorm < 0.01 || stormHash(vec2(turn, 7.0)) > 0.62) return vec3(0.0);
    // One stroke and two weaker ones down the same path.
    float light = exp(-age * 9.0);
    if (age > 0.13) light += 0.70 * exp(-(age - 0.13) * 8.0);
    if (age > 0.34) light += 0.45 * exp(-(age - 0.34) * 5.0);
    if (light < 0.004) return vec3(0.0);
    return vec3(light * smoothstep(0.0, 0.3, flStorm) * rainStrength, stormHash(vec2(turn, 11.0)) * 2.0 * FL_PI, turn);
}

// How strongly lightning lights the land right now.
float flashLight() {
    return flFlash + farStrike().x * 0.20;
}

// Turn from the strike's heading to a direction, -PI..PI.
float strikeTurn(vec3 dir, vec3 strike) {
    float turn = atan(dir.z, dir.x) - strike.y;
    return turn - 2.0 * FL_PI * floor(turn / (2.0 * FL_PI) + 0.5);
}

// Glow of a far strike inside the clouds.
float strikeGlow(vec3 dir, vec3 strike) {
    float turn = strikeTurn(dir, strike);
    float rise = dir.y - 0.24;
    return strike.x * (0.05 + 0.75 * exp(-turn * turn * 7.0 - rise * rise * 9.0));
}

// The same with the pattern of the clouds in it. Requires noise.
vec3 cloudFlash(vec3 dir, vec3 strike) {
    return STORM_FLASH * strikeGlow(dir, strike) * (0.45 + 1.1 * softNoise(dir.xz / max(dir.y, 0.08) * 0.09));
}

// Jagged path: straight pieces between random points, at three sizes.
float zigzag(float x, float seed) {
    float sum = 0.0;
    float size = 0.070;
    for (int i = 0; i < 3; i++) {
        float cell = floor(x);
        float a = stormHash(vec2(cell, seed + float(i)));
        float b = stormHash(vec2(cell + 1.0, seed + float(i)));
        sum += (mix(a, b, x - cell) - 0.5) * size;
        size *= 0.42;
        x *= 2.9;
    }
    return sum;
}

// The bolt itself for one view direction. pixel = width of a screen pixel in radians.
float strikeBolt(vec3 dir, vec3 strike, float pixel) {
    const float TOP = 0.58;
    float turn = strikeTurn(dir, strike);
    float up = dir.y / max(length(dir.xz), 0.001) / TOP;
    if (abs(turn) > 0.5 || up < -0.2 || up > 1.0) return 0.0;
    float seed = strike.z * 5.0;
    float wide = max(0.0026, pixel * 1.4);
    float path = zigzag(up * 6.0 + 40.0, seed) + (up - 0.5) * 0.10 * (stormHash(vec2(seed, 1.0)) - 0.5);
    float gap = abs(turn - path);
    float light = 60.0 * exp(-gap * gap / (wide * wide)) + 1.3 * exp(-gap * 34.0);
    for (int i = 0; i < 5; i++) {
        float pick = seed + float(i) * 13.0;
        float start = 0.30 + 0.60 * stormHash(vec2(pick, 2.0));
        float reach = 0.16 + 0.26 * stormHash(vec2(pick, 3.0));
        float along = (start - up) / reach;
        if (along < 0.0 || along > 1.0) continue;
        float lean = stormHash(vec2(pick, 4.0)) < 0.5 ? -1.0 : 1.0;
        float branch = zigzag(start * 6.0 + 40.0, seed) + (start - 0.5) * 0.10 * (stormHash(vec2(seed, 1.0)) - 0.5);
        branch += lean * along * reach * 0.42 + (zigzag(up * 9.0 + 70.0, pick) - zigzag(start * 9.0 + 70.0, pick)) * 0.8;
        gap = abs(turn - branch);
        light += (1.0 - along) * (26.0 * exp(-gap * gap / (wide * wide * 0.4)) + 0.35 * exp(-gap * 60.0));
    }
    return light * strike.x * smoothstep(1.0, 0.80, up);
}
#endif

#endif
