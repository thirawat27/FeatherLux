// FeatherLux - shadow map projection and soft filtering.
#ifndef FL_SHADOW
#define FL_SHADOW

// The map is warped so texels near the player cover less ground.
const float FL_SHADOW_WARP = 0.86;
// Depth is squeezed so tall terrain is not clipped by the light volume.
const float FL_SHADOW_DEPTH = 0.35;

float shadowWarpFactor(vec2 p) {
    return mix(1.0, length(p), FL_SHADOW_WARP);
}

vec3 warpShadow(vec3 p) {
    return vec3(p.xy / shadowWarpFactor(p.xy), p.z * FL_SHADOW_DEPTH);
}

#ifdef FL_FRAGMENT
#ifdef FL_SHADOWS

uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
// shadowtex0 holds everything, shadowtex1 leaves out water and glass. As soon as a program names the second
// one, OptiFine keeps it and copies the whole map every frame, so it is only named when it differs.
uniform sampler2DShadow shadowtex0;
#ifdef COLORED_SHADOWS
uniform sampler2DShadow shadowtex1;
uniform sampler2D shadowcolor0;
float solidShadow(vec3 p) { return texture(shadowtex1, p); }
#else
float solidShadow(vec3 p) { return texture(shadowtex0, p); }
#endif

// scene: position relative to the camera, world axes. normal: world space.
// Returns the colour of the direct light that arrives (white = fully lit).
vec3 sampleShadow(vec3 scene, vec3 normal, float facing, float skyLight) {
    if (skyLight <= 0.0) return vec3(0.0); // no direct light in caves
    // Beyond the map, sky light tells whether the spot is outdoors.
    float outdoors = smoothstep(0.80, 0.97, skyLight);
    float fade = smoothstep(0.78, 0.96, length(scene.xz) / shadowDistance);
    if (fade >= 1.0) return vec3(outdoors);

    vec2 toMap = vec2(shadowProjection[0][0], shadowProjection[1][1]);
    vec3 centre = (shadowProjection * (shadowModelView * vec4(scene, 1.0))).xyz;
    float warp = shadowWarpFactor(centre.xy);

    // World size of one texel here: the derivative of the warp.
    float texel = 2.0 * shadowDistance / float(shadowMapResolution) * warp * warp / (1.0 - FL_SHADOW_WARP);
    float radius = max(0.085 * SHADOW_SOFTNESS, texel * 0.75);

    // Lift the sample off the surface; grazing light needs more room.
    float lift = (texel * 0.9 + radius * 0.7) * (1.0 - 0.65 * facing) + 0.012;
    vec3 origin = (shadowProjection * (shadowModelView * vec4(scene + normal * lift, 1.0))).xyz;

    // Golden-angle spiral, turned per pixel so the edge dissolves instead of banding.
    float turn = screenNoise(gl_FragCoord.xy) * 2.0 * FL_PI;
    vec2 arm = vec2(cos(turn), sin(turn));
    const mat2 GOLDEN = mat2(-0.737369, 0.675490, -0.675490, -0.737369);

    // From the outside in: when the first four agree, there is no shadow edge here and the rest can be skipped.
    float lit = 0.0;
    int done = 0;
    for (int i = SHADOW_SAMPLES - 1; i >= 0; i--) {
        float reach = sqrt((float(i) + 0.5) / float(SHADOW_SAMPLES));
        vec3 p = warpShadow(vec3(origin.xy + arm * reach * radius * toMap, origin.z));
        lit += solidShadow(p * 0.5 + 0.5);
        arm = GOLDEN * arm;
        done++;
        if (done == 4 && (lit <= 0.0 || lit >= 4.0)) break;
    }
    lit /= float(done);

    vec3 result = vec3(lit);
#ifdef COLORED_SHADOWS
    vec3 p = warpShadow(origin) * 0.5 + 0.5;
    float clearPath = texture(shadowtex0, p);
    vec4 glass = texture(shadowcolor0, p.xy);
    result *= mix(toLinear(glass.rgb) * (1.0 - 0.35 * glass.a), vec3(1.0), clearPath);
#endif

    // Stops light leaking into caves right behind a wall.
    result *= smoothstep(0.0, 0.12, skyLight);
    return mix(result, vec3(outdoors), fade);
}

#else

vec3 sampleShadow(vec3 scene, vec3 normal, float facing, float skyLight) {
    return vec3(smoothstep(0.80, 0.97, skyLight));
}

#endif
#endif

#endif
