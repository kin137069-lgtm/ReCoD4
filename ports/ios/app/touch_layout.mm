// Persistence for the editable touch layout and the custom bindings file.
#import "touch_layout.h"
#include "../engine/controller_input.h"

NSString *const KISTouchLayoutDidChangeNotification = @"KISTouchLayoutDidChangeNotification";
static NSString *const kLayoutKey = @"KISTouchLayoutV1";
static NSString *const kClarityKey = @"KISTouchClarityV1";

float KISTouchClarityLoad(void) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if (![defaults objectForKey:kClarityKey]) return 1.0f;
    const double value = [defaults doubleForKey:kClarityKey];
    if (!isfinite(value)) return 1.0f;
    return (float)fmin(1.0, fmax(0.1, value));
}

void KISTouchClaritySave(float clarity) {
    if (!isfinite(clarity)) clarity = 1.0f;
    clarity = fminf(1.0f, fmaxf(0.1f, clarity));
    [NSUserDefaults.standardUserDefaults setDouble:clarity forKey:kClarityKey];
}

void KISTouchClarityReset(void) {
    [NSUserDefaults.standardUserDefaults removeObjectForKey:kClarityKey];
}

static BOOL ValidRect(double x, double y, double w, double h) {
    return isfinite(x) && isfinite(y) && isfinite(w) && isfinite(h) &&
           w >= 0.02 && w <= 0.60 && h >= 0.02 && h <= 0.60 &&
           x >= 0.0 && y >= 0.0 && x + w <= 1.0 && y + h <= 1.0;
}

BOOL KISTouchLayoutLoad(kisak::touch::Control *out, size_t count) {
    if (!out) return NO;
    for (size_t i = 0; i < count && i < kisak::touch::count; ++i) out[i] = kisak::touch::controls[i];
    NSArray *saved = [NSUserDefaults.standardUserDefaults arrayForKey:kLayoutKey];
    if (!saved || saved.count != kisak::touch::count * 4) return NO;
    for (size_t i = 0; i < kisak::touch::count && i < count; ++i) {
        const double x = [saved[i * 4] doubleValue], y = [saved[i * 4 + 1] doubleValue];
        const double w = [saved[i * 4 + 2] doubleValue], h = [saved[i * 4 + 3] doubleValue];
        if (!ValidRect(x, y, w, h)) return NO;
        out[i].normalized = {(float)x, (float)y, (float)w, (float)h};
    }
    return YES;
}

void KISTouchLayoutSave(const kisak::touch::Control *items, size_t count) {
    if (!items) return;
    NSMutableArray *saved = [NSMutableArray arrayWithCapacity:kisak::touch::count * 4];
    for (size_t i = 0; i < kisak::touch::count; ++i) {
        const kisak::touch::Rect r = i < count ? items[i].normalized : kisak::touch::controls[i].normalized;
        [saved addObject:@(r.x)]; [saved addObject:@(r.y)];
        [saved addObject:@(r.w)]; [saved addObject:@(r.h)];
    }
    [NSUserDefaults.standardUserDefaults setObject:saved forKey:kLayoutKey];
}

void KISTouchLayoutReset(void) {
    [NSUserDefaults.standardUserDefaults removeObjectForKey:kLayoutKey];
}

static NSString *DocumentsPath(void) {
    return NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
}

NSString *KISTouchLayoutBindingsPath(void) {
    return [[DocumentsPath() stringByAppendingPathComponent:@"main"]
        stringByAppendingPathComponent:@"buttons_custom_alt.cfg"];
}

// Controller button enum -> config file button name (kButtonNames in controller_input.cpp).
static const char *ButtonConfigName(int button) {
    using namespace kisak::controller;
    switch (button) {
        case South: return "BUTTON_A";
        case East: return "BUTTON_B";
        case West: return "BUTTON_X";
        case North: return "BUTTON_Y";
        case L1: return "BUTTON_LSHLDR";
        case R1: return "BUTTON_RSHLDR";
        case L2: return "BUTTON_LTRIG";
        case R2: return "BUTTON_RTRIG";
        case L3: return "BUTTON_LSTICK";
        case R3: return "BUTTON_RSTICK";
        case Menu: return "BUTTON_START";
        case Options: return "BUTTON_BACK";
        case Up: return "DPAD_UP";
        case Down: return "DPAD_DOWN";
        case Left: return "DPAD_LEFT";
        case Right: return "DPAD_RIGHT";
        default: return nullptr;
    }
}

