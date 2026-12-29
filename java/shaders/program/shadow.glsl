// FeatherLux - draws the world from the sun or moon into the shadow map.

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#include "/lib/shadow.glsl"

#ifdef FL_VERTEX

in vec3 vaPosition;
in vec4 vaColor;
in vec2 vaUV0;
in ivec2 vaUV2;
in vec3 mc_Entity;
in vec2 mc_midTexCoord;
in vec3 at_midBlock;

uniform mat4 modelViewMatrix;
uniform mat4 projectionMatrix;
uniform mat4 textureMatrix = mat4(1.0);  // not sent for every draw
uniform mat4 shadowModelViewInverse;

#include "/lib/noise.glsl"
#include "/lib/waving.glsl"

out vec4 vTint;
out vec2 vUV;
flat out int vBlock;

void main() {
    vec4 view = modelViewMatrix * vec4(vaPosition + chunkOrigin(), 1.0);
    vTint = vaColor;
    vUV = (textureMatrix * vec4(vaUV0, 0.0, 1.0)).xy;
    vBlock = int(mc_Entity.x + 0.5);

    vec3 scene = (shadowModelViewInverse * view).xyz;
    bool topHalf = vaUV0.y < mc_midTexCoord.y;
    vec3 wave = waveOffset(vBlock, scene, at_midBlock / 64.0, topHalf, lightLevels(vec2(vaUV2)).y);
    view.xyz += inverse(mat3(shadowModelViewInverse)) * wave;

    // Far away a tuft of grass is smaller than a texel of the map and only makes it flicker.
    if (isPlant(vBlock) && vBlock != BLOCK_LEAVES && dot(scene, scene) > 40.0 * 40.0) {
        gl_Position = vec4(0.0, 0.0, 2.0, 1.0); // outside the map
        return;
    }

    vec4 clip = projectionMatrix * view;
    gl_Position = vec4(warpShadow(clip.xyz), 1.0);
}

#endif

#ifdef FL_FRAGMENT

out vec4 outColor0;

in vec4 vTint;
in vec2 vUV;
flat in int vBlock;

uniform sampler2D gtexture;

void main() {
    vec4 colour = texture(gtexture, vUV);
    if (colour.a < 0.1) discard;
    colour.rgb *= vTint.rgb;
    if (vBlock == BLOCK_WATER) colour = vec4(0.72, 0.93, 0.92, 0.35);
    outColor0 = colour;
}

#endif
