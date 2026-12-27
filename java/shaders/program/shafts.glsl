// FeatherLux - half-size pass: how much sunlight the air catches on the way to each pixel.

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"

#ifdef FL_VERTEX
#define FL_SEND_LIGHT
#include "/lib/fullscreen.glsl"
#endif

#ifdef FL_FRAGMENT

/* RENDERTARGETS: 5 */
out vec4 outColor0;

in vec2 vUV;

uniform sampler2D depthtex0;

#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/screenlight.glsl"
#include "/lib/space.glsl"
#include "/lib/jitter.glsl"
#include "/lib/shadow.glsl"
#include "/lib/clouds.glsl"
#include "/lib/fog.glsl"
#include "/lib/water.glsl"

void main() {
#ifdef FL_SHADOWS
    float depth = textureLod(depthtex0, vUV, 0.0).r;
    vec3 scene = sceneFromView(viewFromScreen(vUV, depth));
    float dist = length(scene);
    vec3 dir = scene / dist;
    bool wet = isEyeInWater == 1;
    float reach = min(dist, wet ? 40.0 : shadowDistance * 0.92);

    Environment env = sentEnvironment();
    float hour = hourMist(env);
    float noise = movingNoise(gl_FragCoord.xy);
    vec3 start = (shadowProjection * (shadowModelView * vec4(0.0, 0.0, 0.0, 1.0))).xyz;
    vec3 along = (shadowProjection * (shadowModelView * vec4(dir, 0.0))).xyz;

    float caught = 0.0;
    float past = 0.0;
    for (int i = 0; i < VL_STEPS; i++) {
        // Steps grow with distance: detail near the eye, reach far away.
        float f = (float(i) + noise) / float(VL_STEPS);
        float t = reach * f * (0.35 + 0.65 * f);
        float next = (float(i) + 1.0) / float(VL_STEPS);
        float end = reach * next * (0.35 + 0.65 * next);
        vec3 p = warpShadow(start + along * t) * 0.5 + 0.5;
        float lit = solidShadow(p);
        vec3 world = cameraPosition + dir * t;
#ifdef FL_END
        float thick = 0.0005;
#else
        float thick = wet ? 0.020 : mistAt(world.y, hour) + 0.0009;
#endif

        if (lit > 0.0) {
            lit *= cloudShadow(dir * t, env.lightDir);
            if (wet) lit *= caustics(world, env.lightDir) * exp(-t * 0.04);
            caught += lit * thick * (end - past);
        }
        past = end;
    }
    outColor0 = vec4(caught, 0.0, 0.0, 1.0);
#else
    outColor0 = vec4(0.0); // the pass is switched off without shadows
#endif
}

#endif
