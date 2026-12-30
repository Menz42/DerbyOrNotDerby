/* What the player's V8 is doing (dd_v8_plugin.c), for the flames of the Godot version. */
#ifndef DD_V8_H
#define DD_V8_H
#include <stdint.h>
typedef struct { float rpm, gas, bang; int gear, on; uint32_t bangs, shifts; } DDV8State;
const DDV8State *dd_v8_state(void);     /* NULL while the plugin is off */
void dd_speech_mode(int on, int duck, uint32_t mask);
void dd_v8_mode(int on);   /* Godot has its own announcer; lower the game while he talks */
void dd_v8_room(int pct);   /* how much the surroundings echo */
void dd_v8_start(void);    /* on the grid: the engines start one after the other */
void dd_v8_level(int pct);  /* the engines in the mix, 100: normal */
int dd_speech_next(uint32_t *id);       /* 0: nothing new */
#endif
