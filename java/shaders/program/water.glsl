// FeatherLux - water colour, bending, mirror image and wet ground.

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
uniform int isEyeInWater;

#include "/lib/noise.glsl"
#include "/lib/environment.glsl"
#include "/lib/screenlight.glsl"
#include "/lib/space.glsl"
#include "/lib/jitter.glsl"
#include "/lib/shadow.glsl"
#include "/lib/clouds.glsl"
#include "/lib/water.glsl"
#include "/lib/reflection.glsl"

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

void main() {
    vec4 picture = texture(colortex0, vUV);
    vec3 colour = picture.rgb;
    vec4 surface = texture(colortex2, vUV);
    float depth = texture(depthtex0, vUV).r;
    float noise = movingNoise(gl_FragCoord.xy);

    if (surface.a > 0.5) {
        Environment env = sentEnvironment();
        vec3 view = viewFromScreen(vUV, depth);
        vec3 scene = sceneFromView(view);
        float dist = length(scene);
        vec3 dir = scene / dist;
        vec3 normal = unpackNormal(surface.rg);
        float skyLight = surface.b;
        float open = skyLight * skyLight;
        bool above = isEyeInWater != 1;

        vec2 uv = vUV;
        float floorDepth = texture(depthtex1, vUV).r;
#ifdef REFRACTION
        vec3 sideways = mat3(gbufferModelView) * vec3(normal.x, 0.0, normal.z);
        float water = max(linearDepth(floorDepth) - linearDepth(depth), 0.0);
        vec2 bent = vUV + sideways.xy * 0.34 * saturate(water * 0.4) / (1.0 + dist * 0.10);
        float bentDepth = textureLod(depthtex1, bent, 0.0).r;
        // Never pull in things that stand in front of the water.
        if (bentDepth > depth && textureLod(colortex2, bent, 0.0).a > 0.5) {
            uv = bent;
            floorDepth = bentDepth;
        }
#endif
        vec3 below = textureLod(colortex0, uv, 0.0).rgb;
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
    else if (!flIsSky(depth) && depth > 0.56) {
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
            vec4 hit = traceScreen(view, mat3(gbufferModelView) * bounce, noise, colortex0, depthtex1);
            // The sky part is already in the surface colour; only mirror nearby things.
            colour = mix(colour, hit.rgb, mirror * hit.a);
        }
    }
#endif
    outColor0 = vec4(colour, picture.a); // alpha carries the rain
}

#endif
