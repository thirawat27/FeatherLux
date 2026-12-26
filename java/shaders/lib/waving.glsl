// FeatherLux - wind for plants and leaves. Used by the terrain and the shadow pass,
// so a moving plant and its shadow always match.
#ifndef FL_WAVING
#define FL_WAVING

#include "/lib/wind.glsl"

// Bend of a plant tip in blocks: a lean along the wind plus a springy flutter across it.
vec2 plantBend(vec2 world, float lift) {
    float t = frameTimeCounter * WAVING_SPEED;
    float gust = gustAt(world);
    float phase = dot(world, vec2(0.83, 0.61)) - lift;
    float spring = sin(t * 2.6 - phase) * 0.6 + sin(t * 4.3 - phase * 1.7) * 0.4;
    float sideways = sin(t * 1.9 - phase * 1.3 + 1.4);
    vec2 across = vec2(-WIND_DIR.y, WIND_DIR.x);
    vec2 bend = WIND_DIR * (0.25 + 1.55 * gust + spring * (0.22 + 0.55 * gust));
    return (bend + across * sideways * (0.18 + 0.30 * gust)) * windForce();
}

// Offset in blocks for one vertex. blockId comes from block.properties.
vec3 waveOffset(int blockId, vec3 scene, vec3 toCentre, bool topHalf, float skyLight) {
    vec3 world = scene + cameraPosition;
    vec2 centre = world.xz + toCentre.xz;
    float calm = 0.10 + 0.90 * smoothstep(0.2, 0.95, skyLight);

#ifdef WAVING_PLANTS
    float height = -1.0;
    if (blockId == BLOCK_PLANT) height = topHalf ? 1.0 : 0.0;
    else if (blockId == BLOCK_CROP) height = topHalf ? 0.65 : 0.0;
    else if (blockId == BLOCK_TALL_LOWER) height = topHalf ? 0.70 : 0.0;
    else if (blockId == BLOCK_TALL_UPPER) height = topHalf ? 1.55 : 0.70;
    if (height >= 0.0) {
        vec2 sway = plantBend(centre, 0.0) * 0.135 * height * calm;
        // A bent stalk also gets lower.
        return vec3(sway.x, -0.45 * dot(sway, sway), sway.y);
    }
    if (blockId == BLOCK_HANGING) {
        vec2 sway = plantBend(centre, world.y * 0.9) * 0.050 * calm;
        return vec3(sway.x, 0.0, sway.y);
    }
    if (blockId == BLOCK_WATER_PLANT) {
        // Currents under water are slow and do not follow the gusts.
        float t = frameTimeCounter * 0.8;
        float phase = dot(centre, vec2(0.4, 0.3)) + world.y * 0.8;
        vec2 sway = WIND_DIR * sin(t - phase) * 0.075 + WIND_DIR.yx * sin(t * 0.7 - phase) * 0.040;
        return vec3(sway.x, 0.0, sway.y);
    }
#endif
#ifdef WAVING_LEAVES
    if (blockId == BLOCK_LEAVES) {
        // Branches lean with the gust, then every corner rustles a little on its own.
        float t = frameTimeCounter * WAVING_SPEED;
        float gust = gustAt(world.xz);
        vec2 sway = plantBend(world.xz, world.y * 0.55) * 0.052;
        vec3 rustle = sin(vec3(5.1, 6.3, 4.6) * t + world.yzx * 2.7 + world.zxy * 1.9) * (0.008 + 0.020 * gust) * windForce();
        return (vec3(sway.x, 0.35 * (sway.x - sway.y), sway.y) + rustle) * calm;
    }
#endif
    return vec3(0.0);
}

#endif
