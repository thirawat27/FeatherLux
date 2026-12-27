// FeatherLux - sun, moon and sky colour for the current time and dimension.
#ifndef FL_ENVIRONMENT
#define FL_ENVIRONMENT

#include "/lib/wind.glsl"
#include "/lib/storm.glsl"

uniform vec3 sunPosition;
uniform vec3 shadowLightPosition;
uniform float sunAngle;
uniform int moonPhase;
uniform mat4 gbufferModelViewInverse;

vec3 toWorldDir(vec3 viewDir) {
    return normalize(mat3(gbufferModelViewInverse) * viewDir);
}

#ifdef FL_NETHER
// 0..1 per biome, defined in shaders.properties; they blend over a few seconds.
uniform float flCrimson;
uniform float flWarped;
uniform float flSoul;
uniform float flAsh;

// Smoke high up, and the lit haze near the lava. Unknown biomes keep the copper look.
vec3 netherSmoke() {
    vec3 c = mix(NETHER_SMOKE, NETHER_CRIMSON * vec3(0.55, 0.30, 0.30), flCrimson);
    c = mix(c, NETHER_WARPED * vec3(0.50, 0.42, 0.50), flWarped);
    c = mix(c, NETHER_SOUL * 0.36, flSoul);
    return mix(c, NETHER_ASH * 0.62, flAsh);
}

vec3 netherHaze() {
    vec3 c = mix(NETHER_COPPER, NETHER_CRIMSON, flCrimson);
    c = mix(c, NETHER_WARPED, flWarped);
    c = mix(c, NETHER_SOUL * 0.85, flSoul);
    return mix(c, mix(NETHER_ASH, NETHER_COPPER, 0.25), flAsh);
}
#endif

#ifdef FL_OVERWORLD
// All 0..1 and blended over seconds, defined in shaders.properties.
uniform float flCold;      // snowy and frozen lands
uniform float flAfterRain; // 1 in the rain, fades over a minute and a half after it
#ifdef MOODS
uniform float flDry;   // deserts, savannas and badlands
uniform float flHumid; // swamps and jungles
uniform float flHazy;  // every day has its own amount of mist
uniform float flFair;  // and its own evening colours and clouds
#else
const float flDry = 0.0;
const float flHumid = 0.0;
const float flHazy = 0.5;
const float flFair = 0.5;
#endif
#endif

// Everything the lighting needs, all colours in linear RGB.
struct Environment {
    vec3 lightDir;   // towards the brighter of sun and moon
    vec3 sunDir;
    vec3 direct;     // direct light colour times intensity
    vec3 ambient;    // light from the open sky
    vec3 zenith;
    vec3 horizon;
    vec3 glow;       // colour around a low sun
    float lowSun;    // 1 at sunrise and sunset, 0 at noon and midnight
    float mist;      // how thick the air is
};

