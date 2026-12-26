// FeatherLux - glow blur. FL_BLOOM_FIRST shrinks and blurs sideways, the second pass blurs up and down.

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"

#ifdef FL_VERTEX
#include "/lib/fullscreen.glsl"
#endif

#ifdef FL_FRAGMENT

#ifdef FL_BLOOM_FIRST
const bool colortex0MipmapEnabled = true;
#endif

/* RENDERTARGETS: 3 */
out vec4 outColor0;

in vec2 vUV;

uniform sampler2D colortex0;
uniform sampler2D colortex3;
uniform float viewWidth;
uniform float viewHeight;

#include "/lib/bloom.glsl"

void main() {
    outColor0 = vec4(0.0, 0.0, 0.0, 1.0);
    int level = bloomLevelAt(vUV);
    if (level > BLOOM_LEVELS) return;
    float scale = bloomScale(level);
    vec2 corner = bloomCorner(level);
    vec2 uv = (vUV - corner) / scale;
    if (uv.y > 1.0) return;

    vec2 pixel = 2.0 / vec2(viewWidth, viewHeight);
    vec3 sum = vec3(0.0);
    float total = 0.0;
    for (int i = -4; i <= 4; i++) {
        float weight = exp(-float(i * i) * 0.14);
#ifdef FL_BLOOM_FIRST
        vec2 at = uv + vec2(float(i) * pixel.x / scale, 0.0);
        vec3 c = textureLod(colortex0, clamp(at, vec2(0.0), vec2(1.0)), float(level) + 1.0).rgb;
        c = min(c, vec3(40.0));
#else
        vec2 at = vUV + vec2(0.0, float(i) * pixel.y);
        at.y = clamp(at.y, pixel.y * 0.5, scale - pixel.y * 0.5);
        vec3 c = textureLod(colortex3, at, 0.0).rgb;
#endif
        sum += c * weight;
        total += weight;
    }
    outColor0 = vec4(sum / total, 1.0);
}

#endif
