// FeatherLux - behaviour groups. The numbers must match block.properties.
// Anything not listed there keeps normal default lighting.
#ifndef FL_BLOCKS
#define FL_BLOCKS

const int BLOCK_WATER       = 10001;
const int BLOCK_LAVA        = 10002;
const int BLOCK_PLANT       = 10010; // one block tall, rooted at the bottom
const int BLOCK_CROP        = 10011;
const int BLOCK_TALL_LOWER  = 10012;
const int BLOCK_TALL_UPPER  = 10013;
const int BLOCK_LEAVES      = 10014;
const int BLOCK_HANGING     = 10015;
const int BLOCK_WATER_PLANT = 10016;
const int BLOCK_LIGHT_FULL  = 10030; // the whole texture glows
const int BLOCK_LIGHT_PART  = 10031; // only the bright pixels glow
const int BLOCK_ORE         = 10040; // coloured pixels on grey stone
const int BLOCK_NETHER_ORE  = 10041; // bright pixels on red netherrack
const int BLOCK_STEM        = 10042; // glowing veins of the nether forests
const int BLOCK_METAL       = 10050;
const int BLOCK_POLISHED    = 10051;

bool isPlant(int id) {
    return id >= BLOCK_PLANT && id <= BLOCK_WATER_PLANT;
}

#endif
