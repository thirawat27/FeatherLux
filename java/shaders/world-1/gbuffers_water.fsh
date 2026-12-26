#version 330 core
#define FL_FRAGMENT
#define FL_NETHER
#define FL_TERRAIN
#define FL_WATER
const float sunPathRotation = -30.0; /* fixed per dimension */
#include "/program/world.glsl"
