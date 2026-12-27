// FeatherLux - half-size pass: clouds, aurora and corner shade.

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"

#ifdef FL_VERTEX
#define FL_SEND_LIGHT
#include "/lib/fullscreen.glsl"
#endif

#ifdef FL_FRAGMENT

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

#ifdef COLORED_GLOW
const bool colortex2MipmapEnabled = true;
#endif

/* RENDERTARGETS: 4,7,3 */
out vec4 outColor0;
out vec4 outColor1;
out vec4 outColor2;

in vec2 vUV;

uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform float viewWidth;
uniform float viewHeight;
uniform sampler2D depthtex0;

#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/screenlight.glsl"
#include "/lib/space.glsl"
#include "/lib/jitter.glsl"
#include "/lib/clouds.glsl"
#include "/lib/sky.glsl"

// Share of the sky a surface can see, judged from nearby depth.
float cornerShade(vec3 view, vec3 normal, float noise) {
    const float RADIUS = 1.5;
    float blocked = 0.0;
    float angle = noise * 2.0 * FL_PI;
    for (int i = 0; i < SSAO_SAMPLES; i++) {
        float f = (float(i) + 0.5) / float(SSAO_SAMPLES);
        angle += 2.3999632;
        // Cosine-weighted direction around the normal.
        float wide = sqrt(f);
        vec3 ball = vec3(cos(angle) * wide, sin(angle) * wide, sqrt(1.0 - f));
        vec3 side = normalize(abs(normal.y) < 0.9 ? cross(normal, vec3(0.0, 1.0, 0.0)) : cross(normal, vec3(1.0, 0.0, 0.0)));
        vec3 ray = side * ball.x + cross(normal, side) * ball.y + normal * ball.z;
        float reach = RADIUS * (0.15 + 0.85 * fract(noise + float(i) * 0.618034));
        vec3 p = view + normal * 0.03 + ray * reach;
        vec3 at = screenFromView(p);
        float gap = -p.z - linearDepth(textureLod(depthtex0, at.xy, 0.0).r);
        blocked += step(0.02, gap) * smoothstep(RADIUS * 2.0, RADIUS * 0.6, gap);
    }
    return 1.0 - blocked / float(SSAO_SAMPLES);
}

// Light that reaches a surface from glowing blocks in view. Shrunken copies of the
// emission buffer stand in for many samples, so small ore specks do not flicker.
vec3 nearbyGlow(vec3 view, vec3 normal, float noise) {
#ifdef FL_NETHER
    const float REACH = 7.0;
#else
    const float REACH = 3.6;
#endif
    const int TAPS = 16;
    vec2 size = vec2(viewWidth, viewHeight);
    float spread = min(REACH * gbufferProjection[1][1] * 0.5 / max(-view.z, 0.5), 0.55);
    float world = spread * max(-view.z, 0.5) * 2.0 / gbufferProjection[1][1];
    float level = log2(max(spread * size.y * sqrt(FL_PI / float(TAPS)), 1.0)) - 0.6;
    // One look at a copy that covers the whole circle tells whether anything glows there.
    vec3 any = textureLod(colortex2, vUV, log2(max(spread * size.y * 2.0, 1.0))).rgb;
    if (any.r + any.g + any.b <= 0.0) return vec3(0.0);
    vec3 total = vec3(0.0);
    float angle = noise * 2.0 * FL_PI;
    for (int i = 0; i < TAPS; i++) {
        angle += 2.3999632;
        float r = sqrt((float(i) + noise) / float(TAPS));
        vec2 uv = vUV + vec2(cos(angle), sin(angle)) * r * spread * vec2(size.y / size.x, 1.0);
        if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) continue;
        vec3 light = textureLod(colortex2, uv, min(level, 6.0)).rgb;
        if (light.r + light.g + light.b < 0.0002) continue;
        vec3 there = viewFromScreen(uv, textureLod(depthtex0, uv, 0.0).r);
        vec3 path = there - view;
        float far2 = dot(path, path);
        vec3 l = path / sqrt(far2 + 0.0001);
        vec3 source = mat3(gbufferModelView) * unpackNormal(textureLod(colortex1, uv, 0.0).rg);
        float leaves = 0.25 + 0.75 * saturate(-dot(source, l));
        total += light * saturate(dot(normal, l) + 0.05) * leaves / (far2 + 0.35) * smoothstep(REACH * REACH, 4.0, far2);
    }
    total *= 8.0 * 3.6 * world * world / float(TAPS);
    // Neighbouring colours mix to grey; pull them apart again.
    total = max(mix(vec3(luminance(total)), total, 1.7), 0.0);
    // Soft ceiling, so a wall of ores does not outshine a torch.
    return total / (1.0 + max(total.r, max(total.g, total.b)) * 0.45);
}

void main() {
    float depth = textureLod(depthtex0, vUV, 0.0).r;
    float noise = movingNoise(gl_FragCoord.xy);
    vec3 view = viewFromScreen(vUV, depth);
    vec3 scene = sceneFromView(view);
    float dist = length(scene);
    vec3 dir = scene / dist;

    vec4 cloud = vec4(0.0, 0.0, 0.0, 1.0);
#ifdef FL_OVERWORLD
    bool open = flIsSky(depth);
    Environment env = sentEnvironment();
#if CLOUDS >= 2
    cloud = marchClouds(dir, open ? 1.0e6 : dist, noise, CLOUD_STEPS, env);
#elif CLOUDS == 1
    cloud = flatClouds(dir, open ? 1.0e6 : dist, env);
#endif
    if (open) cloud.rgb += aurora(dir, noise, env) * cloud.a;
#ifdef LIGHTNING
    vec3 strike = farStrike();
    if (strike.x > 0.0) cloud.rgb += STORM_FLASH * strikeGlow(dir, strike) * (1.0 - cloud.a) * (0.45 + 1.1 * softNoise(dir.xz / max(dir.y, 0.08) * 0.09));
#endif
#endif
    outColor0 = cloud;

    vec3 glow = vec3(0.0);
#ifdef COLORED_GLOW
    if (depth > 0.56 && dist < 48.0) {
        vec3 normal = mat3(gbufferModelView) * unpackNormal(textureLod(colortex1, vUV, 0.0).rg);
        glow = nearbyGlow(view, normal, noise) * smoothstep(48.0, 32.0, dist);
    }
#endif
    outColor2 = vec4(glow, 1.0);

    float shade = 1.0;
#ifdef SSAO
    // The hand sits in front of its own depth range and gets no corner shade.
    if (depth > 0.56 && dist < 90.0) {
        vec3 normal = mat3(gbufferModelView) * unpackNormal(textureLod(colortex1, vUV, 0.0).rg);
        shade = mix(cornerShade(view, normal, noise), 1.0, smoothstep(50.0, 90.0, dist));
    }
#endif
    outColor1 = vec4(shade, flIsSky(depth) ? -1.0 : min(-view.z, 60000.0), 0.0, 1.0); // with its distance, -1 for sky
}

#endif
