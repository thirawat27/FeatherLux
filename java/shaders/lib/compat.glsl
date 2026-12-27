// FeatherLux - every difference between Minecraft versions and shader loaders lives in this file.
// IS_IRIS is defined by Iris (Fabric, Quilt, NeoForge) and missing in OptiFine.
// MC_VERSION = major * 10000 + minor * 100 + patch (1.21 -> 12100, 1.21.11 -> 12111, 26.3 -> 260300).
#ifndef FL_COMPAT
#define FL_COMPAT

#ifndef MC_VERSION
#define MC_VERSION 12100
#endif

// Chunk origin relative to the camera. OptiFine renamed this uniform in 1.21.2, Iris kept the old name.
#ifdef FL_VERTEX
#if MC_VERSION >= 12102 && !defined IS_IRIS
uniform vec3 modelOffset;
vec3 chunkOrigin() { return modelOffset; }
#else
uniform vec3 chunkOffset;
vec3 chunkOrigin() { return chunkOffset; }
#endif
#endif

// Tint the game sets per draw. Iris already multiplies it into vaColor. Chunks never have one,
// and from 1.21.11 on the game does not send it for them: it would stay 0 and hide the land.
#ifdef FL_FRAGMENT
#if defined IS_IRIS || defined FL_TERRAIN
const vec4 colorModulator = vec4(1.0);
#else
uniform vec4 colorModulator;
#endif
#endif

// Strength of a thunderstorm. Only Iris has it as a uniform; for OptiFine see flThunder in shaders.properties.
#ifdef IS_IRIS
uniform float thunderStrength;
float gameThunder() { return thunderStrength; }
#else
float gameThunder() { return 0.0; }
#endif

// Depth convention seen by the pack: 0 = near, 1 = far.
// 26.2+ renders with reversed depth; OptiFine and Iris convert it back for shader packs.
// Rules that keep this true: never write gl_FragDepth, never use geometry shaders,
// never read centerDepthSmooth.
bool flIsSky(float depth) {
    return depth >= 0.99999;
}

#endif
