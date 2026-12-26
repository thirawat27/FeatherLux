// FeatherLux - combines sun, sky and block light on one surface.
#ifndef FL_LIGHTING
#define FL_LIGHTING

uniform float nightVision;
uniform float darknessLightFactor;
uniform float screenBrightness;

// Warm light from torches. level is the 0..1 block light level.
vec3 blockLight(float level) {
    float near = level * level;
    float amount = near * level * (1.15 + 2.4 * near * near) + level * 0.05;
    vec3 tint = mix(BLOCK_AMBER, vec3(1.0, 0.74, 0.46), near * near);
    return tint * amount * 0.95 * BLOCK_BRIGHTNESS;
}

// Weak light that keeps unlit places readable.
vec3 restLight() {
#if defined FL_NETHER
    vec3 rest = NETHER_COPPER * 0.10;
#elif defined FL_END
    vec3 rest = END_VIOLET * 0.10;
#else
    vec3 rest = NIGHT_AMBIENT * 0.085;
#endif
    rest *= CAVE_BRIGHTNESS * (0.7 + 0.6 * screenBrightness);
    return rest + vec3(0.42, 0.50, 0.52) * nightVision;
}

// Share of light left while the Warden's darkness effect pulses.
float darknessDim() {
    return saturate(1.0 - darknessFactor * 0.35 - darknessLightFactor);
}

// Sky light as the shadow code wants it: only the Overworld has any.
#ifdef FL_OVERWORLD
#define FL_OUTDOOR light.y
#else
#define FL_OUTDOOR 1.0
#endif

vec3 shadeSurface(Surface s, Environment env, vec3 scene, vec2 light, vec3 geoNormal) {
    vec3 toEye = -normalize(scene);

#ifdef FL_OVERWORLD
    float sky = light.y * light.y * (0.35 + 0.65 * light.y);
#else
    float sky = 1.0; // the Nether and the End carry no sky light level
#endif

    float facing = dot(s.normal, env.lightDir);
    float geoFacing = dot(geoNormal, env.lightDir);
    float front = saturate(facing) * smoothstep(0.0, 0.10, geoFacing);

    // Thin leaves are lit evenly and glow when the sun is behind them.
    float through = 0.58 + 0.32 * abs(facing) + 1.60 * pow(saturate(dot(-toEye, env.lightDir)), 5.0);
    float direct = mix(front, through, s.thin);

    vec3 sun = vec3(0.0);
    if (direct > 0.0 && luminance(env.direct) > 0.0) {
#ifndef FL_NETHER
        vec3 offsetNormal = s.thin > 0.0 && geoFacing < 0.0 ? -geoNormal : geoNormal;
        sun = env.direct * sampleShadow(scene, offsetNormal, abs(geoFacing), FL_OUTDOOR);
#else
        sun = env.direct;
#endif
    }

    // Sky light: brightest from above, a little bounce from the lit ground below.
    float up = s.normal.y * 0.5 + 0.5;
    float side = 1.0 - 0.09 * abs(s.normal.x);
    vec3 ambient = env.ambient * mix(0.52, 1.0, up) * side;
    ambient += env.direct * vec3(0.95, 1.0, 0.85) * 0.055 * (1.0 - up);
    ambient *= sky;
#ifdef FL_NETHER
    // The lava sea lights everything above it from below.
    float heat = exp(-max(scene.y + cameraPosition.y - 32.0, 0.0) / 30.0);
    ambient += NETHER_COPPER * vec3(1.35, 0.80, 0.45) * heat * 1.5 * (1.0 - up);
#endif

    vec3 indirect = ambient + blockLight(light.x) + restLight();

    // Occluded corners fall towards colour, not black.
    vec3 occlusion = mix(vec3(s.occlusion), vec3(1.0), s.albedo * 0.35 * (1.0 - s.occlusion));
    vec3 diffuse = s.albedo * (sun * direct + indirect * occlusion) * (1.0 - 0.75 * s.metal);

    vec3 specular = vec3(0.0);
    if (s.smoothness > 0.05) {
        vec3 f0 = mix(vec3(0.04), s.albedo, s.metal);
        float grazing = 1.0 - saturate(dot(s.normal, toEye));
        float g2 = grazing * grazing;
        vec3 fresnel = f0 + (1.0 - f0) * g2 * g2 * grazing * s.smoothness;

        // GGX highlight.
        vec3 halfway = normalize(toEye + env.lightDir);
        float alpha = (1.0 - s.smoothness) * (1.0 - s.smoothness) + 0.01;
        float nh = saturate(dot(s.normal, halfway));
        float d = nh * nh * (alpha * alpha - 1.0) + 1.0;
        float lobe = alpha * alpha / (FL_PI * d * d);
        specular += sun * front * fresnel * min(lobe, 12.0) * 0.25;

        vec3 mirror = reflect(-toEye, s.normal);
        vec3 seen = skyGradient(mirror, env.zenith, env.horizon, env.glow, env.sunDir) * sky + indirect * 0.35;
        specular += seen * fresnel * s.smoothness * occlusion;
    }

    vec3 colour = (diffuse + specular) * darknessDim();
    return colour + s.albedo * s.emission;
}

#endif
