// FeatherLux - blends each frame with the last ones for smooth, calm edges.

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"

#ifdef FL_VERTEX
#include "/lib/fullscreen.glsl"
#endif

#ifdef FL_FRAGMENT

/* RENDERTARGETS: 6 */
out vec4 outColor0;

in vec2 vUV;

uniform sampler2D colortex0;
uniform sampler2D colortex6;
uniform sampler2D depthtex0;
uniform float viewWidth;
uniform float viewHeight;
uniform vec3 previousCameraPosition;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;

#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/space.glsl"

// Weighting by brightness stops single hot pixels from flickering.
vec3 calm(vec3 c) { return c / (1.0 + luminance(c)); }
vec3 wake(vec3 c) { return c / max(1.0 - luminance(c), 0.0005); }

// Sharp history lookup: a cubic filter folded into five taps.
vec3 oldPicture(vec2 uv, vec2 size) {
    vec2 spot = uv * size;
    vec2 centre = floor(spot - 0.5) + 0.5;
    vec2 f = spot - centre;
    vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
    vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
    vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
    vec2 w3 = f * f * (-0.5 + 0.5 * f);
    vec2 w12 = w1 + w2;
    vec2 a = (centre - 1.0) / size;
    vec2 b = (centre + w2 / w12) / size;
    vec2 c = (centre + 2.0) / size;
    vec4 sum = vec4(textureLod(colortex6, b, 0.0).rgb, 1.0) * w12.x * w12.y;
    sum += vec4(textureLod(colortex6, vec2(b.x, a.y), 0.0).rgb, 1.0) * w12.x * w0.y;
    sum += vec4(textureLod(colortex6, vec2(a.x, b.y), 0.0).rgb, 1.0) * w0.x * w12.y;
    sum += vec4(textureLod(colortex6, vec2(c.x, b.y), 0.0).rgb, 1.0) * w3.x * w12.y;
    sum += vec4(textureLod(colortex6, vec2(b.x, c.y), 0.0).rgb, 1.0) * w12.x * w3.y;
    return max(sum.rgb / sum.a, vec3(0.0));
}

void main() {
    vec2 size = vec2(viewWidth, viewHeight);
    vec2 pixel = 1.0 / size;
    vec3 now = calm(max(texture(colortex0, vUV).rgb, vec3(0.0)));

    // Range of colours around this pixel, and the closest depth for moving edges.
    vec3 sum = now;
    vec3 squares = now * now;
    vec2 nearest = vUV;
    float depth = textureLod(depthtex0, vUV, 0.0).r;
    // Straight to the pixel: the smooth filter would cost more and give the same.
    ivec2 here = ivec2(gl_FragCoord.xy);
    ivec2 last = ivec2(size) - 1;
    for (int i = 0; i < 8; i++) {
        int cell = i < 4 ? i : i + 1;
        ivec2 move = ivec2(cell - (cell / 3) * 3 - 1, cell / 3 - 1);
        ivec2 at = clamp(here + move, ivec2(0), last);
        vec2 uv = vUV + vec2(move) * pixel;
        vec3 c = calm(max(texelFetch(colortex0, at, 0).rgb, vec3(0.0)));
        sum += c;
        squares += c * c;
        if ((cell & 1) == 1) continue; // the four corners are enough to find an edge
        float d = texelFetch(depthtex0, at, 0).r;
        if (d < depth) { depth = d; nearest = uv; }
    }
    vec3 mean = sum / 9.0;
    vec3 spread = sqrt(max(squares / 9.0 - mean * mean, vec3(0.0))) * 1.25 + 0.0006;

    vec2 before = vUV;
    if (depth > 0.56) { // the hand, and its outline, move with the eye
        vec3 scene = sceneFromView(viewFromScreen(nearest, depth));
        vec4 old = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(scene + (cameraPosition - previousCameraPosition), 1.0));
        // A place behind the old camera has no past.
        before = old.w > 0.0 ? before + old.xy / old.w * 0.5 + 0.5 - nearest : vec2(-1.0);
    }

    vec3 result = now;
    if (before.x > 0.0 && before.x < 1.0 && before.y > 0.0 && before.y < 1.0) {
        vec3 past = calm(oldPicture(before, size));
        if (any(isnan(past)) || any(isinf(past))) past = mean;
        // Pull history back inside the range without changing its hue.
        vec3 offset = past - mean;
        vec3 ratio = abs(offset) / spread;
        float most = max(ratio.r, max(ratio.g, ratio.b));
        if (most > 1.0) past = mean + offset / most;
        float speed = length((before - vUV) * size);
        result = mix(past, now, mix(0.07, 0.16, saturate(speed * 0.1)));
    }
    result = wake(result);
    outColor0 = vec4(result, texture(colortex0, vUV).a); // alpha carries the rain
}

#endif
