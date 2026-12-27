// FeatherLux - falling drops and the rings they leave behind.
// Requires common, settings, wind, storm.
#ifndef FL_RAIN
#define FL_RAIN

// Drops on an upright sheet: short, blocky sticks like the game's own pixels.
// place = blocks sideways and up, pixel = blocks per screen pixel, columns = drops side by side
// per block, size = longest drop, wrap = columns until the sheet closes, share = how many places hold a drop.
float dropSheet(vec2 place, float columns, float size, float speed, float pixel, float wrap, float seed, float share, float bold) {
    float x = place.x * columns;
    float column = floor(x);
    float own = stormHash(vec2(mod(column, wrap), seed));
    // Every column falls at its own pace.
    float room = size * 3.2;
    float y = (place.y + frameTimeCounter * speed * (0.85 + 0.30 * own)) / room + own * 61.0;
    float row = floor(y);
    float pick = stormHash(vec2(row, own * 317.0 + seed));
    if (pick < 1.0 - share * RAIN_AMOUNT) return 0.0;
    float other = fract(pick * 43.0);
    float across = abs(x - column - 0.2 - 0.6 * other) / columns;
    // Thinner than a pixel means fainter, never narrower, so far rain does not flicker.
    float thick = mix(0.010, 0.019, fract(pick * 91.0)) * bold;
    float wide = max(thick, pixel * 0.6);
    float line = smoothstep(wide + pixel * 0.5, wide - pixel * 0.5, across) * thick / wide;
    float along = (y - row) * room;
    float reach = size * (0.45 + 0.55 * other);
    return line * smoothstep(0.0, pixel, along) * smoothstep(reach, reach - pixel, along) * (0.55 + 0.45 * own);
}

// Calm rain falls in short, thin, scattered drops. A storm drives long, heavy ones, close together.
// Size and speed never change under way, because that would make the drops jump; the two kinds fade instead.
float rainSheet(vec2 place, float columns, float size, float speed, float pixel, float wrap, float seed, float storm) {
    float sum = 0.0;
    if (storm < 1.0) sum += dropSheet(place, columns, size * 0.75, speed * 0.80, pixel, wrap, seed, 0.30, 0.85) * (1.0 - storm);
    if (storm > 0.0) sum += dropSheet(place, columns, size * 2.0, speed * 1.70, pixel, wrap, seed + 31.0, 0.55, 1.30) * storm;
    return sum;
}

#ifdef FL_OVERWORLD
uniform float flRain;    // 1 where it rains, 0 in deserts and snowy lands
uniform float flThunder; // 1 while the sky shows a thunderstorm by day

// 0 in calm rain, 1 in a thunderstorm.
float stormForce() {
    float storm = max(flThunder, gameThunder());
#ifdef LIGHTNING
    storm = max(storm, smoothstep(0.0, 0.3, flStorm));
#endif
    return storm;
}
#else
float stormForce() { return 0.0; }
#endif

// How far drops move sideways per block of height.
float rainLean() {
    return windForce() * mix(0.09, 0.24, stormForce());
}

// Rain beyond the game's own sheets, which end ten blocks away.
float farRain(vec3 dir, float limit, float pixel) {
    float flat2 = length(dir.xz);
    float total = 0.0;
    float away = 13.0;
    float storm = stormForce();
    float lean = rainLean();
    for (int i = 0; i < 3; i++) {
        float reach = away / max(flat2, 0.05);
        if (reach < limit) {
            float columns = 34.0 / away;
            float wrap = floor(2.0 * FL_PI * away * columns);
            vec2 place = vec2((atan(dir.z, dir.x) / (2.0 * FL_PI) + 0.5) * wrap / columns, dir.y * reach + cameraPosition.y);
            vec2 aside = vec2(-dir.z, dir.x) / max(flat2, 0.05);
            place.x += dir.y * reach * dot(aside, WIND_DIR) * lean;
            float drops = rainSheet(place, columns, 0.50 + away * 0.020, 15.0, pixel * reach, wrap, float(i) * 9.0 + 2.0, storm);
            total += drops * (0.40 + away * 0.012) * smoothstep(0.10, 0.35, flat2);
        }
        away *= 1.62;
    }
    return total;
}

// Rings on wet ground and water. xy = slope, z = the bright splash in the middle.
vec3 rainRings(vec2 world) {
    vec3 sum = vec3(0.0);
    float share = mix(0.55, 1.0, stormForce()) * RAIN_AMOUNT;
    for (int i = 0; i < 2; i++) {
        vec2 p = world * (1.9 + float(i) * 1.3) + float(i) * 17.3;
        vec2 cell = floor(p);
        vec2 key = mod(cell, 512.0);
        float beat = frameTimeCounter * (1.7 + 0.5 * float(i)) + stormHash(key + 5.0) * 7.0;
        float age = fract(beat);
        key += floor(beat) * 3.0;
        if (stormHash(key + 1.0) > share) continue;
        vec2 away = p - cell - 0.5 - (vec2(stormHash(key + 2.0), stormHash(key + 3.0)) - 0.5) * 0.36;
        float r = length(away);
        float ring = r - age * 0.32;
        float fade = (1.0 - age) * (1.0 - age);
        sum.xy += away / max(r, 0.01) * sin(ring * 48.0) * exp(-ring * ring * 420.0) * fade;
        sum.z += exp(-r * r * 420.0) * exp(-age * 9.0);
    }
    return sum;
}

#endif
