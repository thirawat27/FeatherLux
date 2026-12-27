// FeatherLux - smears the picture along the way the camera moves, as a film camera does.
// Runs after the glow is made, so bright things do not glow twice.

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"

#ifdef FL_VERTEX
#include "/lib/fullscreen.glsl"
#endif

#ifdef FL_FRAGMENT

/* RENDERTARGETS: 0 */
out vec4 outColor0;

in vec2 vUV;

#include "/lib/picture.glsl"
uniform sampler2D depthtex0;
uniform float frameTime;
uniform vec3 previousCameraPosition;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;

#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/space.glsl"
#include "/lib/jitter.glsl"

void main() {
    vec4 now = picture(vUV);
    outColor0 = now;
    float depth = texture(depthtex0, vUV).r;
    if (depth < 0.56) return; // the hand moves with the eye

    vec3 scene = sceneFromView(viewFromScreen(vUV, depth));
    vec4 old = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(scene + (cameraPosition - previousCameraPosition), 1.0));
    if (old.w <= 0.05) return;
    // A shutter that stays open for 1/120 s looks the same at every frame rate.
    vec2 path = (vUV - (old.xy / old.w * 0.5 + 0.5)) * min(0.0083 / max(frameTime, 0.001), 1.0);
    path *= min(1.0, 0.035 / max(length(path), 0.00001)); // a teleport must not wipe the picture
    if (dot(path, path) < 1.0e-6) return;

    vec3 sum = now.rgb;
    float total = 1.0;
    float noise = movingNoise(gl_FragCoord.xy);
    for (int i = 0; i < 7; i++) {
        vec2 uv = vUV + path * ((float(i) + noise) / 7.0 - 0.5);
        if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) continue;
        if (textureLod(depthtex0, uv, 0.0).r < 0.56) continue;
        sum += pictureAt(uv, 0.0).rgb;
        total += 1.0;
    }
    outColor0 = vec4(sum / total, now.a); // alpha carries the rain
}

#endif
