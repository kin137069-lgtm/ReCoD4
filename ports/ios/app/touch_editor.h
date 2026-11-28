#pragma once
// In-app touch controls editor: drag buttons to move them (including the move
// stick), resize the selected button with a slider, and rebind what each
// button does. The layout is saved in NSUserDefaults and the live overlay
// reloads it when the editor closes; bindings are saved to
// Documents/main/buttons_custom_alt.cfg and take effect immediately.
#import <UIKit/UIKit.h>

@interface KISTouchEditorViewController : UIViewController
@end
