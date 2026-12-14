#include "ZControlHostBridge.h"

#include <SDL.h>
#include <stdbool.h>
#include <string.h>

// The control layer's engine side, on iOS.
//
// Every input event becomes one real SDL event pushed onto the same queue the
// engine polls (the app already does this for SDL_QUIT, ios/EnginePlatform.m),
// so no engine export is needed for input at all. The key table below is the
// offline inverse of the engine's own `sdl_keytable` (xsystem4/src/input.c:404
// -512, scancode -> VK); generating it here keeps the runtime free of lookups
// and guarantees both engines agree on the scancode.
//
// State the engine owns (canvas size, movie flag, engine kind) arrives through
// the note_* setters, called from ios/EnginePlatform.m.

static int zc_cursor_x = 0;
static int zc_cursor_y = 0;
static int zc_canvas_w = 0;
static int zc_canvas_h = 0;
static double zc_rect_x = 0;
static double zc_rect_y = 0;
static double zc_rect_w = 0;
static double zc_rect_h = 0;
static int zc_movie = 0;
static int zc_engine_kind = 0;  /* 0 = xsystem4, 1 = xsystem35 */
static unsigned char zc_key_down[256];
static unsigned char zc_mouse_down[8];

/* Engine presentation gate (see xsystem4/src/video.c and xsystem35/src/gfx_draw.c). */
extern void gfx_set_present_paused(bool paused);
extern void xsystem35_set_present_paused(bool paused);
/* The game area as the xsystem35 renderer sees it (xsystem35/src/gfx_video.c),
 * in window points. xsystem4 cannot answer this way: its letterbox rect lives in
 * the engine's own sdl struct, which reaches the app through bind_drawable. */
extern int xsystem35_get_canvas_rect(double *x, double *y, double *w, double *h);

void alicehub_zcontrol_note_movie(int movie) { zc_movie = movie ? 1 : 0; }

void alicehub_zcontrol_note_engine(int kind) { zc_engine_kind = kind; }

void alicehub_zcontrol_note_canvas(int width, int height)
{
    zc_canvas_w = width > 0 ? width : 0;
    zc_canvas_h = height > 0 ? height : 0;
    if (zc_cursor_x == 0 && zc_cursor_y == 0 && zc_canvas_w > 0 && zc_canvas_h > 0) {
        /* Start in the middle, like AliceHub's own virtual cursor. */
        zc_cursor_x = zc_canvas_w / 2;
        zc_cursor_y = zc_canvas_h / 2;
    }
}

void alicehub_zcontrol_note_canvas_rect(int x, int y, int width, int height)
{
    if (width <= 0 || height <= 0) return;
    zc_rect_x = x;
    zc_rect_y = y;
    zc_rect_w = width;
    zc_rect_h = height;
}