Environment getEnvironment() {
    Environment env;

#if defined FL_NETHER
    env.lightDir = vec3(0.0, 1.0, 0.0);
    env.sunDir = env.lightDir;
    env.direct = vec3(0.0);
    vec3 smoke = netherSmoke();
    vec3 haze = netherHaze();
    env.ambient = mix(smoke, haze, 0.40) * 0.95;
    env.zenith = smoke * 0.38;
    env.horizon = mix(smoke, haze, 0.72) * 0.95;
    env.glow = vec3(0.0);
    env.lowSun = 0.0;
    env.mist = 0.0;
#elif defined FL_END
    // The black hole hangs where the game puts its hidden sun, so shadows point away from it.
    env.lightDir = toWorldDir(shadowLightPosition);
    env.sunDir = env.lightDir;
    env.direct = mix(END_HAZE, SUN_DAWN, 0.75) * vec3(1.0, 0.92, 1.04) * 2.3;
    env.ambient = mix(END_INDIGO, END_VIOLET, 0.60) * 1.45;
    env.zenith = END_INDIGO * vec3(0.42, 0.22, 0.42);
    env.horizon = mix(END_VIOLET, END_HAZE, 0.14) * vec3(0.58, 0.42, 0.56);
    env.glow = SUN_DAWN * 0.10;
    env.lowSun = 0.0;
    env.mist = 0.0;
#else
    env.sunDir = toWorldDir(sunPosition);
    env.lightDir = toWorldDir(shadowLightPosition);

    float height = env.sunDir.y;
    float day = smoothstep(-0.10, 0.22, height);
    float low = (1.0 - smoothstep(0.10, 0.52, height)) * smoothstep(-0.22, -0.02, height);
    bool morning = sunAngle < 0.25 || sunAngle > 0.75;

    // Sunrise is apricot and pale, sunset runs from coral to violet.
    vec3 warm = morning ? SUN_DAWN : SUN_DUSK;
    // Light through the long way of air is purer in colour than the palette swatch.
    warm = pow(warm, morning ? vec3(1.0, 1.45, 1.75) : vec3(1.0, 1.10, 1.15));
#ifdef MOODS
    // Some evenings burn, others fade away in pale gold.
    warm = mix(warm, mix(SUN_DAWN, SUN_NOON, 0.25), 0.55 * smoothstep(0.55, 1.0, flFair));
#endif
    vec3 lowZenith = morning ? mix(SKY_ZENITH_DAY, SKY_VIOLET, 0.35) * vec3(1.05, 1.0, 1.10) : SKY_VIOLET * 1.15;
    vec3 lowHorizon = morning ? mix(MIST_DAWN, vec3(1.0, 0.56, 0.36), 0.62) : mix(SKY_CORAL, SUN_DAWN, 0.25);

    vec3 sun = mix(SUN_NOON, warm, low) * mix(3.7, 4.6, low) * smoothstep(0.0, 0.16, height); // dark when the moon takes over
    float phase = 0.55 + 0.45 * abs(float(moonPhase) - 4.0) / 4.0;
    vec3 moon = MOON * vec3(0.78, 0.92, 1.18) * 0.50 * phase * smoothstep(0.0, 0.15, -height);
    env.direct = sunAngle < 0.5 ? sun : moon;

    vec3 dayAmbient = mix(SHADOW_NOON, SKY_HORIZON_DAY, 0.20) * 0.92;
    vec3 lowAmbient = mix(SHADOW_NOON, lowZenith, 0.60) * 0.88;
    env.ambient = mix(NIGHT_AMBIENT * vec3(1.15, 0.92, 1.45), mix(dayAmbient, lowAmbient, low), day);

    env.zenith = mix(NIGHT_ZENITH * vec3(0.80, 0.62, 1.05), mix(SKY_ZENITH_DAY * vec3(0.72, 0.95, 1.25), lowZenith, low * 0.8), day);
    env.horizon = mix(NIGHT_AMBIENT * vec3(0.52, 0.46, 0.80), mix(SKY_HORIZON_DAY * 1.45, lowHorizon * 1.35, low), max(day, low * 0.55));
    env.glow = warm * low * 1.05 + SUN_NOON * 0.25 * day * (1.0 - low);
    env.lowSun = low;

    env.mist = mix(mix(0.30, morning ? 1.7 : 1.0, low), 0.8, smoothstep(0.0, -0.25, height));
#ifdef MOODS
    // Mornings differ most from day to day. Damp lands steam, dry ones are clear but dusty.
    env.mist *= mix(1.0, mix(0.45, 1.9, flHazy * flHazy), morning ? 0.4 + 0.6 * low : 0.4);
    env.mist *= (1.0 + 0.9 * flHumid) * (1.0 - 0.45 * flDry) * (1.0 - 0.30 * flCold);
    env.mist += 1.1 * flAfterRain * (1.0 - rainStrength) * day;
    float bright = luminance(env.horizon);
    env.horizon = mix(env.horizon, bright * vec3(1.26, 1.00, 0.68), 0.45 * flDry * day);
    env.horizon = mix(env.horizon, bright * vec3(0.84, 1.07, 0.86), 0.40 * flHumid * day);
    env.zenith *= mix(vec3(1.0), vec3(0.92, 1.00, 1.06), flCold * day);
#endif
    env.mist = (env.mist + 2.6 * rainStrength) * FOG_DENSITY;

    // Rain greys everything but keeps the blue-green tint.
    float grey = rainStrength * 0.92;
    env.direct *= 1.0 - rainStrength * 0.88;
    env.ambient = mix(env.ambient, vec3(luminance(env.ambient)) * vec3(0.90, 1.00, 1.03), grey) * (1.0 - 0.18 * rainStrength);
    env.zenith = mix(env.zenith, vec3(luminance(env.zenith)) * vec3(0.95, 1.04, 1.10), grey);
    env.horizon = mix(env.horizon, vec3(luminance(env.horizon)) * vec3(0.72, 0.79, 0.82), grey);
    env.glow *= 1.0 - rainStrength;
#ifdef LIGHTNING
    // A strike lights the clouds, and the clouds light the land.
    if (rainStrength > 0.5) {
        vec3 flash = STORM_FLASH * flashLight();
        env.ambient += flash * 0.95;
        env.zenith += flash * 0.55;
        env.horizon += flash * 0.70;
    }
#endif
#endif

    env.direct *= SUN_BRIGHTNESS;
    env.ambient *= AMBIENT_BRIGHTNESS;
    return env;
}

// Sky colour in a world direction, without sun disc, stars or clouds.
vec3 skyGradient(vec3 dir, vec3 zenith, vec3 horizon, vec3 glow, vec3 sunDir) {
    float rise = 1.0 - max(dir.y, 0.0);
    vec3 sky = mix(zenith, horizon, rise * rise * rise * sqrt(rise));
    float towardsSun = max(0.5 + 0.5 * dot(dir, sunDir), 0.0); // rounding can go below zero, which pow() may not get
    float band = exp(-abs(dir.y) * 4.5);
    sky += glow * (0.55 * pow(towardsSun, 6.0) * band + 0.45 * pow(towardsSun, 40.0));
    return sky * mix(1.0, 0.82, smoothstep(0.0, -0.4, dir.y));
}

#endif
