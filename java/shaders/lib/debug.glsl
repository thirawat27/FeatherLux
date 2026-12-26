// FeatherLux - prints a six digit number, used to check MC_VERSION in game.
#ifndef FL_DEBUG
#define FL_DEBUG

// Each digit is a 3x5 bitmap, top row in the highest bits.
const int FL_DIGITS[10] = int[10](31599, 11415, 29671, 29647, 23497, 31183, 31215, 29257, 31727, 31695);

vec3 drawNumber(vec3 colour, vec2 pixel, int value) {
    const float SIZE = 8.0;
    vec2 cell = floor((pixel - vec2(40.0)) / SIZE);
    if (cell.y < -1.0 || cell.y > 5.0 || cell.x < -1.0 || cell.x > 23.0) return colour;
    colour *= 0.15;
    int slot = int(cell.x) / 4;
    int column = int(cell.x) - slot * 4;
    int row = int(cell.y);
    if (cell.x < 0.0 || cell.y < 0.0 || row > 4 || column > 2 || slot > 5) return colour;
    int digit = value;
    for (int i = slot; i < 5; i++) digit /= 10;
    digit = digit - (digit / 10) * 10;
    int bit = row * 3 + (2 - column);
    return ((FL_DIGITS[digit] >> bit) & 1) == 1 ? vec3(1.0, 0.85, 0.55) : colour;
}

#endif