/* Offline inverse of the engine's sdl_keytable (xsystem4/src/input.c:404-512). */
static SDL_Scancode zc_vk_to_scancode(int vk)
{
    switch (vk) {
    case 0x08: return SDL_SCANCODE_BACKSPACE; /* VK_BACK */
    case 0x09: return SDL_SCANCODE_TAB; /* VK_TAB */
    case 0x0C: return SDL_SCANCODE_CLEAR; /* VK_CLEAR */
    case 0x0D: return SDL_SCANCODE_RETURN; /* VK_RETURN */
    case 0x10: return SDL_SCANCODE_LSHIFT; /* VK_SHIFT */
    case 0x11: return SDL_SCANCODE_LCTRL; /* VK_CONTROL */
    case 0x12: return SDL_SCANCODE_LALT; /* VK_MENU */
    case 0x13: return SDL_SCANCODE_PAUSE; /* VK_PAUSE */
    case 0x14: return SDL_SCANCODE_CAPSLOCK; /* VK_CAPITAL */
    case 0x1B: return SDL_SCANCODE_ESCAPE; /* VK_ESCAPE */
    case 0x20: return SDL_SCANCODE_SPACE; /* VK_SPACE */
    case 0x21: return SDL_SCANCODE_PAGEUP; /* VK_PRIOR */
    case 0x22: return SDL_SCANCODE_PAGEDOWN; /* VK_NEXT */
    case 0x23: return SDL_SCANCODE_END; /* VK_END */
    case 0x24: return SDL_SCANCODE_HOME; /* VK_HOME */
    case 0x25: return SDL_SCANCODE_LEFT; /* VK_LEFT */
    case 0x26: return SDL_SCANCODE_UP; /* VK_UP */
    case 0x27: return SDL_SCANCODE_RIGHT; /* VK_RIGHT */
    case 0x28: return SDL_SCANCODE_DOWN; /* VK_DOWN */
    case 0x29: return SDL_SCANCODE_SELECT; /* VK_SELECT */
    case 0x2B: return SDL_SCANCODE_EXECUTE; /* VK_EXECUTE */
    case 0x2C: return SDL_SCANCODE_PRINTSCREEN; /* VK_SNAPSHOT */
    case 0x2D: return SDL_SCANCODE_INSERT; /* VK_INSERT */
    case 0x2E: return SDL_SCANCODE_DELETE; /* VK_DELETE */
    case 0x2F: return SDL_SCANCODE_HELP; /* VK_HELP */
    case 0x30: return SDL_SCANCODE_0; /* VK_0 */
    case 0x31: return SDL_SCANCODE_1; /* VK_1 */
    case 0x32: return SDL_SCANCODE_2; /* VK_2 */
    case 0x33: return SDL_SCANCODE_3; /* VK_3 */
    case 0x34: return SDL_SCANCODE_4; /* VK_4 */
    case 0x35: return SDL_SCANCODE_5; /* VK_5 */
    case 0x36: return SDL_SCANCODE_6; /* VK_6 */
    case 0x37: return SDL_SCANCODE_7; /* VK_7 */
    case 0x38: return SDL_SCANCODE_8; /* VK_8 */
    case 0x39: return SDL_SCANCODE_9; /* VK_9 */
    case 0x41: return SDL_SCANCODE_A; /* VK_A */
    case 0x42: return SDL_SCANCODE_B; /* VK_B */
    case 0x43: return SDL_SCANCODE_C; /* VK_C */
    case 0x44: return SDL_SCANCODE_D; /* VK_D */
    case 0x45: return SDL_SCANCODE_E; /* VK_E */
    case 0x46: return SDL_SCANCODE_F; /* VK_F */
    case 0x47: return SDL_SCANCODE_G; /* VK_G */
    case 0x48: return SDL_SCANCODE_H; /* VK_H */
    case 0x49: return SDL_SCANCODE_I; /* VK_I */
    case 0x4A: return SDL_SCANCODE_J; /* VK_J */
    case 0x4B: return SDL_SCANCODE_K; /* VK_K */
    case 0x4C: return SDL_SCANCODE_L; /* VK_L */
    case 0x4D: return SDL_SCANCODE_M; /* VK_M */
    case 0x4E: return SDL_SCANCODE_N; /* VK_N */
    case 0x4F: return SDL_SCANCODE_O; /* VK_O */
    case 0x50: return SDL_SCANCODE_P; /* VK_P */
    case 0x51: return SDL_SCANCODE_Q; /* VK_Q */
    case 0x52: return SDL_SCANCODE_R; /* VK_R */
    case 0x53: return SDL_SCANCODE_S; /* VK_S */
    case 0x54: return SDL_SCANCODE_T; /* VK_T */
    case 0x55: return SDL_SCANCODE_U; /* VK_U */
    case 0x56: return SDL_SCANCODE_V; /* VK_V */
    case 0x57: return SDL_SCANCODE_W; /* VK_W */
    case 0x58: return SDL_SCANCODE_X; /* VK_X */
    case 0x59: return SDL_SCANCODE_Y; /* VK_Y */
    case 0x5A: return SDL_SCANCODE_Z; /* VK_Z */
    case 0x60: return SDL_SCANCODE_KP_0; /* VK_NUMPAD0 */
    case 0x61: return SDL_SCANCODE_KP_1; /* VK_NUMPAD1 */
    case 0x62: return SDL_SCANCODE_KP_2; /* VK_NUMPAD2 */
    case 0x63: return SDL_SCANCODE_KP_3; /* VK_NUMPAD3 */
    case 0x64: return SDL_SCANCODE_KP_4; /* VK_NUMPAD4 */
    case 0x65: return SDL_SCANCODE_KP_5; /* VK_NUMPAD5 */
    case 0x66: return SDL_SCANCODE_KP_6; /* VK_NUMPAD6 */
    case 0x67: return SDL_SCANCODE_KP_7; /* VK_NUMPAD7 */
    case 0x68: return SDL_SCANCODE_KP_8; /* VK_NUMPAD8 */
    case 0x69: return SDL_SCANCODE_KP_9; /* VK_NUMPAD9 */
    case 0x6A: return SDL_SCANCODE_KP_MULTIPLY; /* VK_MULTIPLY */
    case 0x6B: return SDL_SCANCODE_KP_PLUS; /* VK_ADD */
    case 0x6C: return SDL_SCANCODE_KP_VERTICALBAR; /* VK_SEPARATOR */
    case 0x6D: return SDL_SCANCODE_KP_MINUS; /* VK_SUBTRACT */
    case 0x6E: return SDL_SCANCODE_KP_PERIOD; /* VK_DECIMAL */
    case 0x6F: return SDL_SCANCODE_KP_DIVIDE; /* VK_DIVIDE */
    case 0x70: return SDL_SCANCODE_F1; /* VK_F1 */
    case 0x71: return SDL_SCANCODE_F2; /* VK_F2 */
    case 0x72: return SDL_SCANCODE_F3; /* VK_F3 */
    case 0x73: return SDL_SCANCODE_F4; /* VK_F4 */
    case 0x74: return SDL_SCANCODE_F5; /* VK_F5 */
    case 0x75: return SDL_SCANCODE_F6; /* VK_F6 */
    case 0x76: return SDL_SCANCODE_F7; /* VK_F7 */
    case 0x77: return SDL_SCANCODE_F8; /* VK_F8 */
    case 0x78: return SDL_SCANCODE_F9; /* VK_F9 */
    case 0x79: return SDL_SCANCODE_F10; /* VK_F10 */
    case 0x7A: return SDL_SCANCODE_F11; /* VK_F11 */
    case 0x7B: return SDL_SCANCODE_F12; /* VK_F12 */
    case 0x7C: return SDL_SCANCODE_F13; /* VK_F13 */
    case 0x7D: return SDL_SCANCODE_F14; /* VK_F14 */
    case 0x7E: return SDL_SCANCODE_F15; /* VK_F15 */
    case 0x7F: return SDL_SCANCODE_F16; /* VK_F16 */
    case 0x80: return SDL_SCANCODE_F17; /* VK_F17 */
    case 0x81: return SDL_SCANCODE_F18; /* VK_F18 */
    case 0x82: return SDL_SCANCODE_F19; /* VK_F19 */
    case 0x83: return SDL_SCANCODE_F20; /* VK_F20 */
    case 0x84: return SDL_SCANCODE_F21; /* VK_F21 */
    case 0x85: return SDL_SCANCODE_F22; /* VK_F22 */
    case 0x86: return SDL_SCANCODE_F23; /* VK_F23 */
    case 0x87: return SDL_SCANCODE_F24; /* VK_F24 */
    case 0x90: return SDL_SCANCODE_NUMLOCKCLEAR; /* VK_NUMLOCK */
    case 0x91: return SDL_SCANCODE_SCROLLLOCK; /* VK_SCROLL */
    default: return SDL_SCANCODE_UNKNOWN;
    }
}

