// FeatherLux - life and rare sights, each in its own mood: a rainbow after rain, shooting stars,
// fireflies, butterflies and seeds over warm meadows, glowing waves, hot air above lava and leaves that
// follow the seasons. All of it is drawn by passes and blocks that are there anyway.
// Requires common, settings, palette, environment, noise.
#ifndef FL_WONDERS
#define FL_WONDERS

#if defined FL_OVERWORLD && defined RAINBOW && defined FL_FRAGMENT
// A bow stands 42 degrees around the point opposite the sun, a fainter one with its colours turned
// around at 51. A high sun pushes both below the horizon, as in nature.
vec3 rainbow(vec3 dir, float dist, Environment env) {
    float power = flAfterRain * (1.0 - rainStrength) * smoothstep(0.02, 0.12, env.sunDir.y);
    if (power < 0.01) return vec3(0.0);
    float angle = degrees(acos(clamp(-dot(dir, env.sunDir), -1.0, 1.0)));
    if (angle < 34.0 || angle > 58.0) return vec3(0.0);
    vec3 first = (angle - vec3(42.6, 41.2, 39.8)) / 1.15;
    vec3 second = (angle - vec3(49.6, 51.2, 52.8)) / 1.45;
    vec3 bow = exp(-first * first) + exp(-second * second) * 0.28;
    // It hangs in the air: near things stay in front of it, and its feet fade into the mist.
    power *= smoothstep(40.0, 160.0, dist) * smoothstep(-0.06, 0.10, dir.y);
    return bow * vec3(1.0, 0.86, 1.10) * luminance(env.ambient + env.direct * 0.25) * 0.20 * power;
}
#endif

#if defined FL_OVERWORLD && defined SHOOTING_STARS && defined FL_FRAGMENT
// One streak now and then, for a moment, somewhere above the horizon.
vec3 shootingStar(vec3 dir) {
    // About one clear night in seven is a night of shooting stars.
    bool shower = flFair > 0.86;
    float pause = shower ? 2.4 : 12.0; // seconds between two chances
    float turn = floor(frameTimeCounter / pause);
    float age = frameTimeCounter - turn * pause - (pause - 1.2) * stormHash(vec2(turn, 41.0));
    if (age < 0.0 || age > 1.1 || stormHash(vec2(turn, 43.0)) > (shower ? 0.9 : 0.55)) return vec3(0.0);
    float heading = stormHash(vec2(turn, 47.0)) * 2.0 * FL_PI;
    float height = 0.35 + 0.40 * stormHash(vec2(turn, 53.0));
    vec3 start = vec3(vec2(cos(heading), sin(heading)) * sqrt(1.0 - height * height), height);
    start = start.xzy;
    float slope = stormHash(vec2(turn, 59.0)) < 0.5 ? -1.0 : 1.0;
    vec3 aside = normalize(cross(start, vec3(0.0, 1.0, 0.0)));
    vec3 way = normalize(aside * slope - cross(aside, start) * 0.45);
    vec3 head = normalize(start + way * age * 0.50);
    if (dot(dir, head) < 0.9) return vec3(0.0);
    way = normalize(way - head * dot(way, head)); // along the sky at the place it has reached
    const float TAIL = 0.20;
    float behind = -dot(dir, way);
    if (behind < -0.01 || behind > TAIL) return vec3(0.0);
    float off = dot(dir, cross(head, way));
    float fade = 1.0 - max(behind, 0.0) / TAIL;
    float width = 0.0011 + 0.0012 * fade;
    float light = exp(-off * off / (width * width)) * fade * fade * smoothstep(0.0, 0.15, age) * smoothstep(1.1, 0.6, age);
    return mix(vec3(0.62, 0.86, 1.0), vec3(1.0, 0.92, 0.78), fade) * light * 5.0;
}
#endif

#if defined FL_OVERWORLD && defined SEA_GLOW && defined FL_FRAGMENT
// Tiny living lights that wake where the water moves: along the shore and on the crests of waves.
// edge = depth of the water below this spot, slope = how much the surface leans.
vec3 seaGlow(vec2 world, float edge, float slope, Environment env) {
    float night = smoothstep(-0.05, -0.20, env.sunDir.y) * (1.0 - flCold);
    if (night <= 0.0) return vec3(0.0);
    vec2 cell = (floor(world * 16.0) + 0.5) / 16.0;
    float drift = softNoise(cell / 23.0 + frameTimeCounter * 0.010);
    float lap = 0.5 + 0.5 * sin(edge * 7.0 + frameTimeCounter * 1.3 + drift * 14.0);
    float shore = smoothstep(1.5, 0.0, edge) * lap * lap;
    float spark = smoothstep(0.62, 0.86, softNoise(cell * 2.6 + vec2(frameTimeCounter * 0.31, -frameTimeCounter * 0.23)));
    float amount = shore * (0.22 + 1.6 * spark) + smoothstep(0.10, 0.32, slope) * spark * 0.7;
    return vec3(0.04, 0.95, 1.45) * amount * smoothstep(0.25, 0.55, drift) * night * (0.25 + 0.55 * flFair);
}
#endif

