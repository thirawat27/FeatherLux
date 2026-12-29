// FeatherLux - every solid, cut-out and translucent object that receives light.
// Variants are chosen by the FL_* switches in each program file:
//   FL_TERRAIN   chunk geometry with block groups, wind and separate AO
//   FL_ENTITY    hurt flash and creeper flash
//   FL_NO_NORMAL particles, rain and other flat sprites
//   FL_WATER     translucent terrain

#include "/lib/settings.glsl"
#include "/lib/compat.glsl"
#include "/lib/palette.glsl"
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"

#ifdef FL_VERTEX

in vec3 vaPosition;
in vec4 vaColor;
in vec2 vaUV0;
in ivec2 vaUV2;
#ifndef FL_NO_NORMAL
in vec3 vaNormal;
#endif
#ifdef FL_TERRAIN
in vec3 mc_Entity;
in vec2 mc_midTexCoord;
in vec3 at_midBlock;
#endif
in vec4 at_tangent;

uniform mat4 modelViewMatrix;
uniform mat4 projectionMatrix;
uniform mat4 textureMatrix = mat4(1.0);  // not sent for every draw
uniform mat3 normalMatrix;

uniform float viewWidth;
uniform float viewHeight;

#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/waving.glsl"
#include "/lib/leaves.glsl"
#include "/lib/wonders.glsl"
#include "/lib/clouds.glsl"
#ifdef FL_WATER
#include "/lib/water.glsl"
#endif
#if defined FL_TERRAIN && defined MOLTEN_LAVA
#include "/lib/lava.glsl"
#endif
#include "/lib/jitter.glsl"

out vec4 vTint;
out vec2 vUV;
out vec2 vLight;
out vec3 vScene;
out vec3 vNormal;
out vec4 vTangent;
flat out int vBlock;
flat out vec3 vLightDir;
flat out vec3 vSunDir;
out vec3 vDirect; // with the shadow of the clouds, so it changes across a face
#ifdef FL_WATER
flat out vec3 vOpenDirect; // without it
#endif
flat out vec3 vAmbient;
flat out vec3 vZenith;
flat out vec3 vHorizon;
flat out vec3 vGlow;

