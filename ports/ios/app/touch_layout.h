#pragma once
// Persistence for the editable touch layout, and the custom bindings file.
//
// The layout is the 14 normalized rects from kisak::touch::controls, saved in
// NSUserDefaults under KISTouchLayoutV1 (the app already keeps its engine-mode
// setting in NSUserDefaults). Absent or invalid data means "use the defaults".
// The notification fires after the saved layout changes (editor Done / Reset)
// so the live overlay can reload without restarting the app.
#import <Foundation/Foundation.h>
#include "../input/TouchControls.h"

extern NSString *const KISTouchLayoutDidChangeNotification;

// Button clarity (0.1–1.0): scales every touch-overlay alpha (shell fill and
// border, labels, move-stick arrows and knob, gear button). Saved in
// NSUserDefaults under KISTouchClarityV1. Absent or invalid data means 1.0,
// which reproduces today's fixed alphas exactly.
float KISTouchClarityLoad(void);
void KISTouchClaritySave(float clarity);
void KISTouchClarityReset(void);

// Copies the saved layout into out (starting from the stock table). Returns
// NO when nothing valid is saved; the caller then keeps the defaults.
BOOL KISTouchLayoutLoad(kisak::touch::Control *out, size_t count);
void KISTouchLayoutSave(const kisak::touch::Control *items, size_t count);
void KISTouchLayoutReset(void);

// Path of the custom controller-bindings file in the game data folder
// (Documents/main/buttons_custom_alt.cfg). The engine reads it when
// gpad_buttonConfig is "buttons_custom".
NSString *KISTouchLayoutBindingsPath(void);

// Writes buttons_custom_alt.cfg from button-index -> command entries.
// commands must cover every bindable button (see KISTouchLayoutActions and
// the stock table in controller_input.cpp); entries that are missing keep
// their stock command because LoadLayout starts from the defaults.
BOOL KISTouchLayoutWriteBindings(NSDictionary<NSNumber *, NSString *> *commands);
void KISTouchLayoutDeleteBindings(void);

// The command the stock layout binds to a controller button ("" if none).
// Mirrors defaultCommands in ports/ios/engine/controller_input.cpp.
const char *KISTouchLayoutDefaultCommand(int button);

// Actions the editor offers for rebinding: @{@"command":..., @"name":...}.
NSArray<NSDictionary<NSString *, NSString *> *> *KISTouchLayoutActions(void);

// Controller buttons the editor lets the user rebind (touch buttons only;
// START opens the pause menu in the engine and the move stick is movement).
NSArray<NSNumber *> *KISTouchLayoutRebindableButtons(void);
