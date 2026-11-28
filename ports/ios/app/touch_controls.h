#pragma once
#import <UIKit/UIKit.h>
#include "../engine/controller_input.h"
#include "../input/TouchControls.h"
@interface KISTouchControls : UIView
@property(nonatomic,copy) void (^inputChanged)(void);
// Called when the player taps the gear button (top-left of the overlay).
@property(nonatomic,copy) void (^editRequested)(void);
// Editing mode (used by the controls editor): touches drag buttons instead
// of pressing them, and no input is reported.
@property(nonatomic) BOOL editing;
// Whether the gear button is shown. Default YES; the editor hides it in its
// own preview overlay.
@property(nonatomic) BOOL showsEditButton;
- (void)setAvailable:(BOOL)available context:(int)context;
- (kisak::controller::Snapshot)sample;
- (void)cancelInputs;
// Editor support.
- (NSInteger)selectedControl;
- (void)setLayout:(const kisak::touch::Control *)items count:(size_t)n;
- (void)getLayout:(kisak::touch::Control *)out count:(size_t)n;
- (void)setSelectedControlSize:(float)factor;
- (void)applySavedLayout;
// Button clarity (0.1–1.0): scales every overlay alpha. 1.0 reproduces the
// stock look exactly. Setting it repaints the overlay immediately.
- (void)setClarity:(float)clarity;
- (float)clarity;
- (void)refreshFrames;
@end
