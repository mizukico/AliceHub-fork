#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>
#import <OpenGLES/ES3/gl.h>
#include <SDL_syswm.h>
#include "EnginePlatform.h"
#include "ZControlHostBridge.h"
#include <stdio.h>
#include <string.h>
#include "system4.h"
#include "mixer.h"

void savedata_flush_on_background(void);
void alicehub_ios_localize_modifier_button(void *button);
void *alicehub_ios_copy_localized_text(const char *key);
/* Engine entry points the control layer reaches through this file (#W2546).
 * Both are exported by the isolate step: _input_set_gamepad_config_json via
 * ios/engine-exports.txt, _xsystem35_set_gamepad_config_json via the
 * -exported_symbol list in ios/CMakeLists.txt. */
void input_set_gamepad_config_json(const char *json);
void xsystem35_set_gamepad_config_json(const char *json);
/* Game speed (#W2561). xsystem4 is covered by the _modifier_api_* glob in
 * ios/engine-exports.txt; xsystem35's two sys_* symbols are named one by one in
 * ios/CMakeLists.txt because they do not carry the xsystem35_ prefix. Both
 * engines clamp to 50..500 themselves (xsystem4/include/vm.h:116-118,
 * xsystem35/src/system.h:35-37), so the app only forwards the number. */
void modifier_api_set_game_speed(int speed_pct);
int modifier_api_get_game_speed(void);
int sys_set_game_speed_percent(int pct);
int sys_get_game_speed_percent(void);
/* Pointer and cursor entries the control layer drives (#W2566). xsystem4 keeps
 * an app-supplied position as the synthetic mouse position (mouse_get_pos reads
 * that); xsystem35 maps it into the view and moves its own mouse_pos. */
void mouse_set_synthetic_pos(int x, int y);
void input_set_cursor_visible(bool visible);
int xsystem35_set_pointer(int wx, int wy);
void xsystem35_set_cursor_visible(int visible);

static NSString *hub_text(const char *key)
{
    return CFBridgingRelease(alicehub_ios_copy_localized_text(key));
}

static void (*gamepad_attach)(UIWindow *);
static void (*gamepad_command)(int);
static void (*gamepad_frame)(float, float, bool, bool, bool, bool);
static __weak UIWindow *game_window;

void alicehub_ios_open_manual(const char *filename)
{
    NSString *path = [NSString stringWithUTF8String:filename];
    UIViewController *host = game_window.rootViewController;
    if (path && host)
        [NSNotificationCenter.defaultCenter postNotificationName:@"AliceHubOpenManual" object:host
            userInfo:@{@"path": path}];
}

void alicehub_ios_set_gamepad_callbacks(
    void (*attach)(UIWindow *), void (*command)(int),
    void (*frame)(float, float, bool, bool, bool, bool))
{
    gamepad_attach = attach;
    gamepad_command = command;
    gamepad_frame = frame;
}

void alicehub_ios_gamepad_command(int command)
{
    if (gamepad_command)
        gamepad_command(command);
}

void alicehub_ios_gamepad_frame(float x, float y, bool cursor, bool movie, bool controller, bool ctrl)
{
    /* The control layer's movie probe reads this even when no gamepad overlay
     * is installed (the engine calls this hook every frame regardless). */
    alicehub_zcontrol_note_movie(movie ? 1 : 0);
    if (gamepad_frame)
        gamepad_frame(x, y, cursor, movie, controller, ctrl);
}

/* The control layer's own pad editor writes the profile; this is the single
 * entry it calls. Set by RuntimeGamepad.prepare before the engine starts. */
static int zcontrol_engine_kind = 0;

void alicehub_ios_set_engine_kind(int kind)
{
    zcontrol_engine_kind = kind;
    alicehub_zcontrol_note_engine(kind);
}

