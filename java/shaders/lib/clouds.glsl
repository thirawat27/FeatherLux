// FeatherLux - drifting cumulus with flat bases, billowing tops and feathered edges.
// Requires common, settings, palette, environment, noise.
#ifndef FL_CLOUDS
#define FL_CLOUDS

const float CLOUD_BASE = 196.0;
#if CLOUDS == 3
const float CLOUD_DEPTH = 20.0;
#else
const float CLOUD_DEPTH = 120.0;
#endif
const float CLOUD_TILE = 4096.0; // blocks until the pattern repeats

// The clock starts anew every hour. By then the pattern has moved whole tiles, so it does not jump.
vec2 cloudDrift() {
    return -vec2(2.0, 1.0) * CLOUD_TILE / 3600.0 * frameTimeCounter;
}

// Pattern values below this are blue sky. Fair days have fewer clouds.
float clearSky() {
#ifdef FL_OVERWORLD
    float fair = (flFair - 0.5) * 0.16;
#else
    float fair = 0.0;
#endif
    return mix(0.56 + fair, 0.08, rainStrength) - (CLOUD_COVER - 1.0) * 0.30;
}

#if CLOUDS == 3
// Blocky clouds: square cells with softly rounded corners.
const float CLOUD_CELL = 22.0;

float cellCover(vec2 cell) {
    vec2 uv = (cell + 0.5) * CLOUD_CELL / CLOUD_TILE;
    float n = softNoise(uv) * 0.60 + softNoise(uv * 4.0 + 0.37) * 0.40;
    return step(clearSky(), n);
}

float blockCover(vec2 world) {
    vec2 spot = (world + cloudDrift()) / CLOUD_CELL - 0.5;
    vec2 cell = floor(spot);
    vec2 f = smoothstep(0.36, 0.64, spot - cell);
    float a = mix(cellCover(cell), cellCover(cell + vec2(1.0, 0.0)), f.x);
    float b = mix(cellCover(cell + vec2(0.0, 1.0)), cellCover(cell + vec2(1.0, 1.0)), f.x);
    return mix(a, b, f.y);
}
#endif

// Signed amount of cloud over a spot: above zero means cloud.
float cloudCover(vec2 world) {
#if CLOUDS == 3
    return blockCover(world) * 0.40 - 0.16;
#else
    vec2 uv = (world + cloudDrift()) / CLOUD_TILE;
    float n = softNoise(uv) * 0.62 + softNoise(uv * 4.0 + 0.37) * 0.38;
    return n - clearSky();
#endif
}

float cloudDensity(vec3 world, float cover, bool fine) {
    float h = (world.y - CLOUD_BASE) / CLOUD_DEPTH;
#if CLOUDS == 3
    float slab = smoothstep(0.0, 0.10, h) * smoothstep(1.0, 0.90, h);
    return smoothstep(0.10, 0.90, saturate(cover * 4.2) * slab) * 0.55;
#endif
    // Thick clouds grow taller; the rounded profile keeps the base flat.
    float body = cover * 3.4 - h * h * 1.15 - 0.06;
    body = min(body, h * 9.0);
    if (body <= -0.25) return 0.0;
    vec3 p = world + vec3(cloudDrift().x, -frameTimeCounter * 0.6, cloudDrift().y);
    float puff = latticeNoise(p / 34.0);
    float carve = (1.0 - puff) * 0.72;
    if (fine) carve += (1.0 - latticeNoise(p / 13.0)) * 0.30 + (1.0 - latticeNoise(p / 5.5)) * 0.10;
    else carve += 0.20;
    return saturate((body - carve + 0.34) * 1.5) * smoothstep(0.0, 0.05, h) * smoothstep(1.0, 0.80, h);
}

float lobe(float cosine, float g) {
    float g2 = g * g;
    return (1.0 - g2) / (4.0 * FL_PI * pow(1.0 + g2 - 2.0 * g * cosine, 1.5));
}

