// FeatherLux - glow blur. FL_BLOOM_FIRST shrinks and blurs sideways, the second pass blurs up and down
// and adds the copies up.

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"

#if defined FL_NETHER && defined EMBERS && !defined FL_BLOOM_FIRST
#define FL_NETHER_LIFE
#endif

#ifdef FL_VERTEX
// Both passes only fill a corner of the buffer: the lower half, then a quarter.
#ifdef FL_BLOOM_FIRST
#define FL_AREA vec2(1.0, 0.5)
#else
#define FL_AREA vec2(0.5)
#endif
#include "/lib/fullscreen.glsl"
#endif

#ifdef FL_FRAGMENT

#ifdef FL_BLOOM_FIRST
#ifdef TAA
const bool colortex6MipmapEnabled = true;
#else
const bool colortex0MipmapEnabled = true;
#endif
#endif

/* RENDERTARGETS: 3 */
out vec4 outColor0;

in vec2 vUV;

#include "/lib/picture.glsl"
uniform sampler2D colortex3;
uniform float viewWidth;
uniform float viewHeight;

#include "/lib/bloom.glsl"

#ifdef FL_NETHER_LIFE
uniform sampler2D depthtex0;
uniform int isEyeInWater;
#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/space.glsl"
#include "/lib/embers.glsl"
#endif

// Nine places in a row, read as five smooth lookups between two of them each.
const float SPOT[5] = float[5](-3.272892, -1.396517, 0.0, 1.396517, 3.272892);
const float SHARE[5] = float[5](0.083691, 0.309044, 0.214530, 0.309044, 0.083691);

void main() {
    vec2 pixel = 2.0 / vec2(viewWidth, viewHeight);
    vec3 sum = vec3(0.0);
#ifdef FL_BLOOM_FIRST
    int level = bloomLevelAt(vUV);
    float scale = bloomScale(level);
    vec2 uv = (vUV - bloomCorner(level)) / scale;
    if (level > BLOOM_LEVELS || uv.y > 1.0) { outColor0 = vec4(0.0); return; }
    for (int i = 0; i < 5; i++) {
        vec2 at = uv + vec2(SPOT[i] * pixel.x / scale, 0.0);
        vec3 c = pictureAt(clamp(at, vec2(0.0), vec2(1.0)), float(level) + 1.0).rgb;
        sum += min(c, vec3(40.0)) * SHARE[i];
    }
#else
    // All copies meet here in the space of the largest one, so the last pass reads the glow only once.
    vec2 uv = vUV * 2.0;
    float total = 0.0;
    float share = 1.0;
    float scale = 0.5;
    for (int level = 1; level <= BLOOM_LEVELS; level++) {
        vec2 at = clamp(uv * scale, pixel * 0.6, vec2(scale) - pixel * 0.6);
        float corner = 1.0 - 2.0 * scale;
        for (int i = 0; i < 5; i++) {
            float y = clamp(at.y + SPOT[i] * pixel.y, pixel.y * 0.5, scale - pixel.y * 0.5);
            sum += textureLod(colortex3, vec2(corner + at.x, y), 0.0).rgb * SHARE[i] * share;
        }
        total += share;
        share *= 0.86;
        scale *= 0.5;
    }
    sum /= total;
#ifdef FL_NETHER_LIFE
    // The last pass shows an eighth of the glow; sparks are as bright as they look here.
    if (isEyeInWater == 0) sum += embers(uv, viewWidth / viewHeight, 4.0 / viewHeight, linearDepth(textureLod(depthtex0, uv, 0.0).r)) * 8.0;
#endif
#endif
    outColor0 = vec4(sum, 1.0);
}

#endif