BOOL KISTouchLayoutWriteBindings(NSDictionary<NSNumber *, NSString *> *commands) {
    NSMutableString *text = [NSMutableString stringWithString:
        @"// Custom controller layout, written by the COD4iOS in-app controls editor.\n"
        @"// Loaded when gpad_buttonConfig is \"buttons_custom\". Delete this file (or use\n"
        @"// Reset bindings in the editor) to go back to the stock layout.\n"];
    for (int b = 0; b < kisak::controller::Count; ++b) {
        const char *name = ButtonConfigName(b);
        if (!name) continue;
        NSString *command = commands[@(b)];
        if (!command) command = @(KISTouchLayoutDefaultCommand(b));
        [text appendFormat:@"bind %s \"%@\"\n", name, command];
    }
    NSString *path = KISTouchLayoutBindingsPath();
    [NSFileManager.defaultManager createDirectoryAtPath:path.stringByDeletingLastPathComponent
                            withIntermediateDirectories:YES attributes:nil error:nil];
    return [text writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

void KISTouchLayoutDeleteBindings(void) {
    [NSFileManager.defaultManager removeItemAtPath:KISTouchLayoutBindingsPath() error:nil];
}

const char *KISTouchLayoutDefaultCommand(int button) {
    using namespace kisak::controller;
    switch (button) {
        case South: return "+gostand";
        case East: return "+stance";
        case West: return "+usereload";
        case North: return "weapnext";
        case L1: return "+smoke";
        case R1: return "+frag";
        case L2: return "+speed_throw";
        case R2: return "+attack";
        case L3: return "+breath_sprint";
        case R3: return "+melee";
        case Menu: return "";
        case Options: return "+scores";
        case Up: return "+actionslot 1";
        case Down: return "+actionslot 2";
        case Left: return "+actionslot 3";
        case Right: return "+actionslot 4";
        default: return "";
    }
}

NSArray<NSDictionary<NSString *, NSString *> *> *KISTouchLayoutActions(void) {
    return @[
        @{@"command": @"+attack", @"name": @"Fire"},
        @{@"command": @"+speed_throw", @"name": @"Aim down sights"},
        @{@"command": @"+gostand", @"name": @"Jump"},
        @{@"command": @"+stance", @"name": @"Crouch / prone"},
        @{@"command": @"+usereload", @"name": @"Use / reload"},
        @{@"command": @"weapnext", @"name": @"Switch weapon"},
        @{@"command": @"+frag", @"name": @"Frag grenade"},
        @{@"command": @"+smoke", @"name": @"Tactical grenade"},
        @{@"command": @"+breath_sprint", @"name": @"Sprint / hold breath"},
        @{@"command": @"+melee", @"name": @"Melee"},
        @{@"command": @"+scores", @"name": @"Scoreboard"},
        @{@"command": @"+actionslot 1", @"name": @"Equipment slot 1"},
        @{@"command": @"+actionslot 2", @"name": @"Equipment slot 2"},
        @{@"command": @"+actionslot 3", @"name": @"Equipment slot 3"},
        @{@"command": @"+actionslot 4", @"name": @"Equipment slot 4"},
        @{@"command": @"", @"name": @"None (button does nothing)"},
    ];
}

NSArray<NSNumber *> *KISTouchLayoutRebindableButtons(void) {
    using namespace kisak::controller;
    // Touch buttons only: START opens the pause menu in the engine, and the
    // move stick is movement, not a button.
    return @[@(Options), @(L1), @(R1), @(L2), @(North), @(West), @(East),
             @(South), @(R2), @(L3), @(R3)];
}
