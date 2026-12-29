// FeatherLux - water colour, bending, mirror image and wet ground, then mist, distance haze and sun shafts
// in front of everything. One pass for both, because every full-screen pass costs a copy of the picture.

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
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
#if defined FL_SHADOWS && defined VOLUMETRIC_LIGHT
uniform sampler2D colortex5;
#endif
uniform float viewWidth;
uniform float viewHeight;

#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/screenlight.glsl"
#include "/lib/space.glsl"
#include "/lib/jitter.glsl"
#include "/lib/shadow.glsl"
#include "/lib/clouds.glsl"
#include "/lib/water.glsl"
#include "/lib/reflection.glsl"
#include "/lib/fog.glsl"
#include "/lib/wonders.glsl"

vec3 mirroredSky(vec3 dir, float noise, Environment env) {
    vec3 sky = skyGradient(dir, env.zenith, env.horizon, env.glow, env.sunDir);
#if defined FL_OVERWORLD && CLOUDS >= 2
    vec4 cloud = marchClouds(dir, 1.0e6, noise, 6, env);
    sky = sky * cloud.a + cloud.rgb;
#elif defined FL_OVERWORLD && CLOUDS == 1
    vec4 cloud = flatClouds(dir, 1.0e6, env);
    sky = sky * cloud.a + cloud.rgb;
#endif
    return sky;
}

// The air between the eye and the finished surface.
vec3 throughAir(vec3 colour, float depth) {
    vec3 scene = sceneFromView(viewFromScreen(vUV, depth));
    Environment env = sentEnvironment();
    colour = applyAir(colour, scene, flIsSky(depth), env);
#if defined FL_OVERWORLD && defined RAINBOW
    if (flAfterRain > 0.01 && isEyeInWater == 0) {
        float dist = length(scene);
        colour += rainbow(scene / dist, flIsSky(depth) ? 1.0e6 : dist, env) * smoothstep(0.1, 0.6, float(eyeBrightnessSmooth.y) / 240.0);
    }
#endif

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
    return colour;
}

