#pragma once
// FPS Compact layout adapted from MC360-Recomp / XeniOS / ReXGlue.
// Copyright 2026 Ben Vanik and MC360-Recomp contributors. BSD-3-Clause.
// See ../app/TouchControls.LICENSE.
#include "../engine/controller_input.h"
#include <array>
#include <vector>

namespace kisak::touch {
using namespace controller;
struct Point { float x=0,y=0; };
struct Rect { float x,y,w,h; Point Center() const {return {x+w*.5f,y+h*.5f};} };
struct Control { int button; const char *label; Rect normalized; };
// The stock layout. The live layout is a mutable copy (State::_layout) that
// starts from these values; the editor changes the copy, never this table,
// so users who never open the editor always get exactly this layout.
inline constexpr Control controls[] = {
    {-1,"",{.055f,.56f,.190f,.315f}},
    {Options,"BACK",{.390f,.045f,.080f,.112f}}, {Menu,"START",{.495f,.045f,.085f,.112f}},
    {L1,"LB",{.660f,.050f,.085f,.112f}}, {R1,"RB",{.765f,.050f,.085f,.112f}},
    {L2,"LT",{.095f,.405f,.120f,.110f}}, {North,"Y",{.760f,.455f,.065f,.115f}},
    {West,"X",{.700f,.585f,.065f,.115f}}, {East,"B",{.820f,.585f,.065f,.115f}},
    {South,"A",{.760f,.715f,.065f,.115f}}, {R2,"RT",{.860f,.405f,.120f,.110f}},
    {L3,"LS",{.250f,.585f,.065f,.115f}}, {R3,"RS",{.895f,.715f,.065f,.115f}}
};
inline constexpr size_t count=std::size(controls);
inline bool MenuControl(size_t i) {
    const int b=controls[i].button;
    return b<0 || b==Menu || b==Options || b==South || b==East || b==L1 || b==R1;
}
inline Rect Resolve(const Control &c, Rect safe) {
    const Rect n=c.normalized;
    const float side=std::min(safe.w*n.w,safe.h*n.h);
    return {safe.x+safe.w*(n.x+n.w*.5f)-side*.5f,
            safe.y+safe.h*(n.y+n.h*.5f)-side*.5f,side,side};
}
inline bool Contains(Rect r, Point p) {
    const Point c=r.Center();const float dx=p.x-c.x,dy=p.y-c.y;
    return dx*dx+dy*dy<=r.w*r.w*.25f;
}
// Engine consumes swipe distances exactly once, including coalesced UI samples.
// At 0.25 degrees per point, distance does not depend on event/render frequency.
inline void SwipeAxes(float dx,float dy,float seconds,float &x,float &y) {
    const float dt=std::max(seconds,.001f);
    x=dx*.25f/(180.0f*dt); y=-dy*.25f/(120.0f*dt);
}
class State {
    struct Capture {uintptr_t id; int control,button; Point anchor,point;};
    std::vector<Capture> captures;
    std::array<double,Count> until{},gap{};
    std::array<unsigned,Count> held{};
    float lookX=0,lookY=0;
    Rect safe{0,0,1,1};
    bool gameplay=false,available=false;
    // Editable layout: a mutable copy of controls[], plus editor state.
    // Gameplay reads _layout; the stock table above is never modified.
    std::array<Control,count> _layout{};
    bool _editing=false;
    uintptr_t _editTouchId=0;
    int _editDrag=-1;
    int _selected=-1;
    Point _editAnchor{};
    bool _editMoved=false;
public:
    State() {
        for (size_t i=0;i<count;++i) _layout[i]=controls[i];
    }
    // Live layout (what Frame/Hit use). Defaults are kisak::touch::controls.
    const std::array<Control,count> &Layout() const { return _layout; }
    void SetLayout(const Control *items, size_t n) {
        if (!items) return;
        const size_t m=std::min(n,count);
        for (size_t i=0;i<m;++i) {
            Control c=items[i];
            if (!std::isfinite(c.normalized.x)||!std::isfinite(c.normalized.y)||
                !std::isfinite(c.normalized.w)||!std::isfinite(c.normalized.h)) continue;
            c.normalized.w=std::clamp(c.normalized.w,0.02f,0.60f);
            c.normalized.h=std::clamp(c.normalized.h,0.02f,0.60f);
            c.normalized.x=std::clamp(c.normalized.x,0.0f,1.0f-c.normalized.w);
            c.normalized.y=std::clamp(c.normalized.y,0.0f,1.0f-c.normalized.h);
            _layout[i]=c;
        }
        Cancel();
    }
    // Editor mode: touches drag buttons instead of pressing them, and no
    // input is reported. The move stick (index 0) drags like any button.
    void SetEditing(bool editing) {
        if (_editing==editing) return;
        Cancel();
        _editing=editing;
    }
    bool Editing() const { return _editing; }
    int Selected() const { return _selected; }
    void Select(int i) { _selected=(i>=0 && (size_t)i<count)?i:-1; }
    void MoveControl(size_t i, float dx, float dy) {
        if (i>=count) return;
        Control &c=_layout[i];
        c.normalized.x=std::clamp(c.normalized.x+dx,0.0f,1.0f-c.normalized.w);
        c.normalized.y=std::clamp(c.normalized.y+dy,0.0f,1.0f-c.normalized.h);
    }
    void SetControlSize(size_t i, float w, float h) {
        if (i>=count) return;
        Control &c=_layout[i];
        const float nw=std::clamp(w,0.02f,0.60f), nh=std::clamp(h,0.02f,0.60f);
        const float cx=c.normalized.x+c.normalized.w*0.5f, cy=c.normalized.y+c.normalized.h*0.5f;
        c.normalized.w=nw; c.normalized.h=nh;
        c.normalized.x=std::clamp(cx-nw*0.5f,0.0f,1.0f-nw);
        c.normalized.y=std::clamp(cy-nh*0.5f,0.0f,1.0f-nh);
    }
    void SetBounds(Rect bounds) {
        // UIKit may lay out an unchanged overlay while a finger is still down.
        if (safe.x==bounds.x && safe.y==bounds.y && safe.w==bounds.w && safe.h==bounds.h)return;
        Cancel();safe=bounds;
    }
    void SetContext(bool enabled,bool inGame) {
        if (available!=enabled || gameplay!=inGame) Cancel();
        available=enabled;gameplay=inGame;
    }
    bool Gameplay() const {return gameplay;}
    bool Available() const {return available;}
    Rect Frame(size_t i) const {return Resolve(_layout[i],safe);}
    int Hit(Point p) const {
        if(!available)return -2;
        // Action buttons have priority over the full-screen look zone.
        for(size_t i=1;i<count;++i)
            if((gameplay || MenuControl(i)) && Contains(Frame(i),p))return int(i);
        if(Contains(Frame(0),p))return 0;
        return gameplay?-1:-2;
    }
    void Down(uintptr_t id,Point p,double now) {
        if(std::any_of(captures.begin(),captures.end(),[id](auto &c){return c.id==id;}))return;
        if (_editing) {
            if (!available) return;
            // Topmost control first (later entries draw on top).
            for (size_t i=count;i-- > 0;) {
                if (Contains(Frame(i),p)) {
                    _editTouchId=id; _editDrag=(int)i; _editAnchor=p; _editMoved=false; _selected=(int)i;
                    return;
                }
            }
            _editTouchId=0; _editDrag=-1; _selected=-1;
            return;
        }
        const int i=Hit(p);if(i==-2)return;
        int b=i>0?controls[i].button:-1;
        if(i==0) {
            if(std::any_of(captures.begin(),captures.end(),[](auto &c){return c.control==0 && c.button<0;}))return;
            const Rect r=Frame(0);const Point c=r.Center();const float dx=p.x-c.x,dy=p.y-c.y;
            if(std::hypot(dx,dy)>r.w*.32f)
                b=std::fabs(dy)>=std::fabs(dx)?(dy<0?controller::Up:controller::Down):(dx<0?controller::Left:controller::Right);
        }
        if(i==-1 && std::any_of(captures.begin(),captures.end(),[](auto &c){return c.control==-1;}))return;
        if(b>=0) {
            if(!held[b] && until[b]>now)gap[b]=now+.02;
            ++held[b];until[b]=std::max(until[b],now+.075);
        }
        captures.push_back({id,i,b,p,p});
    }
    void Move(uintptr_t id,Point p) {
        if (_editing) {
            if (id!=_editTouchId || _editDrag<0) return;
            const float dx=(p.x-_editAnchor.x)/std::max(safe.w,1.0f);
            const float dy=(p.y-_editAnchor.y)/std::max(safe.h,1.0f);
            if (std::hypot(p.x-_editAnchor.x,p.y-_editAnchor.y)>4.0f) _editMoved=true;
            if (_editMoved) { MoveControl((size_t)_editDrag,dx,dy); _editAnchor=p; }
            return;
        }
        for(auto &c:captures)if(c.id==id) {
            if(gameplay && (c.control==-1 || c.button==R2)) {
                lookX+=p.x-c.point.x;lookY+=p.y-c.point.y;
            }
            c.point=p;return;
        }
    }
    void Up(uintptr_t id) {
        if (_editing) {
            if (id==_editTouchId) { _editTouchId=0; _editDrag=-1; }
            return;
        }
        for(auto it=captures.begin();it!=captures.end();++it)if(it->id==id) {
            if(it->button>=0 && held[it->button])--held[it->button];
            captures.erase(it);return;
        }
    }
    void CancelTouch(uintptr_t id) {
        for(const auto &c:captures)if(c.id==id && c.button>=0) {
            // Preserve other fingers holding this button.
            if(held[c.button]<=1)until[c.button]=gap[c.button]=0;
            break;
        }
        Up(id);
    }
    void Cancel() {
        captures.clear();held.fill(0);until.fill(0);gap.fill(0);lookX=lookY=0;
        _editTouchId=0;_editDrag=-1;_selected=-1;
    }
    bool Pressed(int b,double now)const {return (held[b] || until[b]>now) && now>=gap[b];}
    Point MoveKnob()const {
        for(auto &c:captures)if(c.control==0 && c.button<0) {
            const float radius=Frame(0).w*.32f;
            const float x=c.point.x-c.anchor.x,y=c.point.y-c.anchor.y,len=std::hypot(x,y);
            const float scale=len>radius?radius/len:1;
            return {x*scale,y*scale};
        }
        return {};
    }
    Snapshot Sample(double now) {
        Snapshot s;s.connected=available;s.touch=true;
        if(!available)return s;
        for(int b=0;b<Count;++b)if(Pressed(b,now))s.buttons|=1u<<b;
        for(auto &c:captures)if(c.control==0 && c.button<0) {
            const Point d=MoveKnob();const float radius=std::max(Frame(0).w*.32f,1.0f);
            s.leftX=d.x/radius;s.leftY=-d.y/radius;
        }
        s.leftTrigger=(s.buttons&(1u<<L2))?1:0;s.rightTrigger=(s.buttons&(1u<<R2))?1:0;
        s.lookDeltaX=lookX;s.lookDeltaY=lookY;lookX=lookY=0;
        return s;
    }
};
}
