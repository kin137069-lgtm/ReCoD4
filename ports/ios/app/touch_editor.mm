// In-app touch controls editor. Presented full-screen over the game; the game
// keeps running behind it, but the live overlay ignores touches while this
// screen is up (it is covered) and reloads the saved layout when it closes.
#import "touch_editor.h"
#import "touch_controls.h"
#import "touch_layout.h"
#include <math.h>
#include "../engine/controller_input.h"

static UIButton *EditorButton(NSString *title, id target, SEL action) {
    UIButton *item = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *config = [UIButtonConfiguration filledButtonConfiguration];
    config.title = title;
    config.baseBackgroundColor = [UIColor colorWithWhite:0.16 alpha:0.94];
    config.baseForegroundColor = UIColor.whiteColor;
    config.cornerStyle = UIButtonConfigurationCornerStyleMedium;
    config.contentInsets = NSDirectionalEdgeInsetsMake(10, 14, 10, 14);
    item.configuration = config;
    [item addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return item;
}

static UILabel *EditorLabel(NSString *text, CGFloat size, UIFontWeight weight) {
    UILabel *item = [UILabel new];
    item.text = text;
    item.textColor = UIColor.whiteColor;
    item.font = [UIFont systemFontOfSize:size weight:weight];
    item.numberOfLines = 0;
    return item;
}

@implementation KISTouchEditorViewController {
    KISTouchControls *_preview;
    UILabel *_selectedLabel;
    UISlider *_sizeSlider;
    UILabel *_clarityTitle;
    UISlider *_claritySlider;
    UIButton *_actionButton;
    UIButton *_doneButton;
    NSInteger _selected;
    // Effective commands per controller button (what the file will contain).
    NSMutableDictionary<NSNumber *, NSString *> *_commands;
}

- (NSString *)actionNameForCommand:(NSString *)command {
    for (NSDictionary *action in KISTouchLayoutActions())
        if ([action[@"command"] isEqualToString:command]) return action[@"name"];
    return command.length ? command : @"None";
}

- (NSString *)labelForControl:(NSInteger)index {
    if (index == 0) return @"Move stick";
    return @(kisak::touch::controls[index].label);
}

- (int)buttonForControl:(NSInteger)index {
    return kisak::touch::controls[index].button;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.05 alpha:1];
    _selected = -1;

    // Current effective bindings: live engine values, stock defaults as fallback.
    _commands = [NSMutableDictionary new];
    for (int b = 0; b < kisak::controller::Count; ++b) {
        const char *live = KisakApple_ControllerCommandForButton(b);
        NSString *command = (live && *live) ? @(live) : @(KISTouchLayoutDefaultCommand(b));
        _commands[@(b)] = command;
    }

    UILabel *title = EditorLabel(@"Edit Controls", 20, UIFontWeightBold);
    title.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:title];

    // Live preview: the real overlay in editing mode, so dragging there moves
    // the actual buttons. It has no gear button of its own.
    _preview = [[KISTouchControls alloc] initWithFrame:CGRectZero];
    _preview.editing = YES;
    _preview.showsEditButton = NO;
    _preview.translatesAutoresizingMaskIntoConstraints = NO;
    [_preview setAvailable:YES context:1];
    [self.view addSubview:_preview];
    kisak::touch::Control items[kisak::touch::count];
    KISTouchLayoutLoad(items, kisak::touch::count);
    [_preview setLayout:items count:kisak::touch::count];
    __weak KISTouchEditorViewController *weakSelf = self;
    _preview.inputChanged = ^{ [weakSelf previewChanged]; };

    _selectedLabel = EditorLabel(@"Tap a button to edit it. Drag a button to move it.", 14, UIFontWeightRegular);
    _selectedLabel.textColor = [UIColor colorWithWhite:0.75 alpha:1];

    UILabel *sizeTitle = EditorLabel(@"Button size", 13, UIFontWeightMedium);
    _sizeSlider = [UISlider new];
    _sizeSlider.minimumValue = 0.5f;
    _sizeSlider.maximumValue = 2.0f;
    _sizeSlider.value = 1.0f;
    _sizeSlider.enabled = NO;
    [_sizeSlider addTarget:self action:@selector(sizeChanged:) forControlEvents:UIControlEventValueChanged];

    // Button clarity: fades every button (fill, border, labels, knob, gear)
    // together so they get out of the way of the game. 100% is today's look.
    _clarityTitle = EditorLabel(@"Button clarity", 13, UIFontWeightMedium);
    _claritySlider = [UISlider new];
    _claritySlider.minimumValue = 0.1f;
    _claritySlider.maximumValue = 1.0f;
    _claritySlider.value = KISTouchClarityLoad();
    [_claritySlider addTarget:self action:@selector(clarityChanged:) forControlEvents:UIControlEventValueChanged];
    [self updateClarityTitle];

    _actionButton = EditorButton(@"Change action…", self, @selector(changeAction:));
    _actionButton.enabled = NO;
    UIButton *resetLayout = EditorButton(@"Reset layout", self, @selector(resetLayout:));
    UIButton *resetBindings = EditorButton(@"Reset bindings", self, @selector(resetBindings:));
    _doneButton = EditorButton(@"Done", self, @selector(done:));

    UIStackView *rows = [[UIStackView alloc] initWithArrangedSubviews:@[
        _selectedLabel, sizeTitle, _sizeSlider, _clarityTitle, _claritySlider,
        _actionButton, resetLayout, resetBindings, _doneButton]];
    rows.axis = UILayoutConstraintAxisVertical;
    rows.spacing = 10;
    rows.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:rows];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [title.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [title.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [_preview.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:8],
        [_preview.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [_preview.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [_preview.bottomAnchor constraintEqualToAnchor:rows.topAnchor constant:-8],
        [rows.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [rows.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [rows.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-8],
    ]];
}

- (void)previewChanged {
    const NSInteger sel = [_preview selectedControl];
    if (sel != _selected) {
        _selected = sel;
        if (sel >= 0) {
            const kisak::touch::Control &def = kisak::touch::controls[sel];
            kisak::touch::Control items[kisak::touch::count];
            [_preview getLayout:items count:kisak::touch::count];
            const float scale = items[sel].normalized.w / def.normalized.w;
            _sizeSlider.value = scale;
        }
    }
    [self updatePanel];
}

- (void)updatePanel {
    if (_selected < 0) {
        _selectedLabel.text = @"Tap a button to edit it. Drag a button to move it.";
        _sizeSlider.enabled = NO;
        _actionButton.enabled = NO;
        return;
    }
    const int button = [self buttonForControl:_selected];
    NSString *name = [self labelForControl:_selected];
    if (_selected == 0) {
        _selectedLabel.text = @"Move stick — drag it to move it, use the slider to resize it.";
        _actionButton.enabled = NO;
    } else if (button == kisak::controller::Menu) {
        _selectedLabel.text = @"START — opens the pause menu. It cannot be rebound.";
        _actionButton.enabled = NO;
    } else {
        NSString *action = [self actionNameForCommand:_commands[@(button)]];
        _selectedLabel.text = [NSString stringWithFormat:@"%@ — %@", name, action];
        _actionButton.enabled = YES;
    }
    _sizeSlider.enabled = YES;
}

- (void)sizeChanged:(UISlider *)sender {
    if (_selected < 0) return;
    [_preview setSelectedControlSize:sender.value];
}

- (void)updateClarityTitle {
    _clarityTitle.text = [NSString stringWithFormat:@"Button clarity — %d%%",
        (int)lroundf(_claritySlider.value * 100)];
}

- (void)clarityChanged:(UISlider *)sender {
    const float clarity = sender.value;
    [self updateClarityTitle];
    KISTouchClaritySave(clarity);
    // Live preview in the editor, and the real overlay behind this screen
    // (it reloads layout + clarity on the notification).
    [_preview setClarity:clarity];
    [NSNotificationCenter.defaultCenter postNotificationName:KISTouchLayoutDidChangeNotification object:nil];
}

- (void)changeAction:(UIButton *)sender {
    (void)sender;
    if (_selected < 0) return;
    const int button = [self buttonForControl:_selected];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:
        [NSString stringWithFormat:@"%@ does…", [self labelForControl:_selected]]
        message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    __weak KISTouchEditorViewController *weakSelf = self;
    for (NSDictionary *action in KISTouchLayoutActions()) {
        NSString *command = action[@"command"];
        [sheet addAction:[UIAlertAction actionWithTitle:action[@"name"]
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                (void)a;
                KISTouchEditorViewController *strongSelf = weakSelf;
                if (!strongSelf) return;
                strongSelf->_commands[@(button)] = command;
                [strongSelf applyBindings];
                [strongSelf updatePanel];
            }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = sender;
    sheet.popoverPresentationController.sourceRect = sender.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)applyBindings {
    if (!KISTouchLayoutWriteBindings(_commands)) {
        fprintf(stderr, "Controls editor: could not write %s\n",
                KISTouchLayoutBindingsPath().UTF8String);
        return;
    }
    // The engine reloads the layout on its next frame (see LoadLayout).
    KisakApple_SetButtonConfig("buttons_custom");
}

- (void)resetLayout:(UIButton *)sender {
    (void)sender;
    KISTouchLayoutReset();
    kisak::touch::Control items[kisak::touch::count];
    for (size_t i = 0; i < kisak::touch::count; ++i) items[i] = kisak::touch::controls[i];
    [_preview setLayout:items count:kisak::touch::count];
    [NSNotificationCenter.defaultCenter postNotificationName:KISTouchLayoutDidChangeNotification object:nil];
    [self updatePanel];
}

- (void)resetBindings:(UIButton *)sender {
    (void)sender;
    KISTouchLayoutDeleteBindings();
    KisakApple_SetButtonConfig("buttons_default");
    for (int b = 0; b < kisak::controller::Count; ++b)
        _commands[@(b)] = @(KISTouchLayoutDefaultCommand(b));
    [self updatePanel];
}

- (void)done:(UIButton *)sender {
    (void)sender;
    kisak::touch::Control items[kisak::touch::count];
    [_preview getLayout:items count:kisak::touch::count];
    KISTouchLayoutSave(items, kisak::touch::count);
    KISTouchClaritySave(_claritySlider.value);
    [NSNotificationCenter.defaultCenter postNotificationName:KISTouchLayoutDidChangeNotification object:nil];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (BOOL)prefersStatusBarHidden { return YES; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskLandscape;
}

@end