/* The engine's JSON parser (cJSON) lives inside the engine archives and is not
 * exported, so the app checks the shape before handing the string over. Without
 * this, a wrong schema is accepted silently: the engine reads only the keys it
 * knows and keeps its defaults for everything else (#W2554). */
static int zc_json_structurally_ok(const char *json)
{
    const char *p = json;
    while (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r') p++;
    if (*p != '{') return 0;
    int braces = 0, brackets = 0, in_string = 0, escaped = 0;
    for (; *p; p++) {
        char c = *p;
        if (in_string) {
            if (escaped) { escaped = 0; continue; }
            if (c == '\\') { escaped = 1; continue; }
            if (c == '"') in_string = 0;
            continue;
        }
        if (c == '"') { in_string = 1; continue; }
        if (c == '{') braces++;
        else if (c == '}') { if (--braces < 0) return 0; }
        else if (c == '[') brackets++;
        else if (c == ']') { if (--brackets < 0) return 0; }
    }
    return !in_string && braces == 0 && brackets == 0;
}

static int zc_json_has_key(const char *json, const char *key)
{
    char pattern[64];
    snprintf(pattern, sizeof(pattern), "\"%s\"", key);
    const char *p = strstr(json, pattern);
    while (p) {
        const char *q = p + strlen(pattern);
        while (*q == ' ' || *q == '\t' || *q == '\n' || *q == '\r') q++;
        if (*q == ':') return 1;
        p = strstr(p + 1, pattern);
    }
    return 0;
}

/* Counts the pad slots "0".."16" that are keys of the bindings object. */
static int zc_json_binding_slots(const char *json)
{
    const char *p = strstr(json, "\"bindings\"");
    if (!p) return -1;
    p = strchr(p, '{');
    if (!p) return -1;
    int depth = 0, count = 0;
    const char *s = p;
    while (*s) {
        char c = *s;
        if (c == '"') {
            const char *start = ++s;
            while (*s && *s != '"') { if (*s == '\\' && s[1]) s++; s++; }
            if (!*s) break;
            const char *end = s;
            s++;
            const char *q = s;
            while (*q == ' ' || *q == '\t' || *q == '\n' || *q == '\r') q++;
            if (*q == ':' && depth == 1) {
                size_t len = (size_t)(end - start);
                if (len == 1 && start[0] >= '0' && start[0] <= '9') count++;
                else if (len == 2 && start[0] == '1' && start[1] >= '0' && start[1] <= '6') count++;
            }
            continue;
        }
        if (c == '{') depth++;
        else if (c == '}') { depth--; if (depth == 0) break; }
        s++;
    }
    return count;
}

/* 0 = applied, -1 = empty/NULL json, -2 = no engine selected,
 * -3 = missing "physical"/"bindings", -4 = malformed JSON,
 * -5 = the bindings object does not carry the 17 pad slots "0".."16". */
int alicehub_zcontrol_apply_gamepad_json(const char *json)
{
    if (!json || !json[0])
        return -1;
    if (zcontrol_engine_kind != 0 && zcontrol_engine_kind != 1)
        return -2;
    if (!zc_json_structurally_ok(json)) {
        NSLog(@"[zcontrol] gamepad json rejected: malformed");
        return -4;
    }
    if (!zc_json_has_key(json, "physical") || !zc_json_has_key(json, "bindings")) {
        NSLog(@"[zcontrol] gamepad json rejected: missing physical/bindings");
        return -3;
    }
    int slots = zc_json_binding_slots(json);
    if (slots != 17) {
        NSLog(@"[zcontrol] gamepad json rejected: bindings slots=%d (want 17)", slots);
        return -5;
    }
    if (zcontrol_engine_kind == 0)
        input_set_gamepad_config_json(json);
    else
        xsystem35_set_gamepad_config_json(json);
    return 0;
}

/* Game speed, in percent of real time (#W2561). modifier_api_set_game_speed()
 * returns void, so the xsystem4 side reads the stored value back; xsystem35's
 * sys_set_game_speed_percent() returns the clamped value itself. Either way the
 * caller learns what the engine actually holds, and both engines read the value
 * back with their own getter (no caching needed). */
int alicehub_zcontrol_set_game_speed(int pct)
{
    switch (zcontrol_engine_kind) {
    case 0:
        modifier_api_set_game_speed(pct);
        return modifier_api_get_game_speed();
    case 1:
        return sys_set_game_speed_percent(pct);
    default:
        NSLog(@"[zcontrol] set_game_speed ignored: no engine selected (kind=%d)", zcontrol_engine_kind);
        return -2;
    }
}

int alicehub_zcontrol_get_game_speed(void)
{
    switch (zcontrol_engine_kind) {
    case 0:
        return modifier_api_get_game_speed();
    case 1:
        return sys_get_game_speed_percent();
    default:
        return -2;
    }
}

/* The app-driven pointer (#W2566). x is a window point: the control layer's
 * cursor is drawn as a fraction of the window, which is the same space. */
int alicehub_zcontrol_set_pointer(int x, int y)
{
    switch (zcontrol_engine_kind) {
    case 0:
        mouse_set_synthetic_pos(x, y);
        return 0;
    case 1:
        return xsystem35_set_pointer(x, y);
    default:
        NSLog(@"[zcontrol] set_pointer ignored: no engine selected (kind=%d)", zcontrol_engine_kind);
        return -2;
    }
}

int alicehub_zcontrol_set_cursor_visible(int on)
{
    switch (zcontrol_engine_kind) {
    case 0:
        input_set_cursor_visible(on != 0);
        return 0;
    case 1:
        xsystem35_set_cursor_visible(on != 0);
        return 0;
    default:
        return -2;
    }
}

static void (*background_hook)(SDL_bool);
static void (*audio_retry_hook)(void);
static __weak UIWindow *launcher_window;
static id inactive_observer;
static id active_observer;
static id audio_interrupt_observer;
static id audio_route_observer;

void alicehub_ios_begin_game(void)
{
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:UIWindowScene.class] && scene.activationState == UISceneActivationStateForegroundActive) {
            launcher_window = ((UIWindowScene *)scene).keyWindow;
            break;
        }
    }
}

