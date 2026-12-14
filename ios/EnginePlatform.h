#ifndef ALICEHUB_IOS_PLATFORM_H
#define ALICEHUB_IOS_PLATFORM_H

#include <stdbool.h>
#include <SDL.h>
#ifdef __OBJC__
@class UIWindow;
#endif
#ifdef __cplusplus
extern "C" {
#endif
#ifdef __OBJC__
void alicehub_ios_set_gamepad_callbacks(
    void (*attach)(UIWindow *window), void (*command)(int),
    void (*frame)(float x, float y, bool cursor, bool movie, bool controller, bool ctrl));
#endif
void alicehub_ios_begin_game(void);
bool alicehub_ios_finish_audio_shutdown(void);
void alicehub_ios_end_game(void);
void alicehub_ios_request_quit(void);
void alicehub_ios_set_background_hook(void (*hook)(SDL_bool backgrounded));
void alicehub_ios_set_audio_retry_hook(void (*hook)(void));
void alicehub_ios_prepare_window(SDL_Window *window);
void alicehub_ios_open_manual(const char *filename);
void alicehub_ios_bind_drawable(SDL_Window *window, const SDL_Rect *viewport);
void alicehub_ios_gamepad_command(int command);
void alicehub_ios_gamepad_frame(float x, float y, bool cursor, bool movie, bool controller, bool ctrl);

/* Control-layer host bridge (#W2546). The overlay draws its own pad editor and
 * writes the pad profile itself, so it needs one entry that reaches whichever
 * engine is running. kind: 0 = xsystem4, 1 = xsystem35, 2 = unknown/legacy. */
void alicehub_ios_set_engine_kind(int kind);
int alicehub_zcontrol_apply_gamepad_json(const char *json);

/* The game's own clock, in percent of real time: 100 = normal, 50 = half speed,
 * 500 = five times. The engine clamps to 50..500 (xsystem4/include/vm.h:116-118,
 * xsystem35/src/system.h:35-37), so a caller can pass any value and then show
 * what it got back. Dispatches on the kind above, so one call serves both
 * engines. set returns the percentage the engine holds afterwards;
 * get returns the current one; -2 = no engine selected (#W2561). */
int alicehub_zcontrol_set_game_speed(int pct);
int alicehub_zcontrol_get_game_speed(void);

/* The app-driven pointer (#W2566): x/y are window points, the same space the
 * engine's cursor callback normalises against. Returns 0 when the engine took
 * it, -2 = no engine selected, -1 = the engine is not ready.
 *
 * On xsystem4 this writes the synthetic mouse position that mouse_get_pos()
 * reports, so a click that carries no coordinates lands on the drawn cursor.
 * Do NOT also push MOUSE_MOVE / send_pointer on xsystem4: a non-touch motion
 * event clears that position (xsystem4/src/input.c:3834) and clicks go back to
 * SDL's own mouse state, which SDL_PushEvent never updates. */
int alicehub_zcontrol_set_pointer(int x, int y);

/* Show (1) / hide (0) the engine cursor without moving it. Call it when entering
 * or leaving mouse mode, and hide it in movies and while a card page is open. */
int alicehub_zcontrol_set_cursor_visible(int on);

#ifdef __cplusplus
}
#endif
#endif