void main() {
    vec4 view = modelViewMatrix * vec4(vaPosition + chunkOrigin(), 1.0);
    vec3 scene = (gbufferModelViewInverse * view).xyz;

    vTint = vaColor;
    vUV = (textureMatrix * vec4(vaUV0, 0.0, 1.0)).xy;
    vLight = lightLevels(vec2(vaUV2));
    vBlock = 0;

#ifdef FL_NO_NORMAL
    vNormal = vec3(0.0);
#else
    vNormal = mat3(gbufferModelViewInverse) * (normalMatrix * vaNormal);
#endif
    vTangent = vec4(mat3(gbufferModelViewInverse) * (normalMatrix * at_tangent.xyz), at_tangent.w);

#ifdef FL_TERRAIN
    vBlock = int(mc_Entity.x + 0.5);
    bool topHalf = vaUV0.y < mc_midTexCoord.y;
    vec3 wave = waveOffset(vBlock, scene, at_midBlock / 64.0, topHalf, vLight.y);
#if defined FL_WATER && defined WATER_WAVES
    // The surface may only sink below its resting height, so it never pokes out of the shore.
    // Full-height corners belong to a column with water above and stay, or gaps would open between its blocks.
    if (vBlock == BLOCK_WATER && at_midBlock.y < 0.0 && at_midBlock.y > -31.5) {
        wave.y = swell(scene.xz + cameraPosition.xz).x * 0.8 - 0.030 * WAVE_HEIGHT * windForce();
        wave.y = min(wave.y, 0.01);
    }
#endif
#if defined MOLTEN_LAVA && !defined FL_WATER
    // As with water, corners below more lava stay where they are.
    if (vBlock == BLOCK_LAVA && at_midBlock.y < 0.0 && at_midBlock.y > -31.5) wave.y = min(lavaSwell(scene.xz + cameraPosition.xz), 0.0);
#endif
#if defined FALLING_LEAVES && !defined FL_WATER
    vec3 leaf = scene;
    vec3 leafNormal;
    if (vBlock == BLOCK_LEAVES && vNormal.y < -0.5 && fallingLeaf(leaf, at_midBlock / 64.0, vUV, mc_midTexCoord, leafNormal)) {
        wave = leaf - scene;
        vNormal = leafNormal;
        vTint.a = 1.0;
    }
#endif
#if defined FL_OVERWORLD && defined WAVING_PLANTS
    // Tips that lean into a gust show their pale side, so the wind can be seen running over a meadow.
    if (topHalf && (vBlock == BLOCK_PLANT || vBlock == BLOCK_TALL_UPPER)) vTint.rgb *= 0.90 + 0.34 * gustAt(scene.xz + cameraPosition.xz) * vLight.y;
#endif
#if defined LAMP_FLICKER
    // Flames are never quite still. Slow, small and different from place to place.
    if (vLight.x > 0.0) vLight.x *= 0.985 + 0.045 * (softNoise(vec2(dot(scene + cameraPosition, vec3(0.031, 0.043, 0.037)), frameTimeCounter * 0.45)) - 0.5) * 2.0;
#endif
#if defined FL_OVERWORLD && SEASONS > 0
    if (vBlock == BLOCK_LEAVES) vTint.rgb = seasonTint(vTint.rgb, scene.xz + cameraPosition.xz);
#endif
#if defined FL_OVERWORLD && defined FIREFLIES && !defined FL_WATER
    vec3 fly = scene;
    float flyGlow;
    int life = vBlock == BLOCK_PLANT ? meadowLife(fly, at_midBlock / 64.0, vUV, mc_midTexCoord, vLight.y, toWorldDir(sunPosition).y, flyGlow) : 0;
    if (life != 0) {
        wave = fly - scene;
        vBlock = life;
        vTint.a = flyGlow;
    }
#endif
    scene += wave;
    view.xyz += (inverse(mat3(gbufferModelViewInverse)) * wave);
#endif

    vScene = scene;

    Environment env = getEnvironment();
    vLightDir = env.lightDir;
    vSunDir = env.sunDir;
    vDirect = env.direct * cloudShadow(scene, env.lightDir);
#ifdef FL_WATER
    vOpenDirect = env.direct;
#endif
    vAmbient = env.ambient;
    vZenith = env.zenith;
    vHorizon = env.horizon;
    vGlow = env.glow;

    gl_Position = jitterClip(projectionMatrix * view, vec2(viewWidth, viewHeight));
}

#endif

#ifdef FL_FRAGMENT

// Second buffer: solid surfaces fill 1 (normal, gloss), water fills 2 (normal, sky light, mark).
#if defined FL_WATER
/* RENDERTARGETS: 0,2 */
#elif !defined FL_SURFACE_DATA
/* RENDERTARGETS: 0 */
#elif defined FL_TERRAIN
/* RENDERTARGETS: 0,1,2 */
#else
/* RENDERTARGETS: 0,1 */
#endif
out vec4 outColor0;
#if defined FL_WATER || defined FL_SURFACE_DATA
out vec4 outColor1;
#endif
#if defined FL_TERRAIN && !defined FL_WATER && defined FL_SURFACE_DATA
// Light given off, and in alpha how pale the surface is (up to 0.45, lava LAVA_MARK, water 1).
out vec4 outColor2;
#endif

in vec4 vTint;
in vec2 vUV;
in vec2 vLight;
in vec3 vScene;
in vec3 vNormal;
in vec4 vTangent;
flat in int vBlock;
flat in vec3 vLightDir;
flat in vec3 vSunDir;
in vec3 vDirect;
#ifdef FL_WATER
flat in vec3 vOpenDirect;
#endif
flat in vec3 vAmbient;
flat in vec3 vZenith;
flat in vec3 vHorizon;
flat in vec3 vGlow;

uniform sampler2D gtexture;
uniform float alphaTestRef;
#ifdef FL_ENTITY
uniform vec4 entityColor;
#endif

