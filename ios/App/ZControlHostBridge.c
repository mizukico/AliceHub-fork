#include "ZControlHostBridge.h"

// Weak fallbacks: without the engine side this layer still links and runs, and every call reports "not delivered" so the
// Swift side can log it. The engine bridge defines the real ones in its own translation unit; a strong definition wins.
//
// `__attribute__((weak))` is clang, which is what Xcode uses for the iOS app.

__attribute__((weak)) int alicehub_zcontrol_install(void) { return -1; }

__attribute__((weak)) int alicehub_zcontrol_set_present_hold(int on) {
    (void)on;
    return -1;
}

__attribute__((weak)) int alicehub_zcontrol_send_input(int op, int a, int b) {
    (void)op;
    (void)a;
    (void)b;
    return -1;
}

__attribute__((weak)) int alicehub_zcontrol_apply_gamepad_json(const char *json) {
    (void)json;
    return -1;
}

__attribute__((weak)) int alicehub_zcontrol_send_pointer(int x, int y) {
    (void)x;
    (void)y;
    return -1;
}

__attribute__((weak)) int alicehub_zcontrol_canvas_size(int *width, int *height) {
    if (width) *width = 0;
    if (height) *height = 0;
    return -1;
}

__attribute__((weak)) int alicehub_zcontrol_movie_playing(void) { return 0; }

__attribute__((weak)) int alicehub_zcontrol_cancel_input(void) { return -1; }

// AliceHub's own quit entry point: the app's definition is strong and wins. This empty body only keeps this file (and
// the demo of it) linkable on its own.
__attribute__((weak)) void alicehub_ios_request_quit(void) {}
