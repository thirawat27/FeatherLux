// FeatherLux - objects that are not lit: lines, glows, sky pieces and overlays.
//   FL_LINE     block outline and fishing line, widened on screen
//   FL_BASIC    leash and other untextured shapes
//   FL_GLOW     beacon beams and glowing eyes
//   FL_GLINT    enchantment shimmer
//   FL_CRACKS   block breaking overlay
//   FL_HIDDEN   vanilla sun, moon and stars; deferred1 paints its own sky

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"

#ifdef FL_VERTEX

in vec3 vaPosition;
in vec4 vaColor;
in vec2 vaUV0;
#ifdef FL_LINE
in vec3 vaNormal;
#endif
uniform float viewWidth;
uniform float viewHeight;

uniform mat4 modelViewMatrix;
uniform mat4 projectionMatrix;
uniform mat4 textureMatrix = mat4(1.0);  // not sent for every draw

#include "/lib/jitter.glsl"

out vec4 vTint;
out vec2 vUV;

void main() {
    vTint = vaColor;
    vUV = (textureMatrix * vec4(vaUV0, 0.0, 1.0)).xy;
    mat4 toClip = projectionMatrix * modelViewMatrix;
    vec4 clip = toClip * vec4(vaPosition + chunkOrigin(), 1.0);

#ifdef FL_LINE
    // vaNormal holds the line direction; push each vertex sideways in pixels.
    vec4 ahead = toClip * vec4(vaPosition + chunkOrigin() + vaNormal, 1.0);
    vec2 screen = vec2(viewWidth, viewHeight);
    vec2 along = (ahead.xy / ahead.w - clip.xy / clip.w) * screen;
    along /= max(length(along), 0.0001);
    vec2 across = vec2(-along.y, along.x);
    if (across.x < 0.0) across = -across;
    float side = gl_VertexID % 2 == 0 ? 1.0 : -1.0;
    clip.xy += across * side * max(2.0, viewHeight / 540.0) / screen * clip.w;
    clip.z -= 0.0004 * clip.w; // keeps the outline in front of the block
#endif

    gl_Position = jitterClip(clip, vec2(viewWidth, viewHeight));
}

#endif

#ifdef FL_FRAGMENT

/* RENDERTARGETS: 0 */
out vec4 outColor0;

in vec4 vTint;
in vec2 vUV;

uniform sampler2D gtexture;
uniform float alphaTestRef;

#include "/lib/noise.glsl"
#include "/lib/wind.glsl"
#include "/lib/storm.glsl"

void main() {
#if defined FL_HIDDEN
    discard;
    outColor0 = vec4(0.0);
#elif defined FL_LINE || defined FL_BASIC
    vec4 colour = vTint * colorModulator;
    if (colour.a < alphaTestRef) discard;
    outColor0 = isBolt(vTint) ? boltLight() : vec4(toLinear(colour.rgb) * 0.6, colour.a);
#else
    vec4 colour = texture(gtexture, vUV) * vTint * colorModulator;
#if defined FL_CRACKS
    if (colour.a < 0.1) discard;
    outColor0 = colour; // multiplied with the block below it, so no light here
#elif defined FL_GLINT
    outColor0 = vec4(toLinear(colour.rgb) * 0.8, colour.a);
#else
    if (colour.a < alphaTestRef) discard;
    outColor0 = vec4(toLinear(colour.rgb) * 3.5 * EMISSIVE_STRENGTH, colour.a);
#endif
#endif
}

#endif