uniform float darknessFactor;
uniform float wetness;

#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/space.glsl"
#include "/lib/material.glsl"
#include "/lib/shadow.glsl"
#include "/lib/lighting.glsl"
#include "/lib/rain.glsl"
#include "/lib/wonders.glsl"
#ifdef FL_WATER
#include "/lib/water.glsl"
#elif defined FL_TERRAIN && defined MOLTEN_LAVA
#include "/lib/lava.glsl"
#endif

#ifdef FL_LAB_PBR
uniform sampler2D normals;
uniform sampler2D specular;
#endif

void main() {
#ifdef FL_ENTITY
    if (isBolt(vTint)) {
        outColor0 = boltLight();
#ifdef FL_SURFACE_DATA
        outColor1 = vec4(0.0);
#endif
        return;
    }
#endif
#if defined FL_TERRAIN && !defined FL_WATER && defined FL_OVERWORLD && defined FIREFLIES
    if (vBlock >= FIREFLY && vBlock <= BUTTERFLY) {
        vec4 wings = vBlock == BUTTERFLY ? butterfly(vUV, vTint.a) : vec4(1.0);
        if (wings.a < 0.5 || (vBlock != BUTTERFLY && dot(vUV, vUV) > 1.0)) discard;
        if (vBlock != FIREFLY) {
            outColor0 = vec4(wings.rgb * (vDirect * 0.30 + vAmbient * 0.70), 1.0);
#ifdef FL_SURFACE_DATA
            outColor1 = vec4(0.5, 0.5, 0.0, 1.0);
            outColor2 = vec4(0.0);
#endif
            return;
        }
        vec3 light = fireflyLight(vUV, vTint.a);
        outColor0 = vec4(light, 1.0);
#ifdef FL_SURFACE_DATA
        outColor1 = vec4(0.5, 0.5, 0.0, 1.0);
        outColor2 = vec4(light / 8.0, 0.0);
#endif
        return;
    }
#endif
    vec4 texel = texture(gtexture, vUV);
    vec4 colour = texel;
#ifdef FL_TERRAIN
    // separateAo keeps the smooth-lighting shade in the alpha channel.
    colour.rgb *= vTint.rgb;
#else
    colour *= vTint;
#endif
    colour *= colorModulator;
    if (colour.a < alphaTestRef) discard;
#ifdef FL_ENTITY
    colour.rgb = mix(colour.rgb, entityColor.rgb, entityColor.a);
#endif

    Environment env;
    env.lightDir = vLightDir;
    env.sunDir = vSunDir;
    env.direct = vDirect;
    env.ambient = vAmbient;
    env.zenith = vZenith;
    env.horizon = vHorizon;
    env.glow = vGlow;
    env.lowSun = 0.0;

    // Rebuild the normal from the surface itself when the game sends none.
    vec3 normal = vNormal;
#ifdef FL_NO_NORMAL
    normal = vec3(0.0, 1.0, 0.0);
#else
    if (dot(normal, normal) < 0.25) normal = cross(dFdx(vScene), dFdy(vScene));
    normal = normalize(normal);
#endif

    Surface s = makeSurface(toLinear(colour.rgb), normal);
#ifdef FL_NO_NORMAL
    s.thin = 1.0;
#endif

#ifdef FL_TERRAIN
    s.occlusion = vTint.a;
    applyBlockGroup(s, vBlock, texel.rgb, vLight.y);
    if (isPlant(vBlock) && vBlock != BLOCK_LEAVES) s.normal = vec3(0.0, 1.0, 0.0);
#endif

#ifdef FL_LAB_PBR
#ifndef FL_NO_NORMAL
    if (dot(vTangent.xyz, vTangent.xyz) > 0.25) {
        vec3 tangent = normalize(vTangent.xyz);
        vec3 bitangent = cross(tangent, normal) * vTangent.w;
        applyLabNormal(s, texture(normals, vUV), mat3(tangent, bitangent, normal));
    }
    applyLabSpecular(s, texture(specular, vUV));
#endif
#endif

#ifdef FL_WATER
    // Only the surface shape is stored here. The composite pass colours the water,
    // because it can see the ground below and the scenery to mirror.
    if (vBlock == BLOCK_WATER) {
        float dist = length(vScene);
        vec3 wave = normal;
        if (abs(normal.y) > 0.5) {
            wave = waterNormal(vScene.xz + cameraPosition.xz, dist, length(fwidth(vScene.xz)));
#if defined FL_OVERWORLD && defined RAIN_SPLASHES
            float wet = rainStrength * flRain * smoothstep(0.88, 0.96, vLight.y) * smoothstep(26.0, 8.0, dist);
            if (wet > 0.01) {
                vec2 lean = rainRings(vScene.xz + cameraPosition.xz).xy * 0.55 * wet;
                wave = normalize(wave - vec3(lean.x, 0.0, lean.y));
            }
#endif
            wave *= sign(normal.y);
        }
        float stored = packWater(vLight.y, dist);
        outColor0 = vec4(waterVeil(unpackWater(stored).x, vOpenDirect, vAmbient, vHorizon), WATER_VEIL);
        outColor1 = vec4(packNormal(wave), stored, 1.0);
        return;
    }
#endif

#if defined FL_TERRAIN && !defined FL_WATER && defined MOLTEN_LAVA
    if (vBlock == BLOCK_LAVA) moltenRock(s, vScene + cameraPosition, normal, luminance(texel.rgb));
#endif

    float gloss = s.smoothness * (1.0 - s.metal);
#if defined FL_TERRAIN && defined FL_OVERWORLD && defined PUDDLES
    if (wetness > 0.01 && normal.y > 0.9 && !isPlant(vBlock)) {
        vec3 world = vScene + cameraPosition;
        float open = smoothstep(0.88, 0.96, vLight.y) * wetness;
        float pool = smoothstep(0.52, 0.66, softNoise(world.xz / 37.0) * 0.7 + softNoise(world.zx / 11.0) * 0.3);
        s.albedo *= 1.0 - open * mix(0.22, 0.45, pool);
        gloss = max(gloss, open * mix(0.25, 0.97, pool));
        s.normal = normalize(mix(s.normal, normal, pool));
    }
#endif
    vec3 splash = vec3(0.0);
#if defined FL_TERRAIN && defined FL_OVERWORLD && defined RAIN_SPLASHES
    float hit = rainStrength * flRain * smoothstep(20.0, 7.0, length(vScene));
    if (hit > 0.01 && normal.y > 0.9 && !isPlant(vBlock)) {
        hit *= smoothstep(0.88, 0.96, vLight.y);
        vec3 rings = rainRings(vScene.xz + cameraPosition.xz);
        s.normal = normalize(s.normal - vec3(rings.x, 0.0, rings.y) * 0.45 * hit);
        splash = (env.ambient + env.horizon * 0.4) * (rings.z + 0.22 * length(rings.xy)) * hit;
    }
#endif

    vec3 lit = shadeSurface(s, env, vScene, vLight, normal) + splash;
    outColor0 = vec4(lit, colour.a);
#ifdef FL_WATER
    outColor1 = vec4(0.0, 0.0, 0.0, 1.0); // no normal: water behind this is not the nearest thing any more
#elif defined FL_SURFACE_DATA
    outColor1 = vec4(packNormal(s.normal), gloss, 1.0);
#ifdef FL_TERRAIN
    // Lamps already light the world through the light map, ores do not: ores give more.
#ifdef FL_NETHER
    const float LAMP_SHARE = 0.75;
#else
    const float LAMP_SHARE = 0.30;
#endif
    float share = (vBlock >= BLOCK_ORE && vBlock <= BLOCK_STEM) ? 2.4 : LAMP_SHARE;
    outColor2 = vec4(s.albedo * s.emission * share / 8.0, vBlock == BLOCK_LAVA ? LAVA_MARK : luminance(s.albedo) * 0.45);
#endif
#endif
}

#endif
