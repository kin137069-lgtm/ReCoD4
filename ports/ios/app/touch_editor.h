#pragma once
// In-app touch controls editor: drag buttons to move them (including the move
// stick), resize the selected button with a slider, fade all buttons with the
// clarity slider, and rebind what each button does. The layout and clarity
// are saved in NSUserDefaults and the live overlay reloads them when the
// editor closes; bindings are saved to
// Documents/main/buttons_custom_alt.cfg and take effect immediately.
#import <UIKit/UIKit.h>

@interface KISTouchEditorViewController : UIViewController
@end