#if defined HEAT_HAZE && defined FL_HEAT
// How far hot air bends the view at a place on the screen. Lava marks itself in the alpha of the glow buffer;
// a few looks downwards tell whether some lies close below. Requires space, colortex2, depthtex0.
// lava = how much of it the picture holds, 0..1.
vec2 hotAir(vec2 uv, float aspect, float lava) {
    float depth = textureLod(depthtex0, uv, 0.0).r;
    if (depth < 0.56) return vec2(0.0); // the hand
    vec3 scene = sceneFromView(viewFromScreen(uv, depth));
    float dist = length(scene);
    float away = min(dist, 48.0);
#ifdef FL_NETHER
    float heat = 0.40 * smoothstep(14.0, 60.0, dist);
#else
    float heat = 0.0;
#endif
    for (int i = 0; i < 5 && lava > 0.0; i++) {
        float below = 0.006 + 0.0085 * float(i * i);
        vec2 at = vec2(uv.x, uv.y - below);
        float mark = textureLod(colortex2, at, 0.0).a;
        if (mark < LAVA_MARK - 0.005 || mark > LAVA_MARK + 0.005) continue;
        float gone = linearDepth(textureLod(depthtex0, at, 0.0).r);
        if (gone > dist * 1.3 + 1.0) continue; // the air above it lies behind this spot
        float height = below * 2.0 * gone / gbufferProjection[1][1];
        float here = lava * smoothstep(4.0, 0.5, height) * smoothstep(1.0, 4.0, gone);
        if (here > heat) { heat = here; away = min(dist, gone); }
    }
    if (heat <= 0.0) return vec2(0.0);
    vec3 world = cameraPosition + scene * (away / dist);
    float rise = world.y - frameTimeCounter * 1.3;
    vec2 bend = vec2(softNoise(vec2(world.x + world.z, rise) * 0.21), softNoise(vec2(world.z - world.x, rise * 1.2) * 0.26 + 0.37)) - 0.5;
    return bend * vec2(1.0 / aspect, 0.7) * 0.0075 * heat;
}
#endif

#if defined FL_OVERWORLD && defined FIREFLIES
// Mark a face that has become one of these; real blocks have five digits.
const int FIREFLY = 1;
const int SEED = 2;
const int BUTTERFLY = 3;

#ifdef FL_VERTEX
uniform float flFireflies; // 1 in mild, dry weather, defined in shaders.properties

const float FIREFLY_SHARE = 0.06; // of all tufts; more of them turn a meadow into a cloud of dots
const float DAY_SHARE = 0.16;