void alicehub_ios_end_game(void)
{
    NSNotificationCenter *notifications = NSNotificationCenter.defaultCenter;
    if (inactive_observer)
        [notifications removeObserver:inactive_observer];
    if (active_observer)
        [notifications removeObserver:active_observer];
    if (audio_interrupt_observer)
        [notifications removeObserver:audio_interrupt_observer];
    if (audio_route_observer)
        [notifications removeObserver:audio_route_observer];
    inactive_observer = active_observer = audio_interrupt_observer = audio_route_observer = nil;
    background_hook = NULL;
    audio_retry_hook = NULL;
    alicehub_ios_set_gamepad_callbacks(NULL, NULL, NULL);
    game_window.hidden = YES;
    game_window = nil;
    [launcher_window makeKeyAndVisible];
    if (@available(iOS 16.0, *))
        [launcher_window.rootViewController setNeedsUpdateOfSupportedInterfaceOrientations];
    launcher_window = nil;
}

void alicehub_ios_request_quit(void)
{
    UIViewController *host = game_window.rootViewController;
    if (!host.view.window || host.presentedViewController)
        return;
    UIAlertController *dialog = [UIAlertController
        alertControllerWithTitle:hub_text("退出游戏")
        message:nil preferredStyle:UIAlertControllerStyleAlert];
    [dialog addAction:[UIAlertAction actionWithTitle:hub_text("取消")
        style:UIAlertActionStyleCancel handler:nil]];
    [dialog addAction:[UIAlertAction actionWithTitle:hub_text("退出")
        style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
            SDL_Event event = {.type = SDL_QUIT};
            SDL_PushEvent(&event);
        }]];
    [host presentViewController:dialog animated:YES completion:nil];
}

