// FeatherLux - what a surface is made of.
#ifndef FL_MATERIAL
#define FL_MATERIAL

struct Surface {
    vec3 albedo;     // linear RGB
    vec3 normal;     // world space
    float occlusion; // 1 = open
    float smoothness;
    float metal;
    float emission;  // multiplies albedo
    float thin;      // light passes through (leaves, grass)
};

Surface makeSurface(vec3 albedo, vec3 normal) {
    Surface s;
    s.albedo = albedo;
    s.normal = normal;
    s.occlusion = 1.0;
    s.smoothness = 0.0;
    s.metal = 0.0;
    s.emission = 0.0;
    s.thin = 0.0;
    return s;
}

// Built-in guesses from the block group and the texture colour.
// skyLight dims ore glow outdoors, where it would look painted on.
void applyBlockGroup(inout Surface s, int id, vec3 texel, float skyLight) {
    float high = max(texel.r, max(texel.g, texel.b));
    float low = min(texel.r, min(texel.g, texel.b));
    float vivid = (high - low) / max(high, 0.001);

    if (isPlant(id)) {
        s.thin = id == BLOCK_LEAVES ? 0.75 : 0.90;
    } else if (id == BLOCK_LAVA) {
        s.emission = 4.5;
    } else if (id == BLOCK_LIGHT_FULL) {
        s.emission = 4.2 * smoothstep(0.25, 0.80, high);
    } else if (id == BLOCK_LIGHT_PART) {
        s.emission = 5.5 * smoothstep(0.62, 0.95, high);
#ifdef EMISSIVE_ORES
    } else if (id == BLOCK_ORE) {
        float gem = max(smoothstep(0.24, 0.48, vivid) * smoothstep(0.28, 0.55, high), smoothstep(0.62, 0.80, high));
        s.emission = 3.2 * gem * mix(1.0, 0.18, skyLight);
    } else if (id == BLOCK_NETHER_ORE) {
        s.emission = 2.0 * smoothstep(0.45, 0.70, texel.g);
    } else if (id == BLOCK_STEM) {
        s.emission = 2.6 * smoothstep(0.42, 0.62, high) * smoothstep(0.35, 0.60, vivid);
#endif
    } else if (id == BLOCK_METAL) {
        s.metal = 1.0;
        s.smoothness = 0.50 + 0.25 * high;
    } else if (id == BLOCK_POLISHED) {
        s.smoothness = 0.55;
    }
    s.emission *= EMISSIVE_STRENGTH;
}

#ifdef PBR_MATERIALS
#ifdef MC_TEXTURE_FORMAT_LAB_PBR
#define FL_LAB_PBR
#endif
#endif

#ifdef FL_LAB_PBR
// labPBR 1.3 channels: https://shaderlabs.org/wiki/LabPBR_Material_Standard
void applyLabNormal(inout Surface s, vec4 map, mat3 tangentToWorld) {
    vec3 n = vec3(map.xy * 2.0 - 1.0, 0.0);
    n.z = sqrt(max(1.0 - dot(n.xy, n.xy), 0.0));
    s.normal = normalize(tangentToWorld * n);
    s.occlusion *= map.z;
}

void applyLabSpecular(inout Surface s, vec4 map) {
    s.smoothness = max(s.smoothness, map.r);
    if (map.g > 229.5 / 255.0) s.metal = 1.0;
    float scatter = (map.b * 255.0 - 64.0) / 191.0;
    s.thin = max(s.thin, saturate(scatter));
    // Alpha 255 means "no emission data".
    if (map.a < 254.5 / 255.0) s.emission = max(s.emission, map.a * 4.0 * EMISSIVE_STRENGTH);
}
#endif

#endif
