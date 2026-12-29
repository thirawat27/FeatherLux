// FeatherLux - user options. OptiFine reads the option lines below.
#ifndef FL_SETTINGS
#define FL_SETTINGS

#define SHADOWS // Sun and moon shadows. High performance impact.
const int shadowMapResolution = 2048; // Shadow map size [1024 1536 2048 3072 4096]
const float shadowDistance = 128.0; // Shadow distance in blocks [64.0 80.0 96.0 112.0 128.0 160.0 192.0 256.0]
#define SHADOW_SAMPLES 8 // Shadow edge samples [4 6 8 12 16]
#define SHADOW_SOFTNESS 1.0 // Shadow edge width [0.5 0.75 1.0 1.25 1.5 2.0 3.0]
//#define COLORED_SHADOWS // Stained glass tints the light. Medium performance impact.
#define SHADOW_ENTITIES // Mobs and players cast shadows.

#define WAVING_PLANTS // Grass, flowers and crops sway.
#define WAVING_LEAVES // Leaves drift in the wind.
#define FALLING_LEAVES // Every tree drops a few of its own leaves.
#define SEASONS 1 // Leaves change their colour with the time of the year [0 1 2 3 4]
#define FIREFLIES // Fireflies over the grass on mild nights, butterflies and drifting seeds by day.
#define EMBERS // Sparks, spores, souls and ash drift through the Nether. Needs Bloom.
#define LAMP_FLICKER // Light from torches breathes a little.
#define WIND_STRENGTH 1.0 // How far the wind bends plants and water [0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define WAVING_SPEED 1.0 // Wind speed [0.5 0.75 1.0 1.25 1.5 2.0]

#define EMISSIVE_ORES // Ores glow in the dark.
#define COLORED_GLOW // Glowing blocks and ores throw their colour on the walls around them. Medium performance impact.
#define EMISSIVE_STRENGTH 1.0 // Glow of light sources and ores [0.5 0.75 1.0 1.25 1.5 2.0]
#define MOLTEN_LAVA // Lava rolls slowly, and warmer and cooler patches drift through it.
#define PBR_MATERIALS // Uses labPBR maps when the resource pack has them.

#define SUN_BRIGHTNESS 1.0 // Direct light [0.6 0.8 1.0 1.2 1.4]
#define AMBIENT_BRIGHTNESS 1.0 // Sky light in shade [0.6 0.8 1.0 1.2 1.4]
#define BLOCK_BRIGHTNESS 1.0 // Torch light [0.6 0.8 1.0 1.2 1.4]
#define CAVE_BRIGHTNESS 1.0 // Light where nothing shines [0.0 0.5 1.0 1.5 2.0 3.0]

#define CLOUDS 2 // Clouds in the sky [0 1 2 3]
#define CLOUD_STEPS 20 // Cloud detail [8 12 16 20 28 40]
#define CLOUD_COVER 1.0 // Amount of clouds [0.4 0.6 0.8 1.0 1.2 1.4]
#define CLOUD_SHADOWS // Clouds throw drifting shadows on the land.
#define AURORA // Teal curtains of light on clear nights.
#define MOODS // Every day and every land has its own air.
#define RAINBOW // A bow stands opposite the sun after rain.
#define SHOOTING_STARS // A streak crosses the clear night sky now and then.
#define BLACK_HOLE // A black hole with a burning ring hangs in the End sky.

#define VOLUMETRIC_LIGHT // Visible sun shafts. Medium performance impact.
#define VL_STEPS 12 // Shaft detail [6 8 12 16 24]
#define VL_STRENGTH 1.0 // Shaft brightness [0.25 0.5 0.75 1.0 1.5 2.0]
#define SEA_GLOW // Water glows blue where it moves on warm nights.
#define HEAT_HAZE // Hot air shimmers above lava.
#define FOG_DENSITY 1.0 // Mist in valleys [0.0 0.5 0.75 1.0 1.5 2.0]
#define SSAO // Soft shade in corners.
#define SSAO_SAMPLES 8 // Corner shade detail [4 8 12 16]

