#include "ZControlCursorState.h"

// Weak fallback (#W2565): with no engine answer the layer hides its cursor instead of guessing a position. The engine
// bridge's strong definition replaces this one as soon as it lands.

__attribute__((weak)) int alicehub_zcontrol_cursor_state(double *x, double *y, int *visible)
{
    if (x) *x = 0.5;
    if (y) *y = 0.5;
    if (visible) *visible = 0;
    return -1;
}