static void add_quit_button(UIView *view)
{
    UIButton *quit = [UIButton buttonWithType:UIButtonTypeSystem];
    [quit setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];
    quit.tintColor = UIColor.whiteColor;
    quit.backgroundColor = [UIColor colorWithWhite:0 alpha:0.5];
    quit.layer.cornerRadius = 20;
    quit.accessibilityLabel = hub_text("退出游戏");
    [quit addAction:[UIAction actionWithHandler:^(UIAction *action) {
        SDL_Event event = {.type = SDL_QUIT};
        SDL_PushEvent(&event);
    }] forControlEvents:UIControlEventTouchUpInside];
    quit.translatesAutoresizingMaskIntoConstraints = NO;
    [view addSubview:quit];
    [NSLayoutConstraint activateConstraints:@[
        [quit.topAnchor constraintEqualToAnchor:view.safeAreaLayoutGuide.topAnchor constant:6],
        [quit.trailingAnchor constraintEqualToAnchor:view.safeAreaLayoutGuide.trailingAnchor constant:-6],
        [quit.widthAnchor constraintEqualToConstant:40],
        [quit.heightAnchor constraintEqualToConstant:40],
    ]];
}

void alicehub_ios_set_background_hook(void (*hook)(SDL_bool))
{
    background_hook = hook;
}

void alicehub_ios_set_audio_retry_hook(void (*hook)(void))
{
    audio_retry_hook = hook;
}

static SDL_SysWMinfo window_info(SDL_Window *window)
{
    SDL_SysWMinfo info = {0};
    SDL_VERSION(&info.version);
    if (!SDL_GetWindowWMInfo(window, &info) || info.subsystem != SDL_SYSWM_UIKIT)
        ERROR("Cannot access SDL UIKit window: %s", SDL_GetError());
    return info;
}

static void clamp_modifier_button(UIView *view)
{
    UIView *button = [view viewWithTag:0x4D4F44];
    if (!button || !view)
        return;
    CGRect bounds = UIEdgeInsetsInsetRect(view.bounds, view.safeAreaInsets);
    CGFloat half_w = button.bounds.size.width / 2;
    CGFloat half_h = button.bounds.size.height / 2;
    if (CGRectGetWidth(bounds) <= button.bounds.size.width || CGRectGetHeight(bounds) <= button.bounds.size.height)
        return;
    button.center = CGPointMake(
        MIN(MAX(button.center.x, CGRectGetMinX(bounds) + half_w), CGRectGetMaxX(bounds) - half_w),
        MIN(MAX(button.center.y, CGRectGetMinY(bounds) + half_h), CGRectGetMaxY(bounds) - half_h));
}

static void add_modifier_button(UIViewController *root)
{
    UIView *view = root.view;
    if (!view || [view viewWithTag:0x4D4F44])
        return;
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.tag = 0x4D4F44;
    button.frame = CGRectMake(12, 60, 44, 44);
    button.layer.cornerRadius = 22;
    button.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
    button.tintColor = UIColor.whiteColor;
    alicehub_ios_localize_modifier_button((__bridge void *)button);
    [button setImage:[UIImage systemImageNamed:@"wand.and.stars"] forState:UIControlStateNormal];
    [button addAction:[UIAction actionWithHandler:^(UIAction *action) {
        [NSNotificationCenter.defaultCenter postNotificationName:@"AliceHubOpenModifier" object:root];
    }] forControlEvents:UIControlEventTouchUpInside];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] init];
    [pan addTarget:button action:@selector(alicehub_dragModifierButton:)];
    [button addGestureRecognizer:pan];
    [view addSubview:button];
    __weak UIView *weakView = view;
    dispatch_async(dispatch_get_main_queue(), ^{
        clamp_modifier_button(weakView);
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        clamp_modifier_button(weakView);
    });
}

