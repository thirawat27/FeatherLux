// FeatherLux - sun, moon, stars, aurora and the End nebula. All drawn in code, no textures.
// Requires common, settings, palette, environment, noise.
#ifndef FL_SKY
#define FL_SKY

// The sky turns around this axis; it matches sunPathRotation = -30.
const vec3 SKY_AXIS = vec3(0.0, -0.5, 0.8660254);

float hash13(vec3 p) {
    p = fract(p * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}

// Star points on a grid that turns with the sky.
vec3 stars(vec3 d, float amount) {
    vec3 total = vec3(0.0);
    for (int layer = 0; layer < 2; layer++) {
        vec3 p = d * (layer == 0 ? 95.0 : 170.0);
        vec3 cell = floor(p);
        float pick = hash13(cell + float(layer) * 91.0);
        if (pick < 0.965) continue;
        vec3 spot = vec3(hash13(cell + 7.0), hash13(cell + 13.0), hash13(cell + 29.0)) * 0.5 + 0.25;
        float size = length(p - cell - spot);
        float power = (pick - 0.965) / 0.035;
        float twinkle = 0.75 + 0.25 * sin(frameTimeCounter * (1.0 + 3.0 * spot.x) + pick * 900.0);
        vec3 tint = mix(vec3(1.0, 0.80, 0.62), vec3(0.62, 0.86, 1.0), spot.y * 2.0 - 0.5);
        total += tint * smoothstep(0.26, 0.05, size) * (0.12 + 1.5 * power * power * power) * twinkle;
    }
    return total * amount;
}

#ifdef FL_END
// Folds of violet and pale green gas that drift over a deep void, with stars behind.
vec3 endVeil(vec3 dir) {
    float t = (1800.0 - abs(frameTimeCounter - 1800.0)) * 0.024; // there and back, so the clock can start anew
    vec3 p = dir * 2.3 + vec3(t, 0.0, -t);
    // The folds move against the drift, so the gas changes its shape on the way.
    vec3 q = p * 1.4 - vec3(t, t, -t) * 1.9;
    vec3 bend = vec3(latticeNoise(q), latticeNoise(q + 17.0), latticeNoise(q + 41.0)) - 0.5;
    float a = latticeNoise(p + bend * 2.2) * 0.55 + latticeNoise(p * 2.7 + bend * 3.0) * 0.28 + latticeNoise(p * 6.1) * 0.17;
    float veil = smoothstep(0.42, 0.80, a);
    float vein = pow(1.0 - abs(2.0 * latticeNoise(p * 1.7 + bend * 2.6) - 1.0), 3.0);
    vec3 gas = END_VIOLET * vec3(1.05, 0.62, 0.95) * veil * 0.75 + END_HAZE * vec3(0.72, 1.0, 0.80) * vein * veil * 0.24;
    gas += END_HAZE * exp(-abs(dir.y - 0.05) * 9.0) * (0.05 + 0.10 * a);
    return gas + stars(dir, 0.75) * (1.0 - veil * 0.7);
}

// Streaks of gas at a place in the ring plane, 0..1. The inside runs faster than the outside, which would wind
// the streaks up into still circles. So two sets take turns, and each starts anew while it is faded out.
float ringGas(vec2 at, float radius) {
    const float TURN = 12.0; // seconds
    float speed = 3.2 / (radius * sqrt(radius));
    float sum = 0.0;
    float squares = 0.0;
    for (int i = 0; i < 2; i++) {
        float clock = frameTimeCounter / TURN + float(i) * 0.5;
        float part = fract(clock);
        float share = 1.0 - abs(2.0 * part - 1.0);
        float turn = (part - 0.5) * TURN * speed;
        float c = cos(turn), s = sin(turn);
        vec2 ring = vec2(c * at.x + s * at.y, c * at.y - s * at.x) / radius;
        float seed = (mod(floor(clock), 300.0) + float(i) * 0.5) * 7.3;
        float gas = latticeNoise(vec3(ring * 3.0, radius * 1.1 + seed)) * 0.6 + latticeNoise(vec3(ring * 6.0, radius * 5.0 + seed)) * 0.4;
        sum += (gas - 0.5) * share;
        squares += share * share;
    }
    return smoothstep(0.18, 0.82, 0.5 + sum / sqrt(squares));
}

// Follows light around a heavy body, in units of its horizon radius.
// The bent path shows the far side of the ring above and below the dark disc.
// sky is the gradient that the caller adds; it must not lighten the dark disc.
vec3 blackHole(vec3 dir, vec3 hole, vec3 sky) {
    const float AWAY = 30.0;
    const float INNER = 2.7;
    const float OUTER = 10.5;
    float ahead = dot(dir, hole);
    if (ahead < 0.84) return endVeil(dir);

    // Ring plane: tilted a little towards the viewer.
    vec3 right = normalize(cross(hole, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, hole);
    vec3 axis = normalize(up * 0.985 + hole * -0.150 + right * 0.16);
    vec3 spoke = normalize(cross(axis, right));
    vec3 cross2 = cross(axis, spoke);

    vec3 p = -hole * AWAY + dir * (AWAY * ahead - 13.0);
    vec3 v = dir;
    vec3 spin = cross(p, v);
    float h2 = dot(spin, spin);
    vec3 light = vec3(0.0);
    float through = 1.0;
    float height = dot(p, axis);
    bool fell = false;
    for (int i = 0; i < 64; i++) {
        float r = length(p);
        if (r < 1.0) { fell = true; break; }
        if (r > 13.5 && dot(p, v) > 0.0) break;
        float pace = clamp((r - 0.9) * 0.22, 0.05, 1.1);
        float r2 = r * r;
        v += p * (-1.5 * h2 / (r2 * r2 * r)) * pace;
        vec3 q = p + v * pace;
        float next = dot(q, axis);
        if (height * next < 0.0) {
            vec3 at = mix(p, q, height / (height - next));
            float radius = length(at);
            if (radius > INNER && radius < OUTER) {
                float f = (radius - INNER) / (OUTER - INNER);
                float streak = ringGas(vec2(dot(at, spoke), dot(at, cross2)), radius);
                float body = smoothstep(0.0, 0.05, f) * pow(1.0 - f, 2.1) * (0.10 + 1.45 * streak * streak);
                // Gas that rushes towards the viewer shines brighter.
                float rush = dot(normalize(cross(axis, at)), -normalize(v)) / sqrt(radius);
                float beam = pow(max(1.0 + rush * 0.85, 0.05), 3.0);
                vec3 tint = mix(vec3(1.0, 0.95, 0.88), mix(SUN_DAWN, SUN_DUSK, 0.60), smoothstep(0.02, 0.60, f));
                light += tint * body * beam * 7.5 * through;
                through *= 1.0 - saturate(body * 0.9);
            }
        }
        p = q;
        height = next;
    }
    vec3 behind = fell ? vec3(0.0) : endVeil(normalize(mix(dir, normalize(v), smoothstep(0.84, 0.95, ahead))));
    if (fell) behind = -sky;
    vec3 colour = behind * through + light;
    // Soft shine around the ring.
    float angle = acos(min(ahead, 1.0));
    if (!fell) colour += mix(SUN_DAWN, END_VIOLET, smoothstep(0.08, 0.45, angle)) * 0.55 * exp(-max(angle - 0.09, 0.0) * 9.0) * smoothstep(0.84, 0.90, ahead);
    return colour;
}
#endif

vec3 celestial(vec3 dir, Environment env) {
#if defined FL_NETHER
    return vec3(0.0);
#elif defined FL_END
#ifdef BLACK_HOLE
    return blackHole(dir, toWorldDir(shadowLightPosition), skyGradient(dir, env.zenith, env.horizon, env.glow, env.sunDir));
#else
    return endVeil(dir);
#endif
#else
    vec3 side = cross(SKY_AXIS, env.sunDir);
    vec3 turned = vec3(dot(dir, env.sunDir), dot(dir, SKY_AXIS), dot(dir, side));
    float rise = smoothstep(-0.06, 0.05, dir.y);
    float clear = 1.0 - rainStrength;
    if (rise * clear <= 0.0) return vec3(0.0);
    vec3 total = vec3(0.0);

    float night = smoothstep(0.02, -0.20, env.sunDir.y);
    if (night > 0.0) {
        total += stars(turned, night);
        // A faint river of light across the sky.
        float river = exp(-pow(abs(dot(turned, normalize(vec3(0.30, 0.55, 0.78)))) * 3.6, 2.0));
        float dust = latticeNoise(turned * 5.0) * 0.6 + latticeNoise(turned * 13.0) * 0.4;
        total += mix(NIGHT_AMBIENT, SKY_VIOLET, dust) * river * dust * dust * 0.55 * night;
    }

    if (turned.x > 0.0) {
        // A round sun: a white-hot heart, a warm rim and a wide, soft shine.
        const float SIZE = 0.058;
        float edge = length(turned.yz / turned.x) / SIZE;
        float up = smoothstep(-0.12, 0.02, env.sunDir.y);
        vec3 tint = mix(SUN_NOON, env.glow / max(luminance(env.glow), 0.001) * 0.7, env.lowSun * 0.7);
        float ball = sqrt(max(1.0 - edge * edge, 0.0)); // 1 in the middle, 0 at the rim
        // Low in the haze the disc is dim enough to show its colour.
        vec3 face = mix(tint * vec3(1.0, 0.72, 0.42), mix(tint, vec3(1.0), 0.35), sqrt(ball));
        total += face * mix(34.0, 9.0, env.lowSun) * (0.35 + 0.65 * ball) * smoothstep(1.0, 0.95, edge) * up;
        float outside = max(edge - 1.0, 0.0);
        total += tint * (1.10 * exp(-outside * 3.2) + 0.55 * exp(-outside * 0.75)) * smoothstep(0.92, 1.0, edge) * up;
    } else {
        // A big round moon with dark seas and bright craters.
        // Some hazy nights near full moon have a bigger, amber one.
        float amber = smoothstep(0.80, 0.90, flHazy) * smoothstep(0.5, 0.9, abs(float(moonPhase) - 4.0) / 4.0);
        float size = 0.072 * (1.0 + 0.35 * amber);
        vec2 face = turned.yz / max(-turned.x, 0.0001) / size;
        float edge = length(face);
        // The lit side follows the moon phase like light on a ball.
        float angle = float(moonPhase) * FL_PI * 0.25;
        vec3 ball = vec3(face, sqrt(max(1.0 - min(edge * edge, 1.0), 0.0)));
        float lit = smoothstep(-0.10, 0.30, dot(ball, vec3(0.0, sin(angle), cos(angle))));
        vec3 g = ball * 1.7 + 5.0;
        float seas = latticeNoise(g) * 0.55 + latticeNoise(g * 2.3) * 0.30 + latticeNoise(g * 5.1) * 0.15;
        float grain = latticeNoise(g * 9.0) * 0.6 + latticeNoise(g * 19.0) * 0.4;
        float ground = mix(0.42, 1.0, smoothstep(0.40, 0.58, seas)) * (0.80 + 0.40 * grain);
        float rimmed = 0.80 + 0.20 * ball.z;
        float phase = 0.35 + 0.65 * abs(float(moonPhase) - 4.0) / 4.0;
        vec3 silver = mix(mix(MOON, vec3(1.0), 0.62), vec3(1.05, 0.58, 0.26), amber);
        total += silver * (0.03 + 2.7 * lit * ground * rimmed) * smoothstep(1.0, 0.96, edge) * night;
        // Halo: a tight shine and a wide blue breath.
        float outside = max(edge - 1.0, 0.0);
        vec3 blue = mix(MOON * vec3(0.45, 0.80, 1.35), vec3(0.62, 0.34, 0.16), amber);
        total += blue * (0.42 * exp(-outside * 2.0) + 0.075 * exp(-outside * 0.42)) * phase * night * smoothstep(0.90, 1.0, edge);
    }
    return total * rise * clear;
#endif
}

// Hanging curtains, brightest at the lower hem. Only on clear nights in icy lands.
vec3 aurora(vec3 dir, float noise, Environment env) {
#if defined FL_OVERWORLD && defined AURORA
    float night = smoothstep(-0.12, -0.32, env.sunDir.y) * (1.0 - rainStrength) * flCold;
    if (night <= 0.0 || dir.y < 0.04) return vec3(0.0);
    vec3 total = vec3(0.0);
    float t = frameTimeCounter / 900.0; // whole turns when the clock starts anew
    for (int i = 0; i < 14; i++) {
        float h = (float(i) + noise) / 14.0;
        vec2 p = dir.xz / (dir.y + 0.06) * (1.0 + h * 0.55) * 0.075;
        float bend = softNoise(p * 0.7 + vec2(t, 0.0)) - 0.5;
        float fold = softNoise(vec2(p.x + bend * 0.30, p.y * 0.35 + t * 2.0));
        float curtain = pow(1.0 - abs(2.0 * fold - 1.0), 11.0);
        float rays = 0.45 + 0.55 * softNoise(vec2(p.x * 5.0 + bend * 2.0, t * 6.0));
        vec3 tint = mix(vec3(0.10, 0.95, 0.62), mix(MOON, SKY_VIOLET, 0.70), smoothstep(0.15, 0.95, h));
        total += tint * curtain * rays * exp(-h * 2.0);
    }
    float patches = smoothstep(0.15, 0.60, softNoise(dir.xz * 0.12 + t));
    return total * 0.21 * patches * night * smoothstep(0.04, 0.28, dir.y);
#else
    return vec3(0.0);
#endif
}

#endif
