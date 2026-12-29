// FeatherLux - paints the sky and clouds, and settles soft shade into corners.

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"

#ifdef FL_VERTEX
#define FL_SEND_LIGHT
#include "/lib/fullscreen.glsl"
#endif

#ifdef FL_FRAGMENT

// The buffers are described here because this pass always runs.
/*
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA16;
const int colortex2Format = RGBA16;
const int colortex3Format = R11F_G11F_B10F;
const int colortex4Format = RGBA16F;
const int colortex5Format = R16F;
const int colortex6Format = RGBA16F;
const int colortex7Format = RG16F;
*/
const vec4 colortex0ClearColor = vec4(0.0, 0.0, 0.0, 1.0);
const vec4 colortex1ClearColor = vec4(0.5, 0.5, 0.0, 0.0);
const bool colortex6Clear = false;

/* RENDERTARGETS: 0 */
out vec4 outColor0;

in vec2 vUV;

uniform sampler2D colortex0;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
uniform sampler2D colortex4;
uniform sampler2D colortex7;
uniform sampler2D depthtex0;
uniform float viewWidth;
uniform float viewHeight;

#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/screenlight.glsl"
#include "/lib/space.glsl"
#include "/lib/clouds.glsl"
#include "/lib/sky.glsl"
#include "/lib/wonders.glsl"

void main() {
    vec3 colour = texture(colortex0, vUV).rgb;
    float depth = texture(depthtex0, vUV).r;
    bool sky = flIsSky(depth);
    float own = linearDepth(depth);

#ifdef FL_HALF_PASS
    // Blend the four nearest half-size pixels that belong to the same surface.
    vec2 size = floor(vec2(viewWidth, viewHeight) * 0.5);
    vec2 spot = vUV * size - 0.5;
    vec2 base = floor(spot);
    vec2 f = spot - base;
#ifdef FL_OVERWORLD
    // Land below the clouds has none in front of it.
    bool cloudy = sky || cameraPosition.y + max(sceneFromView(viewFromScreen(vUV, depth)).y, 0.0) > CLOUD_BASE;
#else
    const bool cloudy = false;
#endif
    vec4 cloud = vec4(0.0);
    vec3 glow = vec3(0.0);
    float shade = 0.0;
    float total = 0.0;
    for (int i = 0; i < 4; i++) {
        vec2 corner = vec2(float(i - (i / 2) * 2), float(i / 2));
        ivec2 at = clamp(ivec2(base + corner), ivec2(0), ivec2(size) - 1);
        vec2 dim = texelFetch(colortex7, at, 0).rg; // shade, distance or -1 for sky
        vec2 share = mix(1.0 - f, f, corner);
        float weight = share.x * share.y + 0.001;
        if ((dim.g < 0.0) != sky) weight *= 0.0005;
        else if (!sky) weight /= 0.02 + abs(dim.g - own) / own;
        if (cloudy) cloud += texelFetch(colortex4, at, 0) * weight;
        if (!sky) {
            glow += texelFetch(colortex3, at, 0).rgb * weight;
            shade += dim.r * weight;
        }
        total += weight;
    }
    cloud = cloudy ? cloud / total : vec4(0.0, 0.0, 0.0, 1.0);
    shade /= total;
    glow /= total;
#else
    // Flat clouds are so cheap that they are drawn right here, at full size.
    vec4 cloud = vec4(0.0, 0.0, 0.0, 1.0);
#if defined FL_OVERWORLD && (CLOUDS == 1 || defined LIGHTNING)
    vec3 far3 = sceneFromView(viewFromScreen(vUV, depth));
    float dist = length(far3);
    vec3 way = far3 / dist;
    if (sky || cameraPosition.y + max(far3.y, 0.0) > CLOUD_BASE) {
#if CLOUDS == 1
        cloud = flatClouds(way, sky ? 1.0e6 : dist, sentEnvironment());
#endif
#ifdef LIGHTNING
        vec3 strike = farStrike();
        if (strike.x > 0.0) cloud.rgb += cloudFlash(way, strike) * (1.0 - cloud.a);
#endif
    }
#endif
#endif

    if (sky) {
        vec3 dir = normalize(sceneFromView(viewFromScreen(vUV, 1.0)));
        Environment env = sentEnvironment();
        colour += skyGradient(dir, env.zenith, env.horizon, env.glow, env.sunDir) + celestial(dir, env);
#if defined FL_OVERWORLD && defined SHOOTING_STARS
        float night = smoothstep(-0.06, -0.20, env.sunDir.y) * (1.0 - rainStrength);
        if (night > 0.0) colour += shootingStar(dir) * night;
#endif
    } else {
#ifdef SSAO
        // Bright, sunlit pixels keep more of their light.
        float keep = smoothstep(0.15, 1.6, luminance(colour)) * 0.6;
        shade = mix(shade * shade, 1.0, keep);
        colour *= mix(vec3(0.16, 0.19, 0.21), vec3(1.0), shade);
#endif
#ifdef COLORED_GLOW
        if (glow.r + glow.g + glow.b > 0.0) {
            // Surface colour: brightness was stored, hue is read from the picture.
            float pale = texture(colortex2, vUV).a / 0.45;
            vec3 hue = colour / max(luminance(colour), 0.0001);
            colour += glow * mix(vec3(1.0), min(hue, vec3(2.5)), 0.5) * mix(0.16, pale > 0.0 ? pale : 0.25, 0.6);
        }
#endif
    }
    colour = colour * cloud.a + cloud.rgb;
#if defined FL_OVERWORLD && defined LIGHTNING
    if (sky) {
        vec3 strike = farStrike();
        // The bolt hangs below the clouds, so they do not cover it.
        if (strike.x > 0.0) colour += STORM_FLASH * strikeBolt(normalize(sceneFromView(viewFromScreen(vUV, 1.0))), strike, 2.0 / (viewHeight * gbufferProjection[1][1]));
    }
#endif
    outColor0 = vec4(colour, 1.0);
}

#endif
