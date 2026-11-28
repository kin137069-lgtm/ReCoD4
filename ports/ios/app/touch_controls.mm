// FPS Compact appearance and positions adapted from the user's MC360-Recomp
// XeniOS/ReXGlue overlay. Copyright 2026 Ben Vanik and MC360-Recomp contributors.
// BSD-3-Clause; see TouchControls.LICENSE.
#import "touch_controls.h"
#import "touch_layout.h"
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include "../input/TouchControls.h"

@implementation KISTouchControls {
    kisak::touch::State _input;
    NSMutableArray<UIView *> *_shells;
    UIView *_knob;
    UIButton *_editButton;
    CGFloat _clarity;
    BOOL _available;
    BOOL _editing;
    BOOL _showsEditButton;
    int _context;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self=[super initWithFrame:frame])) return nil;
    self.multipleTouchEnabled=YES;
    _clarity=KISTouchClarityLoad();
    self.backgroundColor=UIColor.clearColor;
    self.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    _showsEditButton=YES;
    _shells=[NSMutableArray array];
    for (const auto &control:kisak::touch::controls) {
        UIView *shell=[UIView new];
        shell.userInteractionEnabled=NO;
        shell.layer.borderWidth=1.5;
        shell.layer.borderColor=[UIColor colorWithWhite:1 alpha:(control.button<0?.38:.32)*_clarity].CGColor;
        shell.backgroundColor=[UIColor colorWithWhite:1 alpha:(control.button<0?.10:.08)*_clarity];
        UILabel *label=[UILabel new];
        label.text=[NSString stringWithUTF8String:control.label];
        label.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
        label.textColor=[UIColor colorWithWhite:1 alpha:.92*_clarity];
        label.textAlignment=NSTextAlignmentCenter;
        label.adjustsFontSizeToFitWidth=YES;
        label.minimumScaleFactor=.6;
        label.tag=100;
        [shell addSubview:label];
        if (control.button<0) {
            NSArray *symbols=@[@"chevron.up",@"chevron.down",@"chevron.left",@"chevron.right"];
            for (NSUInteger n=0;n<4;++n) {
                UIImageView *arrow=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbols[n]]];
                arrow.tintColor=UIColor.whiteColor;arrow.alpha=.85*_clarity;arrow.tag=101+n;
                arrow.contentMode=UIViewContentModeCenter;[shell addSubview:arrow];
            }
        }
        [_shells addObject:shell];[self addSubview:shell];
    }
    _knob=[UIView new];_knob.userInteractionEnabled=NO;
    _knob.backgroundColor=[UIColor colorWithWhite:1 alpha:.18*_clarity];
    _knob.layer.borderWidth=1.5;
    _knob.layer.borderColor=[UIColor colorWithWhite:1 alpha:.72*_clarity].CGColor;
    [self addSubview:_knob];self.hidden=YES;
    // Gear button: opens the in-app controls editor. Top-left is free of
    // game buttons; as a subview it wins hit-testing over the look zone.
    _editButton=[UIButton buttonWithType:UIButtonTypeSystem];
    [_editButton setImage:[UIImage systemImageNamed:@"gearshape"] forState:UIControlStateNormal];
    _editButton.tintColor=[UIColor colorWithWhite:1 alpha:.75*_clarity];
    _editButton.backgroundColor=[UIColor colorWithWhite:0 alpha:.20*_clarity];
    _editButton.accessibilityLabel=@"Edit controls";
    [_editButton addTarget:self action:@selector(editTapped) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_editButton];
    [self applySavedLayout];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applySavedLayout)
                                               name:KISTouchLayoutDidChangeNotification object:nil];
    return self;
}
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (void)editTapped {
    if (self.editRequested) self.editRequested();
}
- (void)setEditing:(BOOL)editing {
    if (_editing==editing) return;
    _editing=editing;
    _input.SetEditing(editing);
    _editButton.hidden=editing || !_showsEditButton;
    [self refreshVisuals];
}
- (BOOL)editing { return _editing; }
- (void)setShowsEditButton:(BOOL)showsEditButton {
    _showsEditButton=showsEditButton;
    _editButton.hidden=!showsEditButton;
    [self setNeedsLayout];
}
- (BOOL)showsEditButton { return _showsEditButton; }
- (void)setClarity:(float)clarity {
    if (!isfinite(clarity)) clarity=1.0f;
    clarity=fminf(1.0f,fmaxf(0.1f,clarity));
    if (clarity==_clarity) return;
    _clarity=clarity;
    [self refreshVisuals];
}
- (float)clarity { return (float)_clarity; }
- (NSInteger)selectedControl { return _input.Selected(); }
- (void)setLayout:(const kisak::touch::Control *)items count:(size_t)n {
    _input.SetLayout(items,n);
    [self refreshFrames];
}
- (void)getLayout:(kisak::touch::Control *)out count:(size_t)n {
    if (!out) return;
    const auto &layout=_input.Layout();
    const size_t m=std::min(n,kisak::touch::count);
    for (size_t i=0;i<m;++i) out[i]=layout[i];
}
- (void)setSelectedControlSize:(float)factor {
    const int sel=_input.Selected();
    if (sel<0) return;
    const kisak::touch::Control &def=kisak::touch::controls[sel];
    _input.SetControlSize((size_t)sel,def.normalized.w*factor,def.normalized.h*factor);
    [self refreshFrames];
}
- (void)applySavedLayout {
    _clarity=KISTouchClarityLoad();
    kisak::touch::Control items[kisak::touch::count];
    KISTouchLayoutLoad(items,kisak::touch::count);
    _input.SetLayout(items,kisak::touch::count);
    [self refreshFrames];
    [self refreshVisuals];
}
- (void)refreshFrames {
    CGRect area=UIEdgeInsetsInsetRect(self.bounds,self.safeAreaInsets);
    area=CGRectInset(area,4,4);
    for (size_t i=0;i<kisak::touch::count;++i) {
        const auto frame=_input.Frame(i);UIView *shell=_shells[i];
        shell.frame=CGRectMake(frame.x,frame.y,frame.w,frame.h);
        shell.layer.cornerRadius=frame.w*.5f;
        [shell viewWithTag:100].frame=CGRectInset(shell.bounds,5,5);
        if (i==0) {
            const CGFloat c=frame.w*.5f,r=frame.w*.41f,size=MAX(frame.w*.15f,18);
            const CGPoint centers[]={{c,c-r},{c,c+r},{c-r,c},{c+r,c}};
            for (NSUInteger n=0;n<4;++n)
                [shell viewWithTag:101+n].frame=CGRectMake(centers[n].x-size/2,centers[n].y-size/2,size,size);
        }
    }
    if (_showsEditButton && !_editing) {
        const CGFloat size=40;
        _editButton.frame=CGRectMake(area.origin.x+8,area.origin.y+8,size,size);
        _editButton.layer.cornerRadius=size/2;
        _editButton.hidden=NO;
    } else {
        _editButton.hidden=YES;
    }
}
- (void)layoutSubviews {
    [super layoutSubviews];
    const UIEdgeInsets insets=self.safeAreaInsets;
    CGRect safe=UIEdgeInsetsInsetRect(self.bounds,insets);
    safe=CGRectInset(safe,4,4);
    _input.SetBounds({float(safe.origin.x),float(safe.origin.y),float(safe.size.width),float(safe.size.height)});
    [self refreshFrames];
    [self refreshVisuals];
    if(self.inputChanged)self.inputChanged();
}
- (void)setAvailable:(BOOL)available context:(int)context {
    if(_available==available && _context==context)return;
    _available=available;_context=context;
    _input.SetContext(available && context!=2,context==1);
    self.hidden=!available || context==2;
    [self refreshVisuals];
}
- (void)refreshVisuals {
    [self refreshFrames];
    const double now=CACurrentMediaTime();
    for(size_t i=0;i<kisak::touch::count;++i) {
        UIView *shell=_shells[i];const auto &control=kisak::touch::controls[i];
        shell.hidden=_context!=1 && !kisak::touch::MenuControl(i);
        const BOOL pressed=control.button>=0 && _input.Pressed(control.button,now);
        // Pressed alphas scale by the same factor, so a pressed button stays
        // visibly distinct from an unpressed one at any clarity.
        shell.backgroundColor=[UIColor colorWithWhite:1 alpha:(pressed?.23:(i==0?.10:.08))*_clarity];
        shell.layer.borderColor=[UIColor colorWithWhite:1 alpha:(pressed?.78:(i==0?.38:.32))*_clarity].CGColor;
        UILabel *label = (UILabel *)[shell viewWithTag:100];
        label.textColor=[UIColor colorWithWhite:1 alpha:.92*_clarity];
        if (i==0) for (NSUInteger n=0;n<4;++n) {
            UIView *arrow=[shell viewWithTag:101+n];
            arrow.alpha=.85*_clarity;
        }
    }
    _knob.backgroundColor=[UIColor colorWithWhite:1 alpha:.18*_clarity];
    _knob.layer.borderColor=[UIColor colorWithWhite:1 alpha:.72*_clarity].CGColor;
    _editButton.tintColor=[UIColor colorWithWhite:1 alpha:.75*_clarity];
    _editButton.backgroundColor=[UIColor colorWithWhite:0 alpha:.20*_clarity];
    const auto frame=_input.Frame(0);const auto center=frame.Center();const auto move=_input.MoveKnob();
    const CGFloat side=frame.w*.30f;
    _knob.frame=CGRectMake(center.x+move.x-side*.5f,center.y+move.y-side*.5f,side,side);
    _knob.layer.cornerRadius=side*.5f;
}
- (kisak::controller::Snapshot)sample {
    [self refreshVisuals];
    return _input.Sample(CACurrentMediaTime());
}
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    (void)event;
    return !self.hidden && _input.Hit({float(point.x),float(point.y)})!=-2;
}
// The gear must stay tappable in menus too, where pointInside returns NO for
// background taps (they pass through to the engine's menu). Check it first.
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (!_editButton.hidden) {
        CGPoint p=[self convertPoint:point toView:_editButton];
        if ([_editButton pointInside:p withEvent:event]) return _editButton;
    }
    return [super hitTest:point withEvent:event];
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    for(UITouch *touch in touches) {
        const CGPoint p=[touch locationInView:self];
        _input.Down(reinterpret_cast<uintptr_t>((__bridge void*)touch),{float(p.x),float(p.y)},CACurrentMediaTime());
    }
    [self refreshVisuals];if(self.inputChanged)self.inputChanged();
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    for(UITouch *touch in touches) {
        const CGPoint p=[touch locationInView:self];
        _input.Move(reinterpret_cast<uintptr_t>((__bridge void*)touch),{float(p.x),float(p.y)});
    }
    [self refreshVisuals];if(self.inputChanged)self.inputChanged();
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    for(UITouch *touch in touches)_input.Up(reinterpret_cast<uintptr_t>((__bridge void*)touch));
    [self refreshVisuals];if(self.inputChanged)self.inputChanged();
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    for(UITouch *touch in touches)
        _input.CancelTouch(reinterpret_cast<uintptr_t>((__bridge void*)touch));
    [self refreshVisuals];if(self.inputChanged)self.inputChanged();
}
- (void)cancelInputs { _input.Cancel();[self refreshVisuals]; }
@end