// A few tufts of grass give up one of their four faces. By night it flies about as a small light, by day
// it is a butterfly or a seed that drifts with the wind. scene = corner of the face, toCentre = way to the middle of the
// block. uv becomes -1..1 across it. Returns one of the marks above, or 0 when the face stays.
int meadowLife(inout vec3 scene, vec3 toCentre, inout vec2 uv, vec2 middle, float skyLight, float sunHeight, out float glow) {
    bool night = sunHeight < 0.0;
    glow = flFireflies * smoothstep(night ? 0.06 : 0.10, night ? 0.20 : 0.25, abs(sunHeight)) * step(0.5, skyLight);
    if (glow < 0.01) return 0;
    vec2 side = sign(uv - middle);
    // Each face has its left edge in another corner of the block, so this picks exactly one of the four.
    vec2 left = sign(toCentre.xz) * side.x;
    if (left.x < 0.0 || left.y < 0.0) return 0;
    vec3 start = scene + toCentre;
    // From a hill or in flight, all meadows of the land would sparkle at once: only near ones do.
    if (night) glow *= smoothstep(72.0, 36.0, length(start));
    if (glow < 0.01) return 0;
    vec3 block = mod(floor(start + cameraPosition), 512.0);
    vec2 key = block.xz + block.y * vec2(3.0, 7.0) + 71.0;
    float own = stormHash(key);
    float share = night ? FIREFLY_SHARE : DAY_SHARE;
    if (own > share) return 0;
    own /= share;
    float other = stormHash(key + 19.0);

    vec3 at;
    float size;
    int kind = FIREFLY;
    if (night) {
        // It wanders on three slow loops of different length and blinks at its own pace.
        float t = frameTimeCounter * (0.30 + 0.20 * other) + own * 40.0;
        at = start + vec3(sin(t) + 0.5 * sin(t * 2.3 + other * 6.0), 0.9 + 0.5 * sin(t * 1.4 + own * 6.0), cos(t * 0.9) + 0.5 * sin(t * 1.9)) * vec3(0.9, 1.0, 0.9);
        glow *= smoothstep(-0.25, 0.55, sin(frameTimeCounter * (0.9 + 0.7 * own) + other * 40.0));
        size = max(0.055, 0.0030 * length(at)) * sqrt(glow);
    } else if (own < 0.50) {
        // It tumbles from tuft to tuft, a little faster in some moments than in others.
        kind = BUTTERFLY;
        float t = frameTimeCounter * (0.55 + 0.25 * other) + own * 90.0;
        t += 0.5 * sin(t * 1.7);
        at = start + vec3(sin(t) * 1.5 + 0.35 * sin(t * 5.3), 0.55 + 0.35 * sin(t * 0.8 + other * 6.0) + 0.16 * sin(t * 7.9), cos(t * 0.7) * 1.5 + 0.35 * cos(t * 4.7));
        size = max(0.105, 0.0024 * length(at)) * glow;
        // The wings open and close.
        side.x *= 0.30 + 0.70 * abs(sin(frameTimeCounter * (7.0 + 3.0 * other) + own * 50.0));
        glow = other;
    } else {
        kind = SEED;
        // It climbs out of the grass, sails off and starts again, unseen at both ends.
        float age = fract(frameTimeCounter / 18.0 + other);
        at = start + vec3(WIND_DIR * age * 7.0, 0.0).xzy * windForce();
        at += vec3(sin(age * 23.0 + own * 6.0) * 0.35, 0.3 + 2.4 * age + 0.25 * sin(age * 31.0), cos(age * 19.0) * 0.35);
        size = max(0.035, 0.0018 * length(at)) * glow * smoothstep(0.0, 0.12, age) * smoothstep(1.0, 0.85, age);
    }
    vec3 right = vec3(gbufferModelViewInverse[0].xyz);
    vec3 up = vec3(gbufferModelViewInverse[1].xyz);
    // The picture runs down, the world up; this keeps the front of the face towards the player.
    scene = at + (right * side.x - up * side.y) * size;
    uv = sign(side);
    return kind;
}
#else
// Colour of a butterfly at a place on its face, in the big pixels of the game. Alpha 0 = beside the wings.
vec4 butterfly(vec2 place, float own) {
    vec2 p = (floor(place * 5.0) + 0.5) / 5.0;
    float x = abs(p.x);
    bool upper = length((vec2(x, p.y) - vec2(0.52, -0.36)) / vec2(0.50, 0.56)) < 1.0;
    bool lower = length((vec2(x, p.y) - vec2(0.36, 0.44)) / vec2(0.36, 0.46)) < 1.0;
    if (!upper && !lower) return vec4(0.0);
    vec3 wing = own < 0.30 ? vec3(0.95, 0.82, 0.30) : own < 0.55 ? vec3(0.28, 0.55, 0.95) : own < 0.80 ? vec3(0.95, 0.45, 0.14) : vec3(0.93, 0.92, 0.88);
    if (x < 0.12) wing = vec3(0.05, 0.04, 0.03);
    else if (x > 0.78 || p.y < -0.72) wing *= 0.22; // dark rim
    return vec4(wing * wing, 1.0);
}

// Light of a firefly at a place on its face: a bright heart and a soft rim.
vec3 fireflyLight(vec2 place, float glow) {
    float far2 = dot(place, place);
    return vec3(0.78, 1.0, 0.22) * (exp(-far2 * 5.0) * 8.0 + 0.6) * glow;
}
#endif
#endif

#if defined FL_OVERWORLD && SEASONS > 0 && defined FL_VERTEX
uniform int worldDay;
uniform int worldTime;

// How much of a season it is now, 0..1. 0 summer, 1 autumn, 2 winter, 3 spring; eight days each.
// A world begins in summer, which looks like the game itself.
float seasonShare(float season) {
#if SEASONS == 1
    float year = (float(worldDay - (worldDay / 32) * 32) + float(worldTime) / 24000.0) / 8.0;
    float x = mod(year - season, 4.0);
    return smoothstep(0.0, 0.15, x) * (1.0 - smoothstep(1.0, 1.15, x));
#elif SEASONS == 2
    return season == 3.0 ? 1.0 : 0.0;
#elif SEASONS == 3
    return season == 1.0 ? 1.0 : 0.0;
#else
    return season == 2.0 ? 1.0 : 0.0;
#endif
}

// Colour of leaves for the time of the year. The tint tells the trees apart: spruce, cherry and azalea
// have as much red as blue, jungle has very little red and the savanna a lot. They all stay as they are.
vec3 seasonTint(vec3 tint, vec2 world) {
    float turns = smoothstep(0.22, 0.30, tint.r) * smoothstep(0.66, 0.58, tint.r) * smoothstep(0.02, 0.08, abs(tint.r - tint.b));
    if (turns <= 0.0) return tint;
    float pick = softNoise(world / 90.0);
    vec3 autumn = mix(vec3(0.80, 0.27, 0.10), vec3(0.93, 0.62, 0.14), smoothstep(0.25, 0.70, pick));
    autumn = mix(autumn, tint, 0.75 * smoothstep(0.78, 0.92, pick)); // some trees are late
    vec3 season = tint;
    season = mix(season, autumn, seasonShare(1.0));
    season = mix(season, mix(vec3(0.60, 0.52, 0.40), vec3(0.74, 0.76, 0.74), pick), 0.75 * seasonShare(2.0));
    season = mix(season, vec3(0.62, 0.86, 0.34), 0.55 * seasonShare(3.0));
    return mix(tint, season, turns);
}
#endif

#endif
