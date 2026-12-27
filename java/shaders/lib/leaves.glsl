// FeatherLux - falling leaves. A few leaf blocks give up their bottom face, which flies off as a small leaf.
// It keeps the texture and tint of its block, so every tree drops its own kind.
// Requires common, settings, storm, wind. Only for the vertex stage.
#ifndef FL_LEAVES
#define FL_LEAVES

// scene = corner of a bottom face, toCentre = way from there to the middle of its block, middle = middle of
// its texture. Returns false when this block keeps its face.
bool fallingLeaf(inout vec3 scene, vec3 toCentre, inout vec2 uv, vec2 middle, out vec3 normal) {
    const float ROUND = 14.0;  // seconds from one leaf to the next
    const float FLIGHT = 11.0; // seconds in the air
    normal = vec3(0.0, -1.0, 0.0);
    vec3 start = scene + toCentre;
    vec3 block = mod(floor(start + cameraPosition), 512.0);
    vec2 key = block.xz + block.y * vec2(3.0, 7.0);
    if (stormHash(key) > 0.15) return false;

    float clock = frameTimeCounter / ROUND + stormHash(key + 11.0);
    float age = fract(clock) * ROUND;
    key += mod(floor(clock), 64.0) * 5.0;
    float own = stormHash(key + 23.0);
    float other = stormHash(key + 37.0);

    // It lets go slowly, then sinks at a steady pace, rocks from side to side and drifts with the wind.
    float fallen = age * age / (age + 1.2) * (0.85 + 0.35 * own);
    float rock = age * (1.5 + own) + other * 6.0;
    vec2 aside = vec2(sin(rock), cos(rock * 0.8 + 1.0)) * 0.32 * saturate(fallen);
    vec2 drift = WIND_DIR * fallen * 0.20 * windForce();
    vec3 at = start + vec3(aside.x + drift.x, -0.5 - fallen + 0.10 * abs(cos(rock)), aside.y + drift.y);

    // Two edges of the leaf, tumbling.
    float spin = other * 6.0 + age * (own - 0.5) * 2.5;
    float tip = 0.9 * sin(rock + 0.6);
    vec3 a = vec3(cos(spin), 0.0, sin(spin));
    vec3 b = vec3(-sin(spin) * cos(tip), sin(tip), cos(spin) * cos(tip));
    normal = cross(a, b);
    // The game hides faces seen from behind, so the front always turns to the player.
    if (dot(normal, at) > 0.0) { a = -a; normal = -normal; }

    float size = 0.13 * smoothstep(0.0, 0.5, age) * smoothstep(FLIGHT, FLIGHT - 1.0, age);
    vec2 corner = -sign(toCentre.xz);
    scene = at + (a * corner.x + b * corner.y) * size;
    vec2 reach = uv - middle;
    uv = middle + reach * 0.32 + abs(reach) * (vec2(own, other) - 0.5);
    return true;
}

#endif