static int zc_clamp(int value, int limit)
{
    if (limit <= 0) return value;
    if (value < 0) return 0;
    if (value > limit) return limit;
    return value;
}

static void zc_set_cursor(int x, int y)
{
    zc_cursor_x = zc_clamp(x, zc_canvas_w > 0 ? zc_canvas_w - 1 : 0);
    zc_cursor_y = zc_clamp(y, zc_canvas_h > 0 ? zc_canvas_h - 1 : 0);
}

/* Pushed events are ours, not SDL's, so their windowID is 0 unless we set it.
 * xsystem35's engine and SDL's own renderer coordinate conversion both look the
 * window up by id, so fill it from the engine's only window (#W2566). */
static uint32_t zc_window_id(void)
{
    SDL_Window *window = SDL_GL_GetCurrentWindow();
    if (!window)
        window = SDL_GetMouseFocus();
    return window ? SDL_GetWindowID(window) : 0;
}

static int zc_push_motion(void)
{
    SDL_Event event;
    memset(&event, 0, sizeof(event));
    event.type = SDL_MOUSEMOTION;
    event.motion.windowID = zc_window_id();
    event.motion.x = zc_cursor_x;
    event.motion.y = zc_cursor_y;
    event.motion.which = 0;
    return SDL_PushEvent(&event) < 0 ? -2 : 0;
}

