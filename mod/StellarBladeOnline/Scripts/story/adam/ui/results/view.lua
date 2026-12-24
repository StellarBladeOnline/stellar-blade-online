-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/results/view.lua: the results page of a finished mission, model.lua drawn with ui/kit parts over the
-- whole screen (kit group GROUP). On the left the mission, its tier, the class XP, the class, what it opened, the row of
-- the tier's clears and the button Continue. On the right the boss's cut-out. The background is the mission's painting.
-- tick() opens it by itself, once: she is home (the result says it) and may() finds nothing in the way. The class's and
-- the tiers' emblems are read before that, one a tick. The painting and the cut-out are large: o.load asks for them off
-- the game thread once the page is open. They fade in once they are in memory.
-- Open, the page holds the game's input with the mouse cursor. The game is not paused. Enter, Space, Esc, a right
-- click, a left click on the button and the pad's A and B close it, from ARM s after the open on. The input comes back
-- BACK s after. It closes too in a fight, in a cutscene, with EVE down, when its view goes (a map change) and on stop()
-- (sbo off, sbo ui reset). With the kit off it says the line of the done as a notice, unless that was said at the done.
-- The columns and the names take the first font size of their list that fits (model.lua's width).
-- o: kit, words(), keep (core/keep.lua), load(path) and loop(f) as the missions screen's, emblem(name, folder) ->
-- Texture2D, false (it cannot be read) or nil (not yet), folder that of ui/ whose emblems/ has the file, result() and
-- seen(run) (story.escalation's), may(), busy() (another SBO screen is open), fighting(), away(), log(line), now() in
-- seconds, say(f) (a notice: f(words) its text), and model.lua's open, done_at, name and class.
local Model=require('story.adam.ui.results.model')
local Art=require('story.adam.ui.missions.art')
local Pick=require('story.adam.missions.pick')
local Parts=require('ui.kit.parts')
local THEME=require('ui.kit.kit').THEME
local View={GROUP='adam_results',ARM=0.3,BACK=0.15,OPEN=0.25,CLOSE=0.18,FADE=0.25,POLL=0.05,TRIES=12}
-- Layout units (3840 x 2160). A slot frame's texture is drawn OUT units beyond its slot on each side, with MARGIN of
-- the texture kept unstretched (SB's own slots).
local OUT,MARGIN=62,0.3
local LEFT,WIDTH=240,1520 -- The left column. Its text stands on the lines' middles.
View.ROOM=1600 -- What the three columns may take: the cut-out begins at 1860.
local KICKER_Y,TITLE_Y,NAME_Y,LINE_Y=324,452,615,724
local BADGE,BADGE_Y,BADGE_X=400,240,1630 -- Its x follows the title's end, 1630 at most.
local LABEL_Y,VALUE_Y,NOTE_Y=808,910,1012
local EMBLEM,VALUE_X=124,152 -- An emblem's square and where its text starts, from the column's x.
local BIG=36 -- What a tier's emblem is drawn larger by: its picture has a margin the classes' do not have.
local GAP,LEAST=148,70 -- Between two columns.
local OPEN_Y,SLOT_Y,SLOT_H,SLOT_GAP=1112,1152,168,24
View.HALF=(WIDTH-SLOT_GAP)//2
local COUNT_Y,BAR_Y,BAR_W,BAR_H,BAR_STEP=1432,1476,102,20,118
local ACT_Y,ACT_W,ACT_H=1660,840,120
local UP=320 -- What the clears and the button go up by when the mission opened nothing.
local HINT_X,HINT_Y=3400,1990
local CUT_X,CUT_Y,CUT=1860,140,2100 -- The cut-out's square.
local DARK={R=0.0012,G=0.0018,B=0.0033,A=1}
local INK={R=0.0037,G=0.0048,B=0.007,A=1} -- Text on the lit frame.
local COLD={R=0.275,G=0.381,B=0.578,A=1} -- The small headings.
local function white(a) return {R=1,G=1,B=1,A=a} end
local LINE,SLOT,EMPTY=white(0.18),white(0.55),white(0.13)
-- The kit's font sizes (ui/kit/kit.lua's STYLES).
local SIZE={hero=140,large=110,display=78,title=56,item=40,name=36,hint=30,body=34}
View.TITLES={'hero','large','display'} -- The title.
View.TITLE_ROOM=1480 -- What the title may take beside the badge: Model.width gives about 7 % too much.
View.VALUES={'title','item','name'} -- The columns' values.
View.NAMES={'title','item','name'} -- The mission's name.
View.SLOTS={'item','name','hint'} -- A slot's name.
View.NAME_AT=304 -- Where a slot's name starts.
local MIDDLE={X=0,Y=0.5}
-- The first style of the list in which s takes at most room units, else the last.
local function style_for(s,styles,room)
    for i,style in ipairs(styles) do if Model.width(s,SIZE[style])<=room then return i end end
    return #styles
end
-- The columns' looks, the picked one first: the font size of the values (View.VALUES) and whether the note of the XP
-- stands beside its number or under it.
local LOOKS={{1,true},{2,true},{1,false},{2,false},{3,false}}
-- Where the columns of page d go: the font size of their values, the x of tier, xp and class (nil: not shown) from
-- LEFT, the width of all, and whether the XP's note stands beside its number.
function View.columns(d)
    local shown,widths={},{}
    for _,k in ipairs({'tier','xp','class'}) do if d[k] then shown[#shown+1]=k end end
    for l,look in ipairs(LOOKS) do
        local style,beside=View.VALUES[look[1]],look[2]
        widths[l]={}
        for i,k in ipairs(shown) do
            local c=d[k]
            local value=c.emblem and VALUE_X+Model.width(c.name,SIZE[style])
                or c.n and beside and Model.width(c.n,SIZE.display)+24+Model.width(c.note,SIZE.body)
                or c.n and math.max(Model.width(c.n,SIZE.display),Model.width(c.note,SIZE.body))
                or math.max(Model.width(c.word,SIZE[style]),Model.width(c.note,SIZE.body))
            widths[l][i]=math.max(value,Model.width(c.label,SIZE.hint))
        end
    end
    local level,xs,all=Model.flow(widths,View.ROOM,GAP,LEAST)
    local at={}
    for i,k in ipairs(shown) do at[k]=xs[i] end
    return LOOKS[level][1],at,all,LOOKS[level][2]
end
function View.new(o)
    local kit,keep=o.kit,o.keep
    local now,log=o.now or os.clock,o.log or function() end
    local self={}
    local open,back_at,armed_at=false,nil,0
    local shown=nil -- The result on the page.
    local anim=nil -- The open or close under way: {at, open}.
    local tries=0 -- Ticks the emblems were waited for.
    local told={}
    local P,hint_parts=Parts.new(kit,log,'results'),{}
    kit.warm_part(Parts.ASSET.hint)
    kit.add(View.GROUP,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function(b)
        local v={slots={},bars={},big={}}
        local function big(x,y,w,h,slot,wide,a)
            v.big[#v.big+1]={img=b.image(x,y,w,h,nil,THEME.clear),slot=slot,wide=wide,tint=a}
        end
        local function slice(x,y,w,h,tint) return {img=b.slice(x-OUT,y-OUT,w+2*OUT,h+2*OUT,MARGIN,tint)} end
        -- A line of text in the font sizes of styles, one shown at a time: set(text, the number of its size).
        local function fitted(x,y,styles,color)
            local list={}
            for i,style in ipairs(styles) do list[i]=b.text(x,y,'',style,color,MIDDLE) end
            return {set=function(s,level) for i,t in ipairs(list) do t.set(i==level and s or '') end end,
                move=function(nx,ny) for _,t in ipairs(list) do t.move(nx,ny) end end}
        end
        b.shade(0,0,3840,2160,DARK) -- Takes the mouse: no click reaches the game.
        -- The paintings are larger than the view: some have empty bands at their edges, at most 107 of 2160 at the top
        -- and the bottom (ArtBook_World_013) and 74 of 3840 at a side (044). A camp picture is 2:1, its band one pixel.
        big(-222,-125,4284,2410,'picture',false,0.7)
        big(-280,-20,4400,2200,'picture',true,0.7)
        -- SB's fade is dark at its lower end, with round corners there: they lie outside the view. Turned once it is dark
        -- at the left, up to 3400.
        v.fades={{img=b.image(365,-735,2440,3630,nil,THEME.clear)},{img=b.image(-300,1340,4440,890,nil,THEME.clear)}}
        v.fades[1].img.turn(90)
        big(CUT_X,CUT_Y,CUT,CUT,'portrait',nil,0.61)
        v.fades[3]={img=b.image(-300,1598,4440,632,nil,THEME.clear)}
        v.kicker=b.text(LEFT,KICKER_Y,'','hint',COLD,MIDDLE)
        v.title=fitted(LEFT-4,TITLE_Y,View.TITLES,THEME.text)
        v.name=fitted(LEFT,NAME_Y,View.NAMES,THEME.beta)
        v.badge={img=b.image(BADGE_X,BADGE_Y,BADGE,BADGE,nil,THEME.clear)}
        v.badge.img.turn(-8)
        b.image(LEFT,LINE_Y,WIDTH,2,nil,LINE)
        for k,more in pairs({tier=BIG,class=0}) do
            v[k]={label=b.text(LEFT,LABEL_Y,'','hint',COLD,MIDDLE),more=more/2,
                icon={img=b.image(LEFT,VALUE_Y-EMBLEM/2,EMBLEM+more,EMBLEM+more,nil,THEME.clear)},
                name=fitted(LEFT,VALUE_Y,View.VALUES,THEME.text)}
        end
        v.xp={label=b.text(LEFT,LABEL_Y,'','hint',COLD,MIDDLE),n=b.text(LEFT,VALUE_Y,'','display',THEME.beta,MIDDLE),
            word=fitted(LEFT,VALUE_Y,View.VALUES,THEME.beta),note=b.text(LEFT,VALUE_Y,'','body',THEME.grey,MIDDLE)}
        -- What the mission opened: one wide slot, or two beside each other.
        v.wide=slice(LEFT,SLOT_Y,WIDTH,SLOT_H,SLOT)
        for i=1,2 do
            local x=LEFT+(i-1)*(View.HALF+SLOT_GAP)
            local s={half=slice(x,SLOT_Y,View.HALF,SLOT_H,SLOT)}
            s.label=b.text(x,OPEN_Y,'','hint',COLD,MIDDLE)
            s.n=b.text(x+34,SLOT_Y+SLOT_H/2,'','item',THEME.dim,MIDDLE)
            s.icon={img=b.image(x+144,SLOT_Y+20,128,128,nil,THEME.clear)}
            s.tier={img=b.image(x+18,SLOT_Y+4,128+BIG-4,128+BIG-4,nil,THEME.clear)} -- A raised tier: no number before it.
            s.name=fitted(x+View.NAME_AT,SLOT_Y+SLOT_H/2,View.SLOTS,THEME.text)
            v.slots[i]=s
        end
        v.count=b.text(LEFT,COUNT_Y,'','hint',COLD,MIDDLE)
        for i=1,Pick.FINALE do v.bars[i]=b.image(LEFT+(i-1)*BAR_STEP,BAR_Y,BAR_W,BAR_H,nil,EMPTY) end
        v.act={frame=slice(LEFT,ACT_Y,ACT_W,ACT_H,THEME.white),
            label=b.text(LEFT+ACT_W/2,ACT_Y+ACT_H/2,'','item',INK,{X=0.5,Y=0.5}),
            low=b.zone(LEFT,ACT_Y,ACT_W,ACT_H),high=b.zone(LEFT,ACT_Y-UP,ACT_W,ACT_H)}
        v.hints=b.hints(HINT_X,HINT_Y,400,{{'enter',''}})
        return v
    end)
    -- An image's texture from the keep, set on change only: true once it has it.
    local function paint(a,p)
        if a.path==p then return true end
        if not keep.serves(p) then return false end
        local t=keep.get(p)
        if t and a.img.texture(t) then a.path,a.of=p,nil return true end
        if not told[p] then told[p]=true; log('results: no texture '..p) end
        return false
    end
    local function lit(a,p,tint) a.img.tint(p and paint(a,p) and (tint or THEME.white) or THEME.clear) end
    -- The emblems page d shows and their images, read one a call: true while one is still to be read.
    local function emblems(v,d)
        local wants={{v.tier.icon,d.tier.emblem,'missions'}}
        if d.class then wants[2]={v.class.icon,d.class.emblem,'results'} end
        for i,s in ipairs(d.slots) do if s.emblem then wants[#wants+1]={v.slots[i].tier,s.emblem,'missions'} end end
        for _,x in ipairs(wants) do
            local a,name=x[1],x[2]
            if a.of~=name then
                local t=o.emblem(name,x[3])
                if t~=nil then a.of,a.path,a.has=name,nil,t and a.img.texture(t)==true end
                return true
            end
        end
        return false
    end
    -- The large pictures: the one each slot wants, faded in once it is in memory.
    local slots={picture={},portrait={}}
    local function want(slot,p,wide) slots[slot]={path=p,wide=wide==true,alpha=0} end
    local function pictures(v)
        for name,s in pairs(slots) do
            if s.path and not s.missing and s.view~=v and now()>=(s.poll or 0) then
                s.poll=now()+View.POLL
                local t=o.load(s.path)
                if t==nil then
                    s.missing=true
                    log('results: not on this PC: '..s.path)
                elseif t then
                    for _,a in ipairs(v.big) do
                        if a.slot==name and (a.wide==nil or a.wide==s.wide) then a.img.texture(t) end
                    end
                    s.view,s.from=v,now()
                end
            end
            local alpha=s.view==v and math.min(1,(now()-s.from)/View.FADE) or 0
            if alpha~=s.alpha or s.drawn~=v then
                s.alpha,s.drawn=alpha,v
                for _,a in ipairs(v.big) do
                    if a.slot==name then
                        local on=alpha>0 and (a.wide==nil or a.wide==s.wide)
                        a.img.tint(on and {R=a.tint,G=a.tint,B=a.tint,A=alpha} or THEME.clear)
                    end
                end
            end
        end
    end
    local function draw()
        local v=open and kit.view(View.GROUP)
        if not v then return end
        local d=Model.view(shown,o)
        for _,f in ipairs(v.fades) do lit(f,Art.frame('fade'),DARK) end
        local size=style_for(d.title,View.TITLES,View.TITLE_ROOM)
        v.kicker.set(d.kicker); v.title.set(d.title,size)
        v.name.set(d.name,style_for(d.name,View.NAMES,WIDTH))
        lit(v.badge,Art.frame('clear'))
        v.badge.img.move(math.min(BADGE_X,LEFT+math.floor(Model.width(d.title,SIZE[View.TITLES[size]]))+60),BADGE_Y)
        local level,at,_,beside=View.columns(d)
        for _,k in ipairs({'tier','class'}) do
            local c,x=v[k],LEFT+(at[k] or 0)
            c.label.set(d[k] and d[k].label or ''); c.label.move(x,LABEL_Y)
            c.name.set(d[k] and d[k].name or '',level); c.name.move(x+VALUE_X,VALUE_Y)
            c.icon.img.move(x-c.more,VALUE_Y-EMBLEM/2-c.more)
            c.icon.img.tint(d[k] and c.icon.of==d[k].emblem and c.icon.has and THEME.white or THEME.clear)
        end
        local c,x=d.xp or {},LEFT+(at.xp or 0)
        v.xp.label.set(c.label or ''); v.xp.label.move(x,LABEL_Y)
        v.xp.n.set(c.n or ''); v.xp.n.move(x,VALUE_Y)
        v.xp.word.set(c.word or '',level); v.xp.word.move(x,VALUE_Y)
        v.xp.note.set(c.note or '')
        beside=beside and c.n~=nil
        v.xp.note.move(beside and x+Model.width(c.n,SIZE.display)+24 or x,beside and VALUE_Y+12 or NOTE_Y)
        local n=#d.slots
        lit(v.wide,n==1 and Art.frame('slot'),SLOT)
        for i,s in ipairs(v.slots) do
            local e=d.slots[i]
            lit(s.half,n==2 and Art.frame('slot'),SLOT)
            s.label.set(e and e.label or ''); s.n.set(e and e.n or '')
            local room=(n==2 and View.HALF or WIDTH)-View.NAME_AT-34
            s.name.set(e and e.name or '',e and style_for(e.name,View.SLOTS,room) or 1)
            local tier=e and e.emblem
            s.name.move(LEFT+(i-1)*(View.HALF+SLOT_GAP)+(tier and View.NAME_AT-110 or View.NAME_AT),SLOT_Y+SLOT_H/2)
            s.tier.img.tint(tier and s.tier.of==tier and s.tier.has and THEME.white or THEME.clear)
            lit(s.icon,e and e.icon)
        end
        local up=n==0 and UP or 0
        v.count.set(d.count); v.count.move(LEFT,COUNT_Y-up)
        for i,bar in ipairs(v.bars) do
            bar.move(LEFT+(i-1)*BAR_STEP,BAR_Y-up)
            bar.tint(i==d.fresh and THEME.beta or i<=d.clears and THEME.teal or EMPTY)
        end
        lit(v.act.frame,Art.frame('focus'))
        v.act.frame.img.move(LEFT-OUT,ACT_Y-up-OUT)
        v.act.label.set(d.next); v.act.label.move(LEFT+ACT_W/2,ACT_Y-up+ACT_H/2)
        -- Dark text only on the lit frame.
        v.act.label.color(v.act.frame.path and INK or THEME.white)
        P.sync(hint_parts,View.GROUP,{Parts.hint(HINT_X,HINT_Y,d.next,'Positive')},1)
        local game=kit.alive(hint_parts[1])
        v.hints[1].set(game and '' or d.next); v.hints.icons[1].show(not game)
        v.act.zone=n==0 and v.act.high or v.act.low
    end
    local function hide()
        anim=nil
        kit.show(View.GROUP,false)
        kit.fade(View.GROUP,1)
    end
    -- at_once: hidden now (sbo off, the view gone), else after the close's fade.
    local function close(why,at_once)
        if not open then return end
        open=false
        kit.drop(hint_parts[1]); hint_parts[1]=nil
        if at_once then hide() else anim={at=now(),open=false} end
        kit.sound('close')
        back_at=now()+View.BACK
        log('results: closed'..(why and ': '..why or ''))
    end
    -- Each frame while the page shows: its fade and the large pictures. True once it is gone.
    local looping=false
    local function frame()
        if anim then
            local p=math.min(1,(now()-anim.at)/(anim.open and View.OPEN or View.CLOSE))
            local e=1-(1-p)^2
            kit.fade(View.GROUP,anim.open and e or 1-e)
            if p>=1 then if anim.open then anim=nil else hide() end end
        end
        local v=(open or anim) and kit.view(View.GROUP)
        if v then pictures(v) end
        if not (open or anim) then looping=false return true end
        return false
    end
    function self.is_open() return open end
    -- The page of result r shown: true, or false and why: busy (an SBO screen is open) or off (the kit).
    function self.open(r)
        if open or o.busy() then return false,'busy' end
        if kit.off() or not kit.view(View.GROUP) then return false,'off' end
        open,shown,back_at,armed_at=true,r,nil,now()+View.ARM
        local d=Model.view(r,o)
        want('picture',d.picture and d.picture.path,d.picture and d.picture.wide)
        want('portrait',d.portrait)
        kit.fade(View.GROUP,0)
        anim={at=now(),open=true}
        kit.show(View.GROUP,true)
        kit.input(true,View.GROUP,true,true)
        kit.sound('open')
        draw()
        if not looping then looping=true o.loop(frame) end
        log(('results: open: mission %d at tier %d'):format(r.mission,r.tier))
        return true
    end
    function self.close() close() end
    -- sbo off: closed, the input back at once.
    function self.stop()
        close('stopped',true)
        if anim then hide() end
        back_at=nil
        kit.input(false,View.GROUP)
    end
    -- select (Enter, Space, pad A) and back (Esc, pad B, a right click) close it, click (a left click) on the button.
    function self.nav(word)
        if not open or now()<armed_at then return end
        if word=='click' then
            local v=kit.view(View.GROUP)
            if not (v and v.act.zone and v.act.zone.hovered()) then return end
        elseif word~='select' and word~='back' then return end
        kit.sound(word=='back' and 'back' or 'confirm')
        close()
    end
    -- The result she came home with: shown once nothing is in the way. The kit off: its line as a notice.
    local function arrive()
        local r=o.result()
        if not (r and r.home) then tries=0 return end
        if kit.off() then
            o.seen(r.run)
            if r.verdict=='ok' and not r.told then
                o.say(function(w)
                    local p=w.adam.page
                    return (r.host and p.mid.credited or p.server.done):format(r.mission,w.difficulty[r.tier],r.xp)
                end)
            end
            return
        end
        local v=o.may() and kit.view(View.GROUP)
        if not v then return end
        tries=tries+1
        if emblems(v,Model.view(r,o)) and tries<View.TRIES then return end
        if self.open(r) then o.seen(r.run) end
    end
    -- Every 250 ms: the input back once due; the page opened; while open the guards, one emblem, then the page drawn
    -- (the art the keep serves now, another language).
    function self.tick()
        if back_at and now()>=back_at then back_at=nil end
        -- Asked at each tick, as ui/kit/hub.lua does: with no player controller (a map change) the kit gives nothing
        -- back.
        if not (open or back_at) then kit.input(false,View.GROUP) end
        if not open then return arrive() end
        local v=kit.view(View.GROUP)
        if kit.off() or not v then return close('its view went',true) end
        if o.fighting() then return close('a fight') end
        if o.away() then return close('a cutscene or EVE down') end
        -- The host's join question (online/session/join.lua) took the input over this page, then gave it to the game.
        if not kit.holding() then kit.input(true,View.GROUP,true,true) end
        emblems(v,Model.view(shown,o))
        draw()
    end
    return self
end
return View
