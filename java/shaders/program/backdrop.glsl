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
#include "/lib/sky.glsl"

void main() {
    vec3 colour = texture(colortex0, vUV).rgb;
    float depth = texture(depthtex0, vUV).r;
    bool sky = flIsSky(depth);
    float own = linearDepth(depth);

    // Blend the four nearest half-size pixels that belong to the same surface.
    vec2 size = floor(vec2(viewWidth, viewHeight) * 0.5);
    vec2 spot = vUV * size - 0.5;
    vec2 base = floor(spot);
    vec2 f = spot - base;
    vec4 cloud = vec4(0.0);
    vec3 glow = vec3(0.0);
    float shade = 0.0;
    float total = 0.0;
    for (int i = 0; i < 4; i++) {
        vec2 corner = vec2(float(i - (i / 2) * 2), float(i / 2));
        vec2 uv = (base + corner + 0.5) / size;
        float there = textureLod(depthtex0, uv, 0.0).r;
        vec2 share = mix(1.0 - f, f, corner);
        float weight = share.x * share.y + 0.001;
        if (flIsSky(there) != sky) weight *= 0.0005;
        else if (!sky) weight /= 0.02 + abs(linearDepth(there) - own) / own;
        cloud += textureLod(colortex4, uv, 0.0) * weight;
        glow += textureLod(colortex3, uv, 0.0).rgb * weight;
        shade += textureLod(colortex7, uv, 0.0).r * weight;
        total += weight;
    }
    cloud /= total;
    shade /= total;
    glow /= total;

    if (sky) {
        vec3 dir = normalize(sceneFromView(viewFromScreen(vUV, 1.0)));
        Environment env = sentEnvironment();
        colour += skyGradient(dir, env.zenith, env.horizon, env.glow, env.sunDir) + celestial(dir, env);
    } else {
#ifdef SSAO
        // Bright, sunlit pixels keep more of their light.
        float keep = smoothstep(0.15, 1.6, luminance(colour)) * 0.6;
        shade = mix(shade * shade, 1.0, keep);
        colour *= mix(vec3(0.16, 0.19, 0.21), vec3(1.0), shade);
#endif
#ifdef COLORED_GLOW
        // Surface colour: brightness was stored, hue is read from the picture.
        float pale = texture(colortex2, vUV).a / 0.45;
        vec3 hue = colour / max(luminance(colour), 0.0001);
        colour += glow * mix(vec3(1.0), min(hue, vec3(2.5)), 0.5) * mix(0.16, pale > 0.0 ? pale : 0.25, 0.6);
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