/* Moves the pointer to an absolute canvas position. xsystem4 reads its own
 * synthetic mouse position and a pushed motion event would clear it (#W2566),
 * so hand the position to the app side there; xsystem35 reads motion events. */
static int zc_move_pointer(int x, int y)
{
    zc_set_cursor(x, y);
    if (zc_engine_kind == 0)
        return alicehub_zcontrol_set_pointer(zc_cursor_x, zc_cursor_y);
    return zc_push_motion();
}

static int zc_send_key(int vk, int pressed)
{
    if (vk <= 0 || vk > 255) return -1;
    SDL_Scancode scancode = zc_vk_to_scancode(vk);
    if (scancode == SDL_SCANCODE_UNKNOWN) return -1;

    SDL_Event event;
    memset(&event, 0, sizeof(event));
    event.type = pressed ? SDL_KEYDOWN : SDL_KEYUP;
    event.key.state = pressed ? SDL_PRESSED : SDL_RELEASED;
    event.key.repeat = 0;
    event.key.keysym.scancode = scancode;
    event.key.keysym.sym = SDL_GetKeyFromScancode(scancode);
    event.key.keysym.mod = KMOD_NONE;
    if (SDL_PushEvent(&event) < 0) return -2;

    zc_key_down[vk] = pressed ? 1 : 0;
    return 0;
}

static int zc_send_mouse_button(int button, int pressed)
{
    if (button != 0 && button != 1) return -1;

    SDL_Event event;
    memset(&event, 0, sizeof(event));
    event.type = pressed ? SDL_MOUSEBUTTONDOWN : SDL_MOUSEBUTTONUP;
    event.button.windowID = zc_window_id();
    event.button.button = button == 0 ? SDL_BUTTON_LEFT : SDL_BUTTON_RIGHT;
    event.button.state = pressed ? SDL_PRESSED : SDL_RELEASED;
    event.button.clicks = 1;
    event.button.which = 0;
    /* The engine reads the click position from the event itself
     * (xsystem4/src/input.c:3843-3873), so it must carry the cursor. */
    event.button.x = zc_cursor_x;
    event.button.y = zc_cursor_y;
    if (SDL_PushEvent(&event) < 0) return -2;

    zc_mouse_down[button] = pressed ? 1 : 0;
    return 0;
}

static int zc_send_wheel(int delta)
{
    if (delta == 0) return 0;

    SDL_Event event;
    memset(&event, 0, sizeof(event));
    event.type = SDL_MOUSEWHEEL;
    event.wheel.windowID = zc_window_id();
    /* The engine only looks at the sign (input.c:3875-3877 stores e.wheel.y
     * into wheel_dir), so +120 and +1 behave identically. */
    event.wheel.y = delta > 0 ? 1 : -1;
    event.wheel.direction = SDL_MOUSEWHEEL_NORMAL;
    event.wheel.which = 0;
    return SDL_PushEvent(&event) < 0 ? -2 : 0;
}

