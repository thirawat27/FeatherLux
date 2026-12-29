// FeatherLux - rain and snow close to the player, on the sheets the game draws. The game leaves
// them out under roofs, so this keeps houses dry.
// Only the amount of drops is written, added to the alpha of the picture (which starts at 1).
// The final pass draws them after the frames are blended, because blending would wipe them out.

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/wind.glsl"
#include "/lib/storm.glsl"
#include "/lib/rain.glsl"

#ifdef FL_VERTEX

in vec3 vaPosition;
in vec4 vaColor;
in vec2 vaUV0;

uniform mat4 modelViewMatrix;
uniform mat4 projectionMatrix;
uniform mat4 textureMatrix = mat4(1.0);  // not sent for every draw
uniform mat4 gbufferModelViewInverse;

out vec2 vUV;
out vec3 vPlace;
out float vFade;
flat out int vSnow;

void main() {
    vec4 view = modelViewMatrix * vec4(vaPosition + chunkOrigin(), 1.0);
    vec3 scene = (gbufferModelViewInverse * view).xyz;
    vPlace = vec3(scene.x, scene.y + cameraPosition.y, scene.z); // sideways from the camera, which keeps small steps exact
    vUV = (textureMatrix * vec4(vaUV0, 0.0, 1.0)).xy;
    vFade = vaColor.a;
    // The game shifts snow sideways and never rain, so whole numbers mean rain.
    vSnow = abs(vaUV0.x - floor(vaUV0.x + 0.5)) > 0.0001 ? 1 : 0;

    // Both lean with the wind.
    vec3 slant = vec3(-WIND_DIR.x, 0.0, -WIND_DIR.y) * scene.y * (vSnow == 1 ? 0.16 * windForce() : rainLean());
    view.xyz += inverse(mat3(gbufferModelViewInverse)) * slant;
    gl_Position = projectionMatrix * view;
}

#endif

#ifdef FL_FRAGMENT

/* RENDERTARGETS: 0 */
out vec4 outColor0;

in vec2 vUV;
in vec3 vPlace;
in float vFade;
flat in int vSnow;

uniform sampler2D gtexture;

void main() {
    float amount = 0.0;
    vec2 stepX = dFdx(vPlace.xz);
    vec2 stepY = dFdy(vPlace.xz);
    float pixel = fwidth(vUV.x);
#ifdef RAIN_DROPS
    if (vSnow == 0) {
        // The sheet turns towards the player; its middle stays in the middle of a block.
        float turnX = dFdx(vUV.x);
        float turnY = dFdy(vUV.x);
        vec2 aside = (stepX * turnX + stepY * turnY) / max(turnX * turnX + turnY * turnY, 1.0e-9);
        vec2 block = floor(vPlace.xz - aside * (vUV.x - 0.5) + cameraPosition.xz);
        float seed = stormHash(mod(block, 512.0)) * 97.0;
        amount = rainSheet(vec2(vUV.x, vPlace.y), 3.0, 0.60, 14.0, pixel, 64.0, seed, stormForce()) * 0.42;
        // Sheets right in front of the eye would streak across the whole view.
        amount *= smoothstep(1.0, 3.0, length(vPlace.xz));
    } else {
        amount = max(texture(gtexture, vUV).a, texture(gtexture, vUV * vec2(1.0, 0.8) + vec2(0.37, 0.61)).a * 0.8);
    }
#else
    amount = texture(gtexture, vUV).a * (vSnow == 0 ? 0.45 : 1.0);
#endif
    if (amount <= 0.0) discard; // most of a sheet is empty, and blending it costs more than looking
    outColor0 = vec4(0.0, 0.0, 0.0, amount * vFade);
}

#endif