void main() {
    vec4 picture = texture(colortex0, vUV);
    vec3 colour = picture.rgb;
    vec4 surface = texture(colortex2, vUV);
    float depth = texture(depthtex0, vUV).r;
    float noise = movingNoise(gl_FragCoord.xy);

    bool water = surface.a > 0.5 && waterInFront(surface, length(viewFromScreen(vUV, depth)));

    if (water) {
        Environment env = sentEnvironment();
        vec3 view = viewFromScreen(vUV, depth);
        vec3 scene = sceneFromView(view);
        float dist = length(scene);
        vec3 dir = scene / dist;
        vec3 normal = unpackNormal(surface.rg);
        float skyLight = unpackWater(surface.b).x;
        float open = skyLight * skyLight;
        bool above = isEyeInWater != 1;

        vec2 uv = vUV;
        float floorDepth = texture(depthtex1, vUV).r;
#ifdef REFRACTION
        vec3 sideways = mat3(gbufferModelView) * vec3(normal.x, 0.0, normal.z);
        float thick = max(linearDepth(floorDepth) - linearDepth(depth), 0.0);
        vec2 bent = vUV + sideways.xy * 0.34 * saturate(thick * 0.4) / (1.0 + dist * 0.10);
        // Whole pixels only: a mix of two neighbours says nothing about either.
        vec2 size = vec2(viewWidth, viewHeight);
        bent = (floor(clamp(bent, 0.0, 0.9999) * size) + 0.5) / size;
        float bentDepth = textureLod(depthtex1, bent, 0.0).r;
        // Never pull in things that stand in front of the water.
        vec4 there = textureLod(colortex2, bent, 0.0);
        if (bentDepth > depth && waterInFront(there, length(viewFromScreen(bent, textureLod(depthtex0, bent, 0.0).r)))) {
            uv = bent;
            floorDepth = bentDepth;
            surface = there;
        }
#endif
        vec3 below = withoutVeil(textureLod(colortex0, uv, 0.0).rgb, unpackWater(surface.b).x, env.direct, env.ambient, env.horizon);
        vec3 ground = sceneFromView(viewFromScreen(uv, floorDepth));
        float path = flIsSky(floorDepth) ? 60.0 : length(ground - scene);
        float shadeAbove = cloudShadow(scene, env.lightDir);

        if (above) {
#if defined CAUSTICS && defined FL_OVERWORLD
            if (!flIsSky(floorDepth)) {
                float deep = max(scene.y - ground.y, 0.0);
                float lightNet = caustics(ground + cameraPosition, env.lightDir);
                float amount = smoothstep(0.0, 0.7, deep) * exp(-deep * 0.10) * open * shadeAbove * saturate(luminance(env.direct) * 0.5);
                below *= mix(1.0, lightNet, amount);
            }
#endif
            // Red leaves first, so shallows are teal and the deep is dark blue-green.
            vec3 keep = exp(-path * vec3(0.270, 0.066, 0.058));
            float bright = (luminance(env.ambient) * 0.85 + luminance(env.direct) * 0.16 * shadeAbove) * open + 0.012;
            vec3 body = mix(WATER_SHORE * 0.46, WATER_DEEP * 1.15, 1.0 - exp(-path * 0.15)) * bright;
            below = below * keep + body * (1.0 - exp(-path * 0.17));

#ifdef FL_OVERWORLD
            // Soft foam where the water is thinner than a few pixels of a block.
            if (abs(normal.y) > 0.4 && !flIsSky(floorDepth)) {
                vec3 still = sceneFromView(viewFromScreen(vUV, texture(depthtex1, vUV).r));
                vec2 cell = (floor((scene.xz + cameraPosition.xz) * 16.0) + 0.5) / 16.0;
                float edge = scene.y - still.y + 0.10 * sin(frameTimeCounter * 0.9 + softNoise(cell / 31.0) * 20.0);
                float foam = smoothstep(0.34, 0.10, edge) * smoothstep(0.35, 0.60, softNoise(cell / 9.0 + frameTimeCounter * 0.004));
                below = mix(below, (env.ambient * 0.75 + env.direct * 0.22 * shadeAbove) * open + 0.01, foam * 0.42);
#ifdef SEA_GLOW
                below += seaGlow(scene.xz + cameraPosition.xz, scene.y - still.y, 1.0 - normal.y, env) * open;
#endif
            }
#endif
        }

        // A wave never shows its back side: lean it towards the eye instead.
        if (above) normal = normalize(normal - dir * max(dot(normal, dir) + 0.03, 0.0));
        float cosine = saturate(abs(dot(normal, dir)));
        float grazing = 1.0 - cosine;
        float g2 = grazing * grazing;
        float mirror = above ? 0.02 + 0.98 * g2 * g2 * grazing : smoothstep(0.72, 0.45, cosine);

        vec3 facing = dot(normal, dir) > 0.0 ? -normal : normal;
        vec3 bounce = reflect(dir, facing);
        if (above && normal.y > 0.4) bounce.y = abs(bounce.y);
        vec4 hit = vec4(0.0);
#ifdef REFLECTIONS
        hit = traceScreen(view, mat3(gbufferModelView) * bounce, noise, colortex0, depthtex1);
#endif
        vec3 seen = vec3(0.0);
        // The sky and its clouds are only needed where the mirror shows no land.
        if (hit.a < 1.0) {
            seen = above ? mirroredSky(bounce, noise, env) * open + (1.0 - open) * env.ambient * 0.02
                         : UNDERWATER_FOG * luminance(env.ambient) * 0.5;
        }
        seen = mix(seen, hit.rgb, hit.a);
        colour = mix(below, seen, mirror);

        // Path of glitter under the sun or moon.
        if (above && luminance(env.direct) > 0.0) {
            vec3 halfway = normalize(env.lightDir - dir);
            float nh = saturate(dot(normal, halfway));
            float alpha = (sunAngle < 0.5 ? 0.0016 : 0.0021) + 0.0009 * saturate(dist / 60.0);
            float d = nh * nh * (alpha - 1.0) + 1.0;
            float glint = min(alpha / (FL_PI * d * d), 260.0);
            float nl = saturate(dot(normal, env.lightDir));
            if (glint * nl > 0.001) {
                vec3 lit = sampleShadow(scene, vec3(0.0, 1.0, 0.0), abs(env.lightDir.y), skyLight) * shadeAbove;
                colour += env.direct * lit * glint * nl * (0.03 + mirror) * (sunAngle < 0.5 ? 0.55 : 1.5);
            }
        }
    }
#ifdef FL_OVERWORLD
    else if (isEyeInWater == 1 && !flIsSky(depth) && depth > 0.56) {
        // Sunlight that reaches the sea floor is teal and moves in a net.
        Environment env = sentEnvironment();
        vec3 scene = sceneFromView(viewFromScreen(vUV, depth));
        float lightNet = 1.0;
#ifdef CAUSTICS
        lightNet = mix(1.0, caustics(scene + cameraPosition, env.lightDir), saturate(luminance(colour) * 1.6));
#endif
        colour *= vec3(0.34, 0.68, 0.72) * lightNet;
    }
#endif
#ifdef PUDDLES
    else if (!flIsSky(depth) && depth > 0.56 && depth == texture(depthtex1, vUV).r) { // nothing clear in front
        vec4 solid = texture(colortex1, vUV);
        if (solid.b > 0.30 && solid.a > 0.5) {
            Environment env = sentEnvironment();
            vec3 view = viewFromScreen(vUV, depth);
            vec3 dir = normalize(sceneFromView(view));
            vec3 normal = unpackNormal(solid.rg);
            vec3 bounce = reflect(dir, normal);
            float grazing = 1.0 - saturate(-dot(normal, dir));
            float g2 = grazing * grazing;
            float mirror = (0.03 + 0.90 * g2 * g2 * grazing) * solid.b * solid.b;
            // The sky part is already in the surface colour; only mirror nearby things, and only where it shows.
            if (mirror > 0.01) {
                vec4 hit = traceScreen(view, mat3(gbufferModelView) * bounce, noise, colortex0, depthtex1);
                colour = mix(colour, hit.rgb, mirror * hit.a);
            }
        }
    }
#endif
    // Behind stained glass the air belongs to the view beyond the pane.
    if (!water) depth = textureLod(depthtex1, vUV, 0.0).r;
    colour = throughAir(colour, depth);
    // One broken pixel would spread through the glow and stay in the history of the next pass.
    if (any(isnan(colour)) || any(isinf(colour))) colour = vec3(0.0);
    outColor0 = vec4(min(colour, vec3(60000.0)), picture.a); // alpha carries the rain
}

#endif