static int zc_set_cursor_mode(int on)
{
    return SDL_ShowCursor(on ? SDL_ENABLE : SDL_DISABLE) < 0 ? -2 : 0;
}

int alicehub_zcontrol_install(void)
{
    /* The overlay itself is installed by ZControlOverlayHost (Swift); this hook
     * only reports that the engine side is live. */
    SDL_Log("[ZControl] engine bridge installed");
    return 0;
}

int alicehub_zcontrol_send_input(int op, int a, int b)
{
    switch (op) {
    case ALICEHUB_ZC_INPUT_KEY:
        return zc_send_key(a, b);
    case ALICEHUB_ZC_INPUT_MOUSE_BUTTON:
        return zc_send_mouse_button(a, b);
    case ALICEHUB_ZC_INPUT_MOUSE_MOVE:
        return zc_move_pointer(zc_cursor_x + a, zc_cursor_y + b);
    case ALICEHUB_ZC_INPUT_MOUSE_WHEEL:
        return zc_send_wheel(a);
    case ALICEHUB_ZC_INPUT_CURSOR_MODE:
        return zc_set_cursor_mode(a);
    default:
        return -1;
    }
}

/* Absolute pointer, in canvas points: the model the control layer uses. */
int alicehub_zcontrol_send_pointer(int x, int y)
{
    return zc_move_pointer(x, y);
}

int alicehub_zcontrol_canvas_size(int *w, int *h)
{
    if (!w || !h) return -1;
    if (zc_canvas_w <= 0 || zc_canvas_h <= 0) return -2;
    *w = zc_canvas_w;
    *h = zc_canvas_h;
    return 0;
}

/* The picture rect, in the same window points the pointer events use. The
 * control layer draws its cursor here and expands its own touches into this
 * space, so it must not have to guess the letterbox (#W2562). */
int alicehub_zcontrol_canvas_rect(double *x, double *y, double *w, double *h)
{
    if (!x || !y || !w || !h) return -1;
    /* xsystem35: ask the renderer's own logical-presentation math every time,
     * because it changes with the window and with integer scaling. */
    if (zc_engine_kind == 1 &&
        xsystem35_get_canvas_rect(x, y, w, h) == 0 && *w > 0 && *h > 0)
        return 0;
    /* xsystem4 (and any engine that pushed a rect): the letterbox rect the
     * engine itself maps pointer coordinates through. */
    if (zc_rect_w > 0 && zc_rect_h > 0) {
        *x = zc_rect_x;
        *y = zc_rect_y;
        *w = zc_rect_w;
        *h = zc_rect_h;
        return 0;
    }
    /* No letterbox known yet: the whole window is the honest answer. */
    if (zc_canvas_w > 0 && zc_canvas_h > 0) {
        *x = 0;
        *y = 0;
        *w = zc_canvas_w;
        *h = zc_canvas_h;
        return 0;
    }
    return -2;
}

int alicehub_zcontrol_movie_playing(void)
{
    return zc_movie;
}

int alicehub_zcontrol_cancel_input(void)
{
    for (int vk = 1; vk < 256; vk++) {
        if (zc_key_down[vk]) zc_send_key(vk, 0);
    }
    for (int button = 0; button < 8; button++) {
        if (zc_mouse_down[button]) zc_send_mouse_button(button, 0);
    }
    return 0;
}

int alicehub_zcontrol_set_present_hold(int on)
{
    switch (zc_engine_kind) {
    case 0:
        gfx_set_present_paused(on != 0);
        return 0;
    case 1:
        xsystem35_set_present_paused(on != 0);
        return 0;
    default:
        return -2;
    }
}

// AliceHub's own quit entry point: the app's definition is strong and wins. This
// empty body only keeps this file linkable on its own.
__attribute__((weak)) void alicehub_ios_request_quit(void) {}