@implementation UIButton (AliceHubModifier)
- (void)alicehub_dragModifierButton:(UIPanGestureRecognizer *)pan
{
    CGPoint delta = [pan translationInView:self.superview];
    CGRect bounds = UIEdgeInsetsInsetRect(self.superview.bounds, self.superview.safeAreaInsets);
    CGFloat half = self.bounds.size.width / 2;
    self.center = CGPointMake(MIN(MAX(self.center.x + delta.x, CGRectGetMinX(bounds) + half), CGRectGetMaxX(bounds) - half),
                              MIN(MAX(self.center.y + delta.y, CGRectGetMinY(bounds) + half), CGRectGetMaxY(bounds) - half));
    [pan setTranslation:CGPointZero inView:self.superview];
}
@end

static void show_game_window(SDL_Window *window, bool show_quit_button)
{
    SDL_SysWMinfo info = window_info(window);
    UIWindow *native = info.info.uikit.window;
    if (launcher_window.windowScene)
        native.windowScene = launcher_window.windowScene;
    game_window = native;
    native.windowLevel = UIWindowLevelNormal + 1;
    [native makeKeyAndVisible];
    if (show_quit_button)
        add_quit_button(native.rootViewController.view);
    if (@available(iOS 16.0, *)) {
        [native.rootViewController setNeedsUpdateOfSupportedInterfaceOrientations];
        UIWindowSceneGeometryPreferencesIOS *preferences = [[UIWindowSceneGeometryPreferencesIOS alloc]
            initWithInterfaceOrientations:UIInterfaceOrientationMaskLandscape];
        [native.windowScene requestGeometryUpdateWithPreferences:preferences errorHandler:^(NSError *error) {
            SDL_LogWarn(SDL_LOG_CATEGORY_VIDEO, "Landscape request failed: %s", error.localizedDescription.UTF8String);
        }];
    } else {
        [UIViewController attemptRotationToDeviceOrientation];
    }
    SDL_Log("iOS window attached: %s", native.windowScene ? "yes" : "no");
}

void alicehub_ios_prepare_window(SDL_Window *window)
{
    show_game_window(window, background_hook != NULL);
    UIWindow *native = game_window;
    /* #W2552: the control layer owns every in-game entry, so the upstream
     * floating modifier wand is no longer installed. The function below is
     * kept for reuse; this switch only exists for A/B debugging. */
    if (NSProcessInfo.processInfo.environment[@"ALICEHUB_UPSTREAM_MODIFIER_BUTTON"] != nil)
        add_modifier_button(native.rootViewController);
    {
        /* xsystem35 never calls bind_drawable; seed the canvas from the window
         * so the control layer has a size from the first frame either way. */
        int w = 0, h = 0;
        SDL_GetWindowSize(window, &w, &h);
        alicehub_zcontrol_note_canvas(w, h);
    }
    if (!inactive_observer) {
        inactive_observer = [NSNotificationCenter.defaultCenter addObserverForName:UISceneWillDeactivateNotification
            object:native.windowScene queue:nil usingBlock:^(NSNotification *notification) {
                if (SDL_GL_GetCurrentContext())
                    glFinish();
                if (background_hook) {
                    background_hook(SDL_TRUE);
                } else {
                    mixer_set_app_backgrounded(true);
                    savedata_flush_on_background();
                }
            }];
    }
    if (!active_observer) {
        active_observer = [NSNotificationCenter.defaultCenter addObserverForName:UISceneDidActivateNotification
            object:native.windowScene queue:nil usingBlock:^(NSNotification *notification) {
                UIWindow *win = game_window;
                if (win) {
                    if (@available(iOS 16.0, *)) {
                        [win.rootViewController setNeedsUpdateOfSupportedInterfaceOrientations];
                        if (win.bounds.size.width < win.bounds.size.height) {
                            UIWindowSceneGeometryPreferencesIOS *preferences = [[UIWindowSceneGeometryPreferencesIOS alloc]
                                initWithInterfaceOrientations:UIInterfaceOrientationMaskLandscape];
                            [win.windowScene requestGeometryUpdateWithPreferences:preferences errorHandler:^(NSError *error) {
                                SDL_LogWarn(SDL_LOG_CATEGORY_VIDEO, "Landscape restore failed: %s", error.localizedDescription.UTF8String);
                            }];
                        }
                    }
                    [win setNeedsLayout];
                    [win layoutIfNeeded];
                    [win.rootViewController.view setNeedsLayout];
                    [win.rootViewController.view layoutIfNeeded];
                    clamp_modifier_button(win.rootViewController.view);
                }
                if (background_hook)
                    background_hook(SDL_FALSE);
                else {
                    mixer_set_app_backgrounded(false);
                    mixer_retry_audio_device();
                }
            }];
    }
    if (!audio_interrupt_observer) {
        audio_interrupt_observer = [NSNotificationCenter.defaultCenter addObserverForName:AVAudioSessionInterruptionNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *notification) {
                NSNumber *type = notification.userInfo[AVAudioSessionInterruptionTypeKey];
                if (type && type.unsignedIntegerValue == AVAudioSessionInterruptionTypeEnded) {
                    if (audio_retry_hook)
                        audio_retry_hook();
                    else if (!background_hook)
                        mixer_retry_audio_device();
                }
            }];
    }
    if (!audio_route_observer) {
        audio_route_observer = [NSNotificationCenter.defaultCenter addObserverForName:AVAudioSessionRouteChangeNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *notification) {
                (void)notification;
                if (audio_retry_hook)
                    audio_retry_hook();
                else if (!background_hook)
                    mixer_retry_audio_device();
            }];
    }
    if (gamepad_attach)
        gamepad_attach(native);
}

