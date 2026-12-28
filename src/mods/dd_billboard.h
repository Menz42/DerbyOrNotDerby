/* Trees, smoke and the like: the game places these flat sprites itself
 * (0x8001A264, a0 = shape, a1 = object, a2 = GP0 opcode) and never hands their
 * distance to the GPU. Their exact place is recomputed here from the object.
 * Shape: +10h quads (24h each, four x,y pairs at +14h), +14h how many.
 * Object: +2Ch view position, valid once the routine has run. Packets: POLY_FT4,
 * 28h each, from the pointer at 0x801D10E8. The game scales x by 386/z and y
 * by 463/z around (161, 129). */
#ifndef DD_BILLBOARD_H
#define DD_BILLBOARD_H
#include <stdint.h>
#define DD_BILLBOARD  0x8001A264u
#define DD_BB_PACKETS 0x801D10E8u
enum { DD_BB_MAX = 256, DD_BB_QUADS = 16 };
typedef struct { uint32_t shape, obj, packets; } DDBillboard;
#define DD_BB_HH 386.0
#define DD_BB_YS (463.0 / 386.0)
#define DD_BB_OFX 161.0
#define DD_BB_OFY 129.0
#endif
