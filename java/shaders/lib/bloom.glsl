// FeatherLux - six shrinking copies of the picture, side by side in one half-size buffer.
#ifndef FL_BLOOM
#define FL_BLOOM

const int BLOOM_LEVELS = 6;

// Copy i covers x from 1 - 2/2^i to 1 - 1/2^i and y from 0 to 1/2^i.
float bloomScale(int i) { return exp2(-float(i)); }
vec2 bloomCorner(int i) { return vec2(1.0 - 2.0 * bloomScale(i), 0.0); }

int bloomLevelAt(vec2 uv) {
    return int(floor(-log2(max(1.0 - uv.x, 0.0001)))) + 1;
}

#endif
