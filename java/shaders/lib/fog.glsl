// FeatherLux - air: valley mist, haze at the edge of the loaded world, water, lava and snow.
#ifndef FL_FOG
#define FL_FOG

uniform float far;
uniform int isEyeInWater;
uniform float blindness;
uniform float darknessFactor;
uniform ivec2 eyeBrightnessSmooth;

float hourMist(Environment env) {
    bool morning = sunAngle < 0.25 || sunAngle > 0.75;
    float mist = mix(0.30, morning ? 1.7 : 1.0, env.lowSun);
    mist = mix(mist, 0.8, smoothstep(0.0, -0.25, env.sunDir.y));
    return (mist + 2.6 * rainStrength) * FOG_DENSITY;
}

// Mist per block of travel at a world height.
float mistAt(float worldY, float hour) {
    float low = exp(-max(worldY - 64.0, 0.0) / 17.0);
    return hour * (0.00055 + 0.0042 * low);
}

// Share of light lost to mist on the way to a point.
float mistAmount(vec3 scene, float hour) {
    float dist = length(scene);
    float sum = 0.0;
    for (int i = 0; i < 4; i++) sum += mistAt(cameraPosition.y + scene.y * (float(i) + 0.5) * 0.25, hour);
    return 1.0 - exp(-sum * 0.25 * dist);
}

vec3 applyAir(vec3 colour, vec3 scene, bool sky, Environment env) {
    float dist = length(scene);
    vec3 dir = scene / max(dist, 0.001);
    float outdoors = float(eyeBrightnessSmooth.y) / 240.0;

    if (isEyeInWater == 1) {
        float d = min(dist, 96.0);
        vec3 tint = UNDERWATER_FOG * (0.06 + 0.95 * luminance(env.ambient) + 0.10 * luminance(env.direct)) * (0.25 + 0.75 * outdoors);
        tint *= 1.0 + 0.55 * dir.y;
        colour = mix(tint, colour * exp(-d * vec3(0.070, 0.016, 0.011)), exp(-d * 0.034));
    } else if (isEyeInWater == 2) {
        colour = mix(colour, vec3(1.40, 0.32, 0.05), 1.0 - exp(-min(dist, 64.0) * 1.4));
    } else if (isEyeInWater == 3) {
        colour = mix(colour, vec3(0.62, 0.74, 0.82), 1.0 - exp(-min(dist, 64.0) * 1.6));
    } else {
#if defined FL_NETHER
        // Copper light rises from the lava sea and drowns in smoke above.
        float d = sky ? far : dist;
        float y = cameraPosition.y + dir.y * min(d, 60.0);
        vec3 smoke = mix(env.horizon * 1.30, env.zenith, smoothstep(28.0, 88.0, y));
        // Slow plumes keep the haze from looking like a flat sheet.
        vec3 drift = (cameraPosition + dir * min(d, 70.0)) * vec3(0.022, 0.034, 0.022) - vec3(0.0, frameTimeCounter * 0.03, 0.0);
        smoke *= 0.72 + 0.56 * softNoise(drift.xz * 0.35 + drift.y * 0.45);
        float reach = d * 0.0105 * max(FOG_DENSITY, 0.25);
        colour = mix(colour, smoke, 1.0 - exp(-reach * (1.0 + reach * 0.35)));
#elif defined FL_END
        if (!sky) {
            vec3 air = skyGradient(dir, env.zenith, env.horizon, env.glow, env.sunDir);
            float low = exp(-max(cameraPosition.y + scene.y - 40.0, 0.0) / 26.0);
            colour = mix(colour, mix(air, END_HAZE * 0.42, 0.45), (1.0 - exp(-dist * (0.0018 + 0.0042 * low) * FOG_DENSITY)));
            colour = mix(colour, air, smoothstep(0.70, 1.0, max(length(scene.xz), abs(scene.y)) / far));
        }
#else
        vec3 flatDir = normalize(vec3(dir.x, max(dir.y, 0.0) * 0.5 + 0.03, dir.z));
        vec3 air = skyGradient(flatDir, env.zenith, env.horizon, env.glow, env.sunDir);
        float hour = hourMist(env);
        float open = sky ? 1.0 : mix(0.12, 1.0, smoothstep(0.0, 0.5, outdoors));
        float mist = mistAmount(sky ? dir * far * 1.6 : scene, hour);
        colour = mix(colour, air * mix(0.80, 1.0, open), mist * open * (sky ? 0.75 : 0.92));
        if (!sky) {
            float edge = smoothstep(0.66, 1.0, max(length(scene.xz), abs(scene.y)) / far);
            colour = mix(colour, skyGradient(dir, env.zenith, env.horizon, env.glow, env.sunDir), edge * edge);
        }
#endif
    }

    float hidden = max(blindness * smoothstep(1.0, 6.0, dist), darknessFactor * smoothstep(4.0, 18.0, dist));
    return colour * (1.0 - hidden);
}

#endif
