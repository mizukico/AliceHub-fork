#pragma once

// The C hooks the control layer needs from AliceHub's app side.
//
// Input goes out as real SDL events (the engine polls that queue already), so
// no engine export is needed for keys, mouse or wheel. Canvas size, the movie
// flag and the engine kind arrive through the note_* setters, which the app's
// platform file calls as the engine reports them.
//
// `alicehub_ios_request_quit` is AliceHub's own (ios/EnginePlatform.h); the
// strong definition in the app wins over the empty fallback here.

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// The operations `alicehub_zcontrol_send_input` carries. Macros, not an enum,
// so both C and Swift read the same plain integers.
//
//   KEY          a = virtual key (PC code, 27 = Esc), b = 1 pressed / 0 released
//   MOUSE_BUTTON a = mouse button (0 left, 1 right),  b = 1 pressed / 0 released
//   MOUSE_MOVE   a = dx, b = dy (relative, canvas points)
//   MOUSE_WHEEL  a = wheel delta (+120 or +1 = one notch up; only the sign matters)
//   CURSOR_MODE  a = 1 enter cursor mode / 0 leave it
//
// Absolute pointer movement has its own entry (alicehub_zcontrol_send_pointer):
// the control layer models an absolute canvas cursor, and a relative API cannot
// express "put the pointer here" without the park-then-walk trick.
#define ALICEHUB_ZC_INPUT_KEY 1
#define ALICEHUB_ZC_INPUT_MOUSE_BUTTON 2
#define ALICEHUB_ZC_INPUT_MOUSE_MOVE 3
#define ALICEHUB_ZC_INPUT_MOUSE_WHEEL 4
#define ALICEHUB_ZC_INPUT_CURSOR_MODE 5

/// Hangs the overlay's own hooks. 0 = installed.
int alicehub_zcontrol_install(void);

/// Freezes (1) or resumes (0) the presentation of new frames. 0 = ok.
int alicehub_zcontrol_set_present_hold(int on);

/// One input event (see the op codes above). 0 = delivered, -1 = bad argument,
/// -2 = SDL refused the event / the engine kind is unknown.
int alicehub_zcontrol_send_input(int op, int a, int b);

/// Absolute pointer position, in canvas points. 0 = delivered.
int alicehub_zcontrol_send_pointer(int x, int y);

/// The engine's canvas size in points (the window the game draws into,
/// letterbox included — the same space SDL pointer events use).
/// 0 = ok, -1 = null out pointers, -2 = the canvas is not known yet.
int alicehub_zcontrol_canvas_size(int *w, int *h);

/// The game picture's rectangle inside the window, in points: x/y = top left,
/// w/h = size. This is the area the engine itself maps pointer coordinates
/// through, so a cursor drawn with it lands where a click lands (#W2562).
/// xsystem4 reports its letterbox rect (xsystem4/src/video.c:2208
/// gfx_update_screen_scale); xsystem35 reports SDL's logical presentation rect
/// (letterbox + optional integer scaling). When no letterbox is known the whole
/// window is returned. 0 = ok, -1 = null out pointers, -2 = not known yet.
int alicehub_zcontrol_canvas_rect(double *x, double *y, double *w, double *h);

/// App-driven pointer (#W2566): put the engine pointer at a window point (the
/// space SDL pointer events and the cursor callback use). Implemented by the
/// app's platform file, which forwards to the running engine.
///
/// On xsystem4 the engine keeps this as its synthetic mouse position, so a
/// button-only click lands on the drawn cursor. Do NOT also push MOUSE_MOVE
/// (op 3) or call send_pointer on xsystem4: a non-touch motion event clears that
/// position and clicks fall back to SDL's own mouse state, which SDL_PushEvent
/// never updates. send_input / send_pointer stay the xsystem35 path.
/// 0 = ok, -2 = no engine selected.
int alicehub_zcontrol_set_pointer(int x, int y);

/// Show (1) / hide (0) the engine cursor without moving it: hide it in movies
/// and while one of the overlay's pages is open, since the engine hides it on
/// idle anyway. 0 = ok, -2 = no engine selected.
int alicehub_zcontrol_set_cursor_visible(int on);

/// 1 while the engine is playing a movie (from alicehub_ios_gamepad_frame).
int alicehub_zcontrol_movie_playing(void);

/// Releases every key and mouse button this bridge pressed. 0 = ok.
int alicehub_zcontrol_cancel_input(void);

/// One JSON object from the gamepad page, in the engine's schema. 0 = accepted.
int alicehub_zcontrol_apply_gamepad_json(const char *json);

/* App -> bridge state. Called from ios/EnginePlatform.m. */
void alicehub_zcontrol_note_movie(int movie);
void alicehub_zcontrol_note_canvas(int width, int height);
void alicehub_zcontrol_note_canvas_rect(int x, int y, int width, int height);
void alicehub_zcontrol_note_engine(int kind);

/// AliceHub's quit entry point (ios/EnginePlatform.h). Declared here so this file compiles on its own.
void alicehub_ios_request_quit(void);

#ifdef __cplusplus
}
#endif