void alicehub_ios_bind_drawable(SDL_Window *window, const SDL_Rect *viewport)
{
    SDL_SysWMinfo info = window_info(window);
    glBindFramebuffer(GL_FRAMEBUFFER, info.info.uikit.framebuffer);
    glBindRenderbuffer(GL_RENDERBUFFER, info.info.uikit.colorbuffer);
    int w, h, drawable_w, drawable_h;
    SDL_GetWindowSize(window, &w, &h);
    SDL_GL_GetDrawableSize(window, &drawable_w, &drawable_h);
    /* Canvas for the control layer: the window in points (the space SDL
     * pointer events use), letterbox included. */
    alicehub_zcontrol_note_canvas(w, h);
    /* The game picture inside that window. This is the same rect the engine maps
     * pointer coordinates through (xsystem4/src/input.c:944-945 divides by
     * sdl.viewport), so it is what the control layer must place its cursor with
     * (#W2562). viewport is already in points (gfx_update_screen_scale). */
    if (viewport && viewport->w > 0 && viewport->h > 0)
        alicehub_zcontrol_note_canvas_rect(viewport->x, viewport->y, viewport->w, viewport->h);
    if (w > 0 && h > 0 && drawable_w > 0 && drawable_h > 0) {
        if (w != h && drawable_w != drawable_h && (w > h) != (drawable_w > drawable_h) &&
            viewport->w > 0 && viewport->h > 0) {
            long long vp_w = viewport->w;
            long long vp_h = viewport->h;
            long long dw = drawable_w;
            long long dh = drawable_h;
            int out_w, out_h;
            if (vp_w * dh > vp_h * dw) {
                out_w = drawable_w;
                out_h = (int)(vp_h * dw / vp_w);
            } else {
                out_w = (int)(vp_w * dh / vp_h);
                out_h = drawable_h;
            }
            if (out_w > 0 && out_h > 0) {
                glViewport((drawable_w - out_w) / 2, (drawable_h - out_h) / 2, out_w, out_h);
            }
            return;
        }
        glViewport(viewport->x * drawable_w / w, viewport->y * drawable_h / h,
                   viewport->w * drawable_w / w, viewport->h * drawable_h / h);
    }
}
