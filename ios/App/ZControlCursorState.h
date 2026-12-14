#pragma once

// Where the engine's own cursor is, until the engine bridge lands this in ZControlHostBridge.h (#W2565).
//
// The layer no longer computes a cursor: the engine owns the position, the app only draws it. A weak fallback answers
// "unknown" so the layer still links and simply hides the cursor; the bridge's strong definition wins once it exists.

#ifdef __cplusplus
extern "C" {
#endif

/// Cursor position, normalised to the picture (0…1), and the engine's own visibility flag. 0 = ok, negative = unknown.
int alicehub_zcontrol_cursor_state(double *x, double *y, int *visible);

#ifdef __cplusplus
}
#endif