// dir: world direction, limit: distance to the first solid thing. rgb = light, a = what shines through.
vec4 marchClouds(vec3 dir, float limit, float noise, int steps, Environment env) {
    float below = CLOUD_BASE - cameraPosition.y;
    float above = below + CLOUD_DEPTH;
    if (abs(dir.y) < 0.004) dir.y = dir.y < 0.0 ? -0.004 : 0.004;
    float near = below / dir.y;
    float end = above / dir.y;
    if (near > end) { float swap = near; near = end; end = swap; }
    near = max(near, 0.0);
    end = min(min(end, limit), near + 760.0);
    if (end <= near || near > 7000.0) return vec4(0.0, 0.0, 0.0, 1.0);

    float stride = (end - near) / float(steps);
    float cosine = dot(dir, env.lightDir);
    float phase = min(lobe(cosine, 0.62), 0.42) * (sunAngle < 0.5 ? 1.5 : 3.4) + lobe(cosine, -0.20) * 0.9 + 0.045;
    vec3 sunlight = env.direct * phase * 3.1;
    vec3 skylight = mix(env.ambient, env.zenith, 0.25) * 0.80;
    vec3 ground = mix(env.ambient, CLOUD_SHADE * luminance(env.ambient) * 1.7, 0.6) * 0.42;

    vec3 light = vec3(0.0);
    float through = 1.0;
    float depthSum = 0.0;
    float weight = 0.0001;
    for (int i = 0; i < steps; i++) {
        float t = near + stride * (float(i) + noise);
        vec3 p = cameraPosition + dir * t;
        float cover = cloudCover(p.xz);
        if (cover < -0.04) continue;
        float d = cloudDensity(p, cover, true);
        if (d < 0.01) continue;

        // How much cloud lies between this spot and the sun.
        float shade = 0.0;
        float reach = 9.0;
        for (int j = 0; j < 3; j++) {
            vec3 q = p + env.lightDir * reach;
            shade += cloudDensity(q, cloudCover(q.xz), false) * reach * 0.9;
            reach *= 2.3;
        }
        // Two falloffs: a crisp lit rim and a slow glow deep inside.
        float sun = exp(-shade * 0.085) + 0.26 * exp(-shade * 0.016);
        float h = saturate((p.y - CLOUD_BASE) / CLOUD_DEPTH);
        vec3 glow = CLOUD_LIT * sunlight * sun * (1.0 - 0.55 * exp(-d * 5.0)) + mix(ground, skylight, sqrt(h));

        float part = 1.0 - exp(-d * stride * 0.090);
        light += glow * part * through;
        depthSum += t * part * through;
        weight += part * through;
        through *= 1.0 - part;
        if (through < 0.02) { through = 0.0; break; }
    }

    // Far clouds melt into the haze of the horizon.
    float haze = 1.0 - exp(-depthSum / weight / 2300.0);
    vec3 air = skyGradient(dir, env.zenith, env.horizon, env.glow, env.sunDir);
    light = mix(light, air * (1.0 - through), haze);
    float vanish = smoothstep(7000.0, 3800.0, near);
    return vec4(light * vanish, mix(1.0, through, vanish));
}

// A single flat layer for weak machines.
vec4 flatClouds(vec3 dir, float limit, Environment env) {
    float t = (CLOUD_BASE + 20.0 - cameraPosition.y) / (abs(dir.y) < 0.004 ? 0.004 : dir.y);
    if (t < 0.0 || t > min(limit, 7000.0)) return vec4(0.0, 0.0, 0.0, 1.0);
    vec2 p = cameraPosition.xz + dir.xz * t;
    float cover = cloudCover(p);
    float amount = smoothstep(0.0, 0.16, cover) * 0.92;
    float sun = exp(-max(cloudCover(p + env.lightDir.xz * 30.0), 0.0) * 6.0);
    vec3 light = CLOUD_LIT * env.direct * sun * 0.34 + env.ambient * 0.80;
    float haze = 1.0 - exp(-t / 2300.0);
    light = mix(light, skyGradient(dir, env.zenith, env.horizon, env.glow, env.sunDir), haze);
    amount *= smoothstep(7000.0, 3800.0, t);
    return vec4(light * amount, 1.0 - amount);
}

// Direct light left under the clouds, for a position relative to the camera.
float cloudShadow(vec3 scene, vec3 lightDir) {
#if defined FL_OVERWORLD && defined CLOUD_SHADOWS && CLOUDS > 0
    vec3 world = scene + cameraPosition;
    float climb = CLOUD_BASE + 15.0 - world.y;
    if (climb < 0.0) return 1.0;
    float cover = cloudCover(world.xz + lightDir.xz / max(lightDir.y, 0.12) * climb);
    return 1.0 - 0.62 * smoothstep(0.0, 0.15, cover);
#else
    return 1.0;
#endif
}

#endif
