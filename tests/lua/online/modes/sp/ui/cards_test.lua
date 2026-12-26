-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/ui/cards.lua over a fake kit and fake keys: the row's texts, its place, one group for all offers, the
-- two inputs (5 to 7 held, RB with the D-pad), how often and how cheaply they are read, a key held before the row came, no input while it is hidden, the hidden
-- states and a HUD error.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local View=require('online.modes.sp.ui.cards')
local EN=require('ui.text').en.sp.cards

local function fake()
    local f={down={},shown={},builds=0,calls={},held=false,paused=false,world=true,off=false,holding=false,reads=0,keys=0,logs={}}
    local kit={}
    function kit.add(name,place,build)
        f.builds,f.place=f.builds+1,place
        f.boxes={}
        local b={}
        function b.text(x,y,_,_,color) local t={x=x,y=y,color_=color}; t.set=function(s) t.text=s end return t end
        function b.image(x,y,w,h,_,tint)
            f.boxes[#f.boxes+1]={x,y,w,h}
            local t={tint_=tint}
            t.show=function(on) t.on=on end
            t.tint=function(c) t.tint_=c end
            return t
        end
        f.view=build(b)
    end
    function kit.view() return f.shown.sp_cards and f.view or nil end
    function kit.show(name,on) f.shown[name]=on end
    function kit.paused() return f.paused end
    function kit.menu_held() return f.held end
    function kit.holding() return f.holding end
    function kit.language() return 'en' end
    local function d(name,up,down) return {name=name,up=up,down=down} end
    f.s={wave=4,left=11.6,mark=1,cards={d('Monk','a','b'),d('Quickdraw','c','d'),d('Sharpshooter','e','No dash attacks')}}
    local cards={shown=function() return f.s end}
    function cards.pick(n) f.calls[#f.calls+1]='pick '..n; f.s=nil return true end
    function cards.move() f.calls[#f.calls+1]='move'; f.s.mark=f.s.mark%3+1 return true end
    function cards.confirm() f.calls[#f.calls+1]='confirm'; f.s=nil return true end
    function cards.marked() if f.s then return f.s.mark,f.s.picked end end
    local function down(name) f.keys=f.keys+1 return f.down[name]==true end
    f.v=View.new({kit=function() return kit end,theme={text=0,grey=1,white=2,teal=3,burst=4,beta=5,panel=6},
        settings={ui_language='english'},cards=cards,off=function() return f.off end,world=function() return f.world end,
        down=function() f.reads=f.reads+1 return down end,
        log=function(m) f.logs[#f.logs+1]=m end})
    f.v.tick()
    return f
end
local now=10
local function frames(f,seconds) for _=1,math.floor(seconds*50+0.5) do now=now+0.02; f.v.frame(now) end end
local function press(f,seconds,...)
    for _,k in ipairs({...}) do f.down[k]=true end
    frames(f,seconds)
    for _,k in ipairs({...}) do f.down[k]=nil end
    frames(f,0.08)
end
local function calls(f) return table.concat(f.calls,',') end

-- The row: what each card gives and costs, the time, the keys. Clear of EVE's HP, the feed and chat, the wave counter
-- and the modifier chips (mod_chips_test's list).
local f=fake()
assert(f.shown.sp_cards and f.view.title.text==EN.own and f.view.left.text==EN.left:format(12) and f.view.keys.text==EN.keys)
assert(f.view[3].name.text=='7  Sharpshooter' and f.view[3].up.text=='+ e' and f.view[3].down.text=='- No dash attacks')
assert(f.view[1].mark.on and not f.view[2].mark.on and f.view[1].votes.text=='')
local p=f.place
for _,k in ipairs({{0,1700,1400,2160},{96,330,1896,1400},{1400,2000,2440,2160},{3352,868,3792,1528},{3280,980,3760,1060}}) do
    assert(not (p.x<k[3] and k[1]<p.x+p.w and p.y<k[4] and k[2]<p.y+p.h),'the row covers '..table.concat(k,','))
end
for _,b in ipairs(f.boxes) do assert(b[1]>=0 and b[2]>=0 and b[1]+b[3]<=p.w and b[2]+b[4]<=p.h) end
-- Another offer writes the texts. No second group.
f.s.cards[1]={name='Fortress',up='x',down='y'}; f.v.tick()
assert(f.view[1].name.text=='5  Fortress' and f.builds==1)
-- A team card: the votes for each, and that hers is in.
f=fake(); f.s.team,f.s.votes=true,{0,2,1}; f.v.tick()
assert(f.view.title.text==EN.team and f.view[2].votes.text==EN.votes:format(2))
f.s.picked,f.s.mark=2,2; f.v.tick()
assert(f.view.title.text==EN.voted and f.view.keys.text=='' and f.view[2].mark.on and f.view[2].mark.tint_==3)

-- Keyboard: held, once. A tap takes nothing.
f=fake()
frames(f,0.1); press(f,0.2,'Six')
assert(calls(f)=='')
press(f,1,'Six')
assert(calls(f)=='pick 2',calls(f))
f=fake(); frames(f,0.1); press(f,0.5,'Seven'); assert(calls(f)=='pick 3')
-- SB's own skill keys and the number pad take no card. A Beta or Burst skill is a held 1 to 3.
f=fake(); frames(f,0.1)
for _,k in ipairs({'One','Two','Three','Four','NumPadOne','NumPadTwo','NumPadThree'}) do press(f,1,k) end
assert(calls(f)=='','a key the game uses in a fight took a card: '..calls(f))
-- The read: at most 30 times a second whatever the frame rate is, with no garbage of its own.
f=fake(); f.v.frame(now)
collectgarbage() collectgarbage('stop')
local reads,kb=f.reads,collectgarbage('count')
for i=1,1200 do f.v.frame(now+i/120) end
now=now+11
kb=collectgarbage('count')-kb
collectgarbage('restart')
assert(f.reads-reads<=301 and f.reads-reads>=200,(f.reads-reads)..' reads in 10 s')
assert(f.keys<=6*f.reads and kb<1,kb..' KB of garbage in 10 s')
-- Gamepad: RB with D-pad Left goes on, RB with D-pad Right takes. Once a press. Alone they do nothing here.
f=fake(); frames(f,0.1)
press(f,0.2,'Gamepad_DPad_Left'); press(f,0.2,'Gamepad_DPad_Right'); press(f,0.2,'Gamepad_RightShoulder')
press(f,0.2,'Gamepad_LeftShoulder','Gamepad_DPad_Left') -- The chat's.
assert(calls(f)=='')
press(f,0.2,'Gamepad_RightShoulder','Gamepad_DPad_Left')
assert(calls(f)=='move' and f.view[2].mark.on and not f.view[1].mark.on,'the mark waits for the next pass')
press(f,0.2,'Gamepad_RightShoulder','Gamepad_DPad_Right')
assert(calls(f)=='move,confirm')
-- A key that was down as the row came up counts once it was let go.
f=fake(); f.down.Five,f.down.Gamepad_RightShoulder,f.down.Gamepad_DPad_Right=true,true,true
frames(f,2); assert(calls(f)=='',calls(f))
f.down={}; frames(f,0.1); press(f,0.5,'Five'); assert(calls(f)=='pick 1')

-- Hidden, and then no key is read: no cards, a menu, a held menu, the chat box or another screen of ours, photo mode,
-- sbo off.
for _,set in ipairs({function(g) g.s=nil end,function(g) g.paused=true end,function(g) g.held=true end,
    function(g) g.holding=true end,function(g) g.world=false end,function(g) g.off=true end}) do
    f=fake(); set(f); f.v.tick()
    assert(f.shown.sp_cards==false)
    local reads=f.reads
    press(f,1,'Five')
    assert(f.reads==reads and calls(f)=='')
end
-- The chat box opens between two passes: its digits pick no card.
f=fake(); frames(f,0.1); f.holding=true; press(f,1,'Five'); assert(calls(f)=='')
-- An error logs once, hides the row and stops it.
f=fake(); f.s.cards[2]=nil; f.s.cards[1]={}; f.v.tick(); f.v.tick()
assert(#f.logs==1 and f.logs[1]:find('^STOP: cards') and f.shown.sp_cards==false)
-- Without the kit nothing is read.
View.new({kit=function() end,cards={shown=function() error('read') end}}).tick()
print('online/modes/sp/ui/cards_test ok')
