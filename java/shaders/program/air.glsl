// FeatherLux - mist, distance haze and sun shafts over the finished scene.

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
uniform sampler2D colortex5;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform float viewWidth;
uniform float viewHeight;

#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/screenlight.glsl"
#include "/lib/space.glsl"
#include "/lib/clouds.glsl"
#include "/lib/fog.glsl"

void main() {
    vec4 picture = texture(colortex0, vUV);
    vec3 colour = picture.rgb;
    float depth = texture(depthtex0, vUV).r;
    // Behind stained glass the air belongs to the view beyond the pane.
    if (texture(colortex2, vUV).a < 0.5) depth = texture(depthtex1, vUV).r;
    vec3 scene = sceneFromView(viewFromScreen(vUV, depth));
    Environment env = sentEnvironment();
    colour = applyAir(colour, scene, flIsSky(depth), env);

#if defined FL_SHADOWS && defined VOLUMETRIC_LIGHT
    vec2 pixel = 2.0 / vec2(viewWidth, viewHeight);
    float own = linearDepth(depth);
    float caught = 0.0;
    float total = 0.0;
    for (int i = 0; i < 5; i++) {
        vec2 corner = i == 0 ? vec2(0.0) : vec2(i < 3 ? -0.8 : 0.8, i == 1 || i == 3 ? -0.8 : 0.8);
        vec2 uv = vUV + corner * pixel;
        float there = linearDepth(textureLod(depthtex0, uv, 0.0).r);
        float weight = 1.0 / (0.03 + abs(there - own) / own);
        caught += textureLod(colortex5, uv, 0.0).r * weight;
        total += weight;
    }
    caught /= total;
    float cosine = dot(normalize(scene), env.lightDir);
    // Broad shine plus a strong glow when looking into the light.
    float phase = min(lobe(cosine, 0.68), 0.50) * 0.95 + lobe(cosine, 0.25) * 0.85;
    vec3 tint = isEyeInWater == 1 ? UNDERWATER_FOG * 2.2 : vec3(1.0);
    float night = sunAngle < 0.5 ? 1.0 : 2.3;
    colour += env.direct * tint * (1.0 - exp(-caught * 1.6)) * phase * VL_STRENGTH * night * mix(1.7, 1.15, env.lowSun);
#endif
    outColor0 = vec4(colour, picture.a); // alpha carries the rain
}

#endif
