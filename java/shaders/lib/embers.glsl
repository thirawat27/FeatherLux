// FeatherLux - small things in the air of the Nether, different in every biome: sparks above the wastes, red spores in
// crimson forests, teal ones in warped forests, pale souls over soul sand and grey ash in basalt deltas.
// They hang in the world itself, so walking past them shows their depth. The vertex stage finds the few that are in
// view once per picture, and the small glow buffer takes them, so the large picture pays nothing for them. Requires common, environment, storm, space.
#ifndef FL_EMBERS
#define FL_EMBERS

const int EMBERS_SHOWN = 28;
const float EMBER_SIZE = 0.030; // blocks

#ifdef FL_VERTEX
// Two pieces share four numbers: one holds the place on the screen, the next distance and brightness.
flat out vec4 vEmber[EMBERS_SHOWN / 2];

vec2 packEmber(vec2 at, float away, float light) {
    at = floor((at + 0.05) / 1.1 * 4095.0);
    return vec2(at.x * 4096.0 + at.y, floor(away * 64.0) + min(light / 1.4, 0.98));
}

void sendEmbers() {
    const float BOX = 22.0; // blocks; the same pieces fill the air again and again at this distance
    for (int i = 0; i < EMBERS_SHOWN / 2; i++) vEmber[i] = vec4(0.0, 64.0, 0.0, 64.0);
    float spores = max(flCrimson, flWarped);
    int wanted = int(210.0 + 50.0 * max(spores, flAsh) - 80.0 * flSoul);
    // One pace per kind, never one in between: multiplied by the time, a sliding pace would shoot them across the view.
    // They fade out and in again while one kind takes over from the other.
    float pace = (spores > 0.5 ? 0.4 : 1.0) * (flAsh > 0.5 ? -1.0 : 1.0);
    float settled = smoothstep(0.0, 0.5, min(abs(spores - 0.5), abs(flAsh - 0.5)));
    vec3 ahead = -vec3(gbufferModelView[0].z, gbufferModelView[1].z, gbufferModelView[2].z);
    vec3 centre = cameraPosition + ahead * 8.5;
    int shown = 0;
    for (int i = 0; i < wanted && shown < EMBERS_SHOWN; i++) {
        float own = stormHash(vec2(float(i), 3.0));
        float other = stormHash(vec2(float(i), 17.0));
        // Sparks and souls climb, ash sinks. A piece fades while it wraps around, so nothing pops up.
        // All of it moves in whole rounds per hour, so nothing jumps when the clock starts anew.
        float turn = frameTimeCounter * 6.2831853 / 360.0 * floor(28.0 + 52.0 * own) + other * 40.0;
        float climb = frameTimeCounter * BOX / 3600.0 * floor((41.0 + 74.0 * other) * pace);
        vec3 home = vec3(own, stormHash(vec2(float(i), 29.0)), other) * BOX + vec3(0.7 * sin(turn), climb + 0.3 * sin(turn * 1.3), 0.7 * cos(turn * 0.8));
        vec3 away = mod(home - centre, BOX) - BOX * 0.5;
        float edge = max(abs(away.x), max(abs(away.y), abs(away.z))) / (BOX * 0.5);
        vec3 view = mat3(gbufferModelView) * (away + centre - cameraPosition);
        if (view.z > -0.6 || edge > 0.99) continue;
        vec2 at = screenFromView(view).xy;
        if (at.x < -0.05 || at.x > 1.05 || at.y < -0.05 || at.y > 1.05) continue;
        float light = smoothstep(1.0, 0.65, edge) * smoothstep(0.6, 2.0, -view.z);
        light *= settled * (0.45 + 0.55 * own + 0.30 * sin(turn * 9.0) * (1.0 - spores) * (1.0 - flAsh));
        vec2 piece = packEmber(at, -view.z, max(light, 0.0));
        if (shown % 2 == 0) vEmber[shown / 2].xy = piece;
        else vEmber[shown / 2].zw = piece;
        shown++;
    }
}
#else
flat in vec4 vEmber[EMBERS_SHOWN / 2];

// depth = distance of this pixel along the view, pixel = height of a pixel as a share of the screen.
vec3 embers(vec2 uv, float aspect, float pixel, float depth) {
    float light = 0.0;
    for (int i = 0; i < EMBERS_SHOWN; i++) {
        vec2 piece = (i & 1) == 0 ? vEmber[i / 2].xy : vEmber[i / 2].zw;
        float column = floor(piece.x / 4096.0);
        vec4 it = vec4(vec2(column, piece.x - column * 4096.0) / 4095.0 * 1.1 - 0.05, floor(piece.y) / 64.0, fract(piece.y) * 1.4);
        vec2 gap = (uv - it.xy) * vec2(aspect, 1.0);
        float real = EMBER_SIZE * 0.5 * gbufferProjection[1][1] / it.z;
        float size = max(real, pixel); // smaller than a pixel means fainter
        float far2 = dot(gap, gap) / (size * size);
        if (it.z < depth) light += (exp(-far2) + 0.04 * exp(-far2 * 0.06)) * (real / size) * it.w;
    }
    if (light <= 0.0) return vec3(0.0);
    vec3 tint = mix(vec3(1.0, 0.36, 0.06), vec3(1.0, 0.13, 0.08), flCrimson);
    tint = mix(tint, vec3(0.10, 0.90, 0.72), flWarped);
    tint = mix(tint, vec3(0.22, 0.72, 1.0), flSoul);
    return mix(tint * 7.0, vec3(1.70, 1.62, 1.68), flAsh) * light;
}
#endif

#endif
