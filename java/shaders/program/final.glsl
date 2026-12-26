// FeatherLux - last step: glow, exposure, tone, colour grade and dither.

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"

#ifdef FL_VERTEX
#include "/lib/fullscreen.glsl"
#endif

#ifdef FL_FRAGMENT

out vec4 outColor0;

in vec2 vUV;

uniform sampler2D colortex0;
uniform float viewWidth;
uniform float viewHeight;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;

#include "/lib/tonemap.glsl"
#ifdef BLOOM
uniform sampler2D colortex3;
#include "/lib/bloom.glsl"

vec3 glow() {
    vec2 pixel = 2.0 / vec2(viewWidth, viewHeight);
    vec3 sum = vec3(0.0);
    float total = 0.0;
    float weight = 1.0;
    for (int i = 1; i <= BLOOM_LEVELS; i++) {
        float scale = bloomScale(i);
        vec2 corner = bloomCorner(i);
        // Four half-pixel taps hide the coarse grid of the small copies.
        for (int j = 0; j < 4; j++) {
            vec2 shift = vec2(j < 2 ? -0.5 : 0.5, j == 0 || j == 2 ? -0.5 : 0.5) * pixel;
            vec2 at = clamp(vUV * scale + shift, pixel * 0.6, vec2(scale) - pixel * 0.6);
            sum += textureLod(colortex3, corner + at, 0.0).rgb * weight;
        }
        total += weight * 4.0;
        weight *= 0.86;
    }
    return sum / total;
}
#endif

#if DEBUG_VIEW == 1
#include "/lib/debug.glsl"
#endif
#if DEBUG_VIEW == 2 || defined FL_OVERWORLD
uniform sampler2D depthtex0;
#endif

#ifdef FL_OVERWORLD
#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/space.glsl"
#include "/lib/rain.glsl"

// Rain and snow in front of the finished picture. around = blurred light of the scene.
vec3 addRain(vec3 colour, vec3 around) {
    float amount = max(texture(colortex0, vUV).a - 1.0, 0.0);
#ifdef RAIN_DROPS
    if (isEyeInWater == 0 && flRain > 0.0) {
        vec3 scene = sceneFromView(viewFromScreen(vUV, texture(depthtex0, vUV).r));
        float dist = length(scene);
        float outdoors = smoothstep(0.05, 0.60, float(eyeBrightnessSmooth.y) / 240.0);
        float pixel = 2.0 / (viewHeight * gbufferProjection[1][1]);
        amount += farRain(scene / dist, dist, pixel) * flRain * outdoors * rainStrength;
    }
#endif
    if (amount <= 0.0) return colour;
    Environment env = getEnvironment();
    // A drop bends the bright sky and the lamps around it towards the eye.
    vec3 light = env.ambient * 0.40 + env.horizon * 0.35 + around * 0.45;
    return mix(colour, light, min(1.0 - exp(-amount * 0.95), 0.45));
}
#endif

void main() {
    vec3 colour = texture(colortex0, vUV).rgb;

#ifdef SHARPEN
    vec2 pixel = 1.0 / vec2(viewWidth, viewHeight);
    vec3 n = texture(colortex0, vUV + vec2(0.0, pixel.y)).rgb;
    vec3 s = texture(colortex0, vUV - vec2(0.0, pixel.y)).rgb;
    vec3 e = texture(colortex0, vUV + vec2(pixel.x, 0.0)).rgb;
    vec3 w = texture(colortex0, vUV - vec2(pixel.x, 0.0)).rgb;
    // Stay inside the range of the neighbours, so no bright outlines appear.
    vec3 low = min(colour, min(min(n, s), min(e, w)));
    vec3 high = max(colour, max(max(n, s), max(e, w)));
    colour = clamp(colour + (colour * 4.0 - n - s - e - w) * 0.16, low, high);
#endif

#ifdef BLOOM
    float amount = 0.085 * BLOOM_STRENGTH;
#ifdef FL_NETHER
    amount *= 1.5;
#endif
    if (isEyeInWater > 0) amount *= 2.0;
    vec3 around = glow();
    colour = mix(colour, around, min(amount, 0.5));
#else
    vec3 around = colour;
#endif
#ifdef FL_OVERWORLD
    if (rainStrength > 0.0) colour = addRain(colour, around);
#endif

    float exposure = EXPOSURE;
#ifdef FL_OVERWORLD
    // Eyes open up a little underground.
    exposure *= mix(1.32, 1.0, smoothstep(0.0, 0.8, float(eyeBrightnessSmooth.y) / 240.0));
#endif
    colour = grade(featherCurve(colour * exposure));

#ifdef VIGNETTE
    vec2 away = vUV - 0.5;
    colour *= 1.0 - 0.42 * smoothstep(0.12, 0.62, dot(away, away));
#endif

    colour = toDisplay(colour);
    // One step of dither hides banding in the smooth sky.
    colour += (screenNoise(gl_FragCoord.xy) - 0.5) / 255.0;

#if DEBUG_VIEW == 1
    colour = drawNumber(colour, gl_FragCoord.xy, MC_VERSION);
#endif
#if DEBUG_VIEW == 2
    // Near is dark and far is bright when the depth convention is right.
    colour = vec3(pow(texture(depthtex0, vUV).r, 64.0));
#endif
    outColor0 = vec4(colour, 1.0);
}

#endif
