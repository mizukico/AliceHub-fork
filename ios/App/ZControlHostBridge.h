#pragma once

// The three C hooks the control layer needs from AliceHub's app side.
//
// The engine bridge fills them in next round (SDL_PushEvent / the presentation gate). Until then every one of them is a
// weak symbol defined in ZControlHostBridge.c and answers -1, so this layer links, builds and runs without them.
//
// `alicehub_ios_request_quit` is AliceHub's own (ios/EnginePlatform.h); the strong definition in the app wins over the
// empty fallback here.

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// The operations `alicehub_zcontrol_send_input` carries. One function with an op code keeps the surface small: the
// engine bridge turns each into one SDL event. Macros, not an enum, so both C and Swift read the same plain integers.
//
//   KEY          a = virtual key (PC code, 27 = Esc), b = 1 pressed / 0 released
//   MOUSE_BUTTON a = mouse button (0 left, 1 right),  b = 1 pressed / 0 released
//   MOUSE_MOVE   a = dx, b = dy (relative, canvas pixels)
//   MOUSE_WHEEL  a = wheel delta (+120 one notch up)
//   CURSOR_MODE  a = 1 enter cursor mode / 0 leave it
#define ALICEHUB_ZC_INPUT_KEY 1
#define ALICEHUB_ZC_INPUT_MOUSE_BUTTON 2
#define ALICEHUB_ZC_INPUT_MOUSE_MOVE 3
#define ALICEHUB_ZC_INPUT_MOUSE_WHEEL 4
#define ALICEHUB_ZC_INPUT_CURSOR_MODE 5

/// Hangs the overlay's own hooks. 0 = installed.
int alicehub_zcontrol_install(void);

/// Freezes (1) or resumes (0) the presentation of new frames. 0 = ok.
int alicehub_zcontrol_set_present_hold(int on);

/// One input event (see the op codes above). 0 = delivered.
int alicehub_zcontrol_send_input(int op, int a, int b);

/// One JSON object from the gamepad page, in the engine's own schema. 0 = accepted.
int alicehub_zcontrol_apply_gamepad_json(const char *json);

/// The pointer at an absolute canvas point (the game's own coordinates, letterbox excluded). 0 = delivered.
int alicehub_zcontrol_send_pointer(int x, int y);

/// The canvas the game draws into, in points. 0 = ok.
int alicehub_zcontrol_canvas_size(int *width, int *height);

/// 1 while a modal movie is playing.
int alicehub_zcontrol_movie_playing(void);

/// Lifts every key and button the layer has pressed. 0 = ok.
int alicehub_zcontrol_cancel_input(void);

/// AliceHub's quit entry point (ios/EnginePlatform.h). Declared here so this file compiles on its own.
void alicehub_ios_request_quit(void);

#ifdef __cplusplus
}
#endif