#define WATER_WAVES // Moving water surface.
#define WAVE_HEIGHT 1.0 // Wave strength [0.25 0.5 0.75 1.0 1.5 2.0]
#define REFRACTION // Water bends the view below it.
#define REFLECTIONS // Water mirrors the world. Medium performance impact.
#define SSR_STEPS 20 // Mirror detail [8 12 16 20 32]
#define CAUSTICS // Dancing light on the sea floor.
#define PUDDLES // Wet ground mirrors the sky in the rain.

#define RAIN_DROPS // Thick rain with single drops, near and far.
#define RAIN_AMOUNT 1.0 // Number of drops [0.25 0.5 0.75 1.0 1.5 2.0 3.0]
#define RAIN_SPLASHES // Drops leave rings on wet ground and water.
#define LIGHTNING // Storms light the land, with bolts on the horizon.

#define TAA // Smooth edges over time.
//#define MOTION_BLUR // Smears the picture while the view turns fast.
#define BLOOM // Glow around bright light.
#define BLOOM_STRENGTH 1.0 // Glow amount [0.25 0.5 0.75 1.0 1.5 2.0]
#define EXPOSURE 1.0 // Picture brightness [0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.4]
#define SATURATION 1.0 // Colour strength [0.6 0.8 0.9 1.0 1.1 1.2 1.4]
#define CONTRAST 1.0 // Difference of light and dark [0.8 0.9 1.0 1.1 1.2]
#define SHARPEN // Restores fine texture detail.
#define VIGNETTE // Slightly darker screen corners.

#define DEBUG_VIEW 0 // Developer views [0 1 2]

// OptiFine only lists a switch when an #ifdef for it exists in the same file.
#ifdef CLOUD_SHADOWS
#endif
#ifdef AURORA
#endif
#ifdef MOODS
#endif
#ifdef RAINBOW
#endif
#ifdef SHOOTING_STARS
#endif
#ifdef FIREFLIES
#endif
#ifdef EMBERS
#endif
#ifdef LAMP_FLICKER
#endif
#ifdef SEA_GLOW
#endif
#ifdef HEAT_HAZE
#endif
#ifdef MOTION_BLUR
#endif
#ifdef BLACK_HOLE
#endif
#ifdef VOLUMETRIC_LIGHT
#endif
#ifdef SSAO
#endif
#ifdef WATER_WAVES
#endif
#ifdef REFRACTION
#endif
#ifdef REFLECTIONS
#endif
#ifdef CAUSTICS
#endif
#ifdef PUDDLES
#endif
#ifdef RAIN_DROPS
#endif
#ifdef RAIN_SPLASHES
#endif
#ifdef LIGHTNING
#endif
#ifdef TAA
#endif
#ifdef BLOOM
#endif
#ifdef SHARPEN
#endif
#ifdef VIGNETTE
#endif
#ifdef SHADOWS
#endif
#ifdef COLORED_SHADOWS
#endif
#ifdef SHADOW_ENTITIES
#endif
#ifdef WAVING_PLANTS
#endif
#ifdef WAVING_LEAVES
#endif
#ifdef FALLING_LEAVES
#endif
#ifdef EMISSIVE_ORES
#endif
#ifdef COLORED_GLOW
#endif
#ifdef MOLTEN_LAVA
#endif
#ifdef PBR_MATERIALS
#endif

// Fixed engine settings.
// sunPathRotation differs per dimension, so tools/build_java.py writes it into the program files.
const float shadowDistanceRenderMul = 1.0;
const float shadowIntervalSize = 4.0;
const float ambientOcclusionLevel = 1.0;
const float eyeBrightnessHalflife = 8.0;
const bool shadowHardwareFiltering = true;

// Shape, gloss and glow of solid surfaces go into two more buffers, but only when a later pass reads them.
#if defined SSAO || defined COLORED_GLOW || defined PUDDLES || defined HEAT_HAZE
#define FL_SURFACE_DATA
#endif

// Thick clouds, aurora, corner shade and coloured glow are worked out at half size first.
#if defined SSAO || defined COLORED_GLOW || defined AURORA || CLOUDS >= 2
#define FL_HALF_PASS
#endif

// The black hole casts the shadows of the End. The Nether has a roof and no light in the sky,
// so a shadow map would only show darkness; lava and lamps shape it instead.
#ifndef FL_NETHER
#ifdef SHADOWS
#define FL_SHADOWS
#endif
#ifndef FL_END
#define FL_OVERWORLD
#endif
#endif

#endif
