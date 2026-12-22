-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/missions/view.lua: Adam's missions screen, model.lua drawn with ui/kit parts over the whole screen in
-- the look of SB's own pages. Kit group GROUP: the title, the six tiers with SBO's emblems, the 15 missions on the
-- left, the picture of the mission in focus with its boss in the middle, the squad and the buttons on the right, SB's
-- key hints below. SB's slot frames are drawn as boxes (b.slice): one a row, and one lit frame that moves to the focus.
-- A thin frame shows what the mouse is over. The frames and the small boss icons come from the keep (core/keep.lua, art.lua's paths), each set once a build. The
-- painting and the boss's cut-out are large: o.load asks for them off the game thread once the focus rested REST s,
-- they fade in once they are in memory, and the last ones fade out. The emblems are files (o.emblem), one a tick from
-- the first tick o.warm() allows, so opening the screen reads no file.
-- Open, the screen holds the game's input with the mouse cursor. The game is not paused. Select does nothing for ARM s
-- after the open (the Enter that opened it). The input comes back BACK s after a close. It closes on Back, in a fight,
-- in a cutscene or with EVE down, when its view goes (a map change), when a mission loads and on stop() (sbo off).
-- o: kit, model (model.lua's), words() (ui/text's table), keep (core/keep.lua), load(path) (the object, false while it
-- loads, nil when it is not on this PC), emblem(name) -> Texture2D, false (it cannot be read) or nil (not yet), warm() whether the emblems may be read,
-- loop(f) (f each frame until it returns true), log(line), now() in seconds, fighting(), away(), busy() (another SBO
-- screen is open), say(f) (a notice: f(words) its text), back() or nil (run after a close by Back only).
local Pick=require('story.adam.missions.pick')
local Art=require('story.adam.ui.missions.art')
local Parts=require('ui.kit.parts')
local THEME=require('ui.kit.kit').THEME
local View={GROUP='adam_missions',ARM=0.3,BACK=0.15,OPEN=0.25,CLOSE=0.18,REST=0.15,FADE=0.25,POLL=0.05,
    HOVER=0.1}
-- Layout units (3840 x 2160). A slot frame's texture is drawn OUT units beyond its slot on each side, with MARGIN of
-- the texture kept unstretched (SB's own slots).
local OUT,MARGIN=62,0.3
local LEFT,RIGHT=160,3680
local LIST_Y,ROW_W,STEP=492,930,94
local ROW_H=STEP-12
local CARD_X,CARD_Y,CARD_W,CARD_H=1180,492,1584,891 -- 16:9, as SB's paintings. A camp picture is 2:1.
local BOSS=943 -- The cut-out's square, its bottom on the card's.
local FACTS={CARD_X+60,CARD_X+540,CARD_X+960} -- The columns under the card: boss, tier and reward.
local BACK=0.05 -- How much of the picture shows behind the page.
local SIDE_X,SIDE_W=2850,830
local SLOT_Y,SLOT_H,SLOT_STEP=556,132,152
local ACT_Y,ACT_H,ACT_STEP=1310,118,144
local TIER_X,TIER_Y,TIER_STEP=1070,262,340 -- The first tier's middle.
local HINT_X,HINT_Y,HINT_STEP=2560,1990,370
local GRID=200
local DARK={R=0.0012,G=0.0018,B=0.0033,A=1}
local INK={R=0.0037,G=0.0048,B=0.007,A=1} -- Text on the lit frame.
local function white(a) return {R=1,G=1,B=1,A=a} end
local LINE,SLOT,FAINT=white(0.18),white(0.55),white(0.32)
local COLD={R=0.21,G=0.29,B=0.42,A=1} -- The small headings.
local GRID_TINT={R=0.27,G=0.55,B=1,A=0.035}
View.MAX_ACTS=3 -- Join, Resume and Give up.
local HINTS={{'Positive'},{'UI_LeftShoulder','UI_RightShoulder'},{'Negative'}}
function View.new(o)
    local kit,model,keep=o.kit,o.model,o.keep
    local now,log=o.now or os.clock,o.log or function() end
    local self={}
    local open,back_at,armed_at,said=false,nil,0,''
    local anim=nil -- The open or close under way: {at, open}.
    local told={}
    local P,hint_parts=Parts.new(kit,log,'missions'),{}
    kit.warm_part(Parts.ASSET.hint)
    kit.add(View.GROUP,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function(b)
        local v={tiers={},rows={},squad={},acts={},art={},big={},emblem={}}
        -- An image whose texture the keep gives: draw() sets it (on once it has it).
        local function art(img,key)
            local a={img=img,key=key}
            v.art[#v.art+1]=a
            return a
        end
        local function slice(x,y,w,h,key,tint)
            return art(b.slice(x-OUT,y-OUT,w+2*OUT,h+2*OUT,MARGIN,tint),key)
        end
        local function big(x,y,w,h,slot,wide,a)
            local img=b.image(x,y,w,h,nil,THEME.clear)
            v.big[#v.big+1]={img=img,slot=slot,wide=wide,tint=a}
        end
        b.shade(0,0,3840,2160,DARK) -- Takes the mouse: no click reaches the game.
        big(0,0,3840,2160,'picture',false,BACK)
        big(-240,0,4320,2160,'picture',true,BACK)
        for x=GRID,3840-GRID,GRID do b.image(x,0,2,2160,nil,GRID_TINT) end
        for y=GRID,2160-GRID,GRID do b.image(0,y,3840,2,nil,GRID_TINT) end
        v.dots=art(b.image(1920-190,56,379,48,nil,THEME.clear),'dots')
        v.title=b.text(1920,92,'','display',THEME.text,{X=0.5,Y=0})
        v.count=b.text(RIGHT,120,'','name',THEME.grey,{X=1,Y=0})
        for _,y in ipairs({232,446,1950}) do b.image(LEFT,y,RIGHT-LEFT,2,nil,LINE) end
        for t=1,6 do
            local x=TIER_X+(t-1)*TIER_STEP
            v.tiers[t]={emblem=b.image(x-56,TIER_Y,112,112,nil,THEME.clear),name=b.text(x,TIER_Y+114,'','hint',THEME.dim,
                {X=0.5,Y=0}),zone=b.zone(x-TIER_STEP/2,TIER_Y-16,TIER_STEP,184)}
        end
        -- The card.
        big(CARD_X,CARD_Y,CARD_W,CARD_H,'picture',false,1)
        big(CARD_X,CARD_Y,CARD_W,CARD_W/2,'picture',true,1)
        v.fades={}
        for i,f in ipairs({{CARD_Y+300,CARD_H-300},{CARD_Y+560,CARD_H-560}}) do
            v.fades[i]=art(b.image(CARD_X,f[1],CARD_W,f[2],nil,THEME.clear),'fade')
            if i==1 then big(CARD_X+CARD_W-BOSS+60,CARD_Y+CARD_H-BOSS,BOSS,BOSS,'portrait',nil,1) end
        end
        for _,l in ipairs({{0,0,CARD_W,2},{0,CARD_H-2,CARD_W,2},{0,0,2,CARD_H},{CARD_W-2,0,2,CARD_H}}) do
            b.image(CARD_X+l[1],CARD_Y+l[2],l[3],l[4],nil,LINE)
        end
        local x=CARD_X+60
        v.kicker=b.text(x,CARD_Y+CARD_H-196,'','status',THEME.beta)
        v.name=b.text(x-4,CARD_Y+CARD_H-158,'','display',THEME.white)
        v.text=b.text(x,1420,'','body',THEME.grey,nil,{wrap=CARD_W-120})
        b.image(x,1586,CARD_W-120,2,nil,LINE)
        v.boss={label=b.text(x,1612,'','status',COLD),icon=b.image(x,1664,112,112,nil,THEME.clear),
            name=b.text(x+136,1720,'','name',THEME.text,{X=0,Y=0.5})}
        v.tier={label=b.text(x+480,1612,'','status',COLD),icon=b.image(x+480,1664,112,112,nil,THEME.clear),
            name=b.text(x+616,1720,'','name',THEME.text,{X=0,Y=0.5})}
        v.reward={label=b.text(x+900,1612,'','status',COLD),name=b.text(x+900,1664,'','name',THEME.text),
            note=b.text(x+900,1726,'','status',THEME.grey)}
        v.clear=art(b.image(CARD_X+36,CARD_Y+36,230,230,nil,THEME.clear),'clear')
        v.clear.img.turn(-8)
        -- The list. Every row's frame first, then the lit one, then the words over them.
        for i=1,Pick.COUNT do v.rows[i]={frame=slice(LEFT,LIST_Y+(i-1)*STEP,ROW_W,ROW_H,'slot',SLOT)} end
        v.lit=slice(LEFT,LIST_Y,ROW_W,ROW_H,'focus',THEME.white)
        for i=1,Pick.COUNT do
            local r,y=v.rows[i],LIST_Y+(i-1)*STEP
            local mid=y+ROW_H/2
            r.n=b.text(LEFT+26,mid,('%02d'):format(i),'name',THEME.dim,{X=0,Y=0.5})
            r.icon=b.image(LEFT+104,mid-34,68,68,nil,THEME.clear)
            r.name=b.text(LEFT+196,mid,'','hint',THEME.text,{X=0,Y=0.5})
            r.value=b.text(LEFT+ROW_W-26,mid,'','head',THEME.grey,{X=1,Y=0.5})
            r.done=art(b.image(LEFT+ROW_W-78,mid-26,52,52,nil,THEME.clear),'done')
            r.lock=art(b.image(LEFT+ROW_W-72,mid-22,44,44,nil,THEME.clear),'lock')
            r.zone=b.zone(LEFT,y,ROW_W,ROW_H)
        end
        v.over_row=slice(LEFT,LIST_Y,ROW_W,ROW_H,'line',THEME.white)
        -- The squad and the buttons.
        v.squad_label=b.text(SIDE_X,484,'','status',COLD)
        v.squad_count=b.text(SIDE_X+SIDE_W,480,'','hint',THEME.grey,{X=1,Y=0})
        for i=1,4 do
            local y=SLOT_Y+(i-1)*SLOT_STEP
            slice(SIDE_X,y,SIDE_W,SLOT_H,'slot',i==1 and SLOT or FAINT)
            v.squad[i]={icon=b.image(SIDE_X+30,y+20,92,92,nil,THEME.clear),
                name=b.text(SIDE_X+150,y+20,'','name',THEME.text),line=b.text(SIDE_X+150,y+76,'','head',THEME.grey),
                free=b.text(SIDE_X+150,y+SLOT_H/2,'','name',THEME.dim,{X=0,Y=0.5})}
        end
        v.squad_note=b.text(SIDE_X,SLOT_Y+4*SLOT_STEP+4,'','head',THEME.grey,nil,{wrap=SIDE_W})
        for i=1,View.MAX_ACTS do v.acts[i]={frame=slice(SIDE_X,ACT_Y+(i-1)*ACT_STEP,SIDE_W,ACT_H,'slot',SLOT)} end
        v.act_lit=slice(SIDE_X,ACT_Y,SIDE_W,ACT_H,'focus',THEME.white)
        for i=1,View.MAX_ACTS do
            local y=ACT_Y+(i-1)*ACT_STEP
            v.acts[i].label=b.text(SIDE_X+SIDE_W/2,y+ACT_H/2,'','item',THEME.text,{X=0.5,Y=0.5})
            v.acts[i].zone=b.zone(SIDE_X,y,SIDE_W,ACT_H)
        end
        v.over_act=slice(SIDE_X,ACT_Y,SIDE_W,ACT_H,'line',THEME.white)
        v.said=b.text(SIDE_X,ACT_Y+View.MAX_ACTS*ACT_STEP+16,'','status',THEME.warn,nil,{wrap=SIDE_W})
        v.foot=b.text(LEFT,2000,'','status',THEME.dim,nil,{wrap=HINT_X-LEFT-80})
        v.hints=b.hints(HINT_X,HINT_Y,HINT_STEP,{{'enter',''},{'arrows',''},{'escape',''}})
        return v
    end)
    -- An image's texture from the keep, once a build: true once it has it.
    local function paint(a,p)
        if a.path==p then return true end
        if not keep.serves(p) then return false end
        local t=keep.get(p)
        if t and a.img.texture(t) then a.path=p return true end
        if not told[p] then told[p]=true; log('missions: no texture '..p) end
        return false
    end
    -- The large pictures: what each slot (picture, portrait) wants and has. A slot's images fade out when it wants
    -- another one, then in once that one is in memory.
    local slots={picture={},portrait={}}
    local function want(slot,p,wide)
        local s=slots[slot]
        if s.path==p then return end
        s.path,s.wide,s.at,s.asked,s.from=p,wide,now(),false,nil
    end
    -- One step of the large pictures; v the group's view.
    local function pictures(v)
        for name,s in pairs(slots) do
            local alpha
            if s.path and s.shown==s.path and s.view==v then
                s.from=s.from or now()
                alpha=math.min(1,(now()-s.from)/View.FADE)
            else
                alpha=math.max(0,(s.alpha or 0)-(now()-(s.last or now()))/View.FADE*2)
                local due=s.path and now()-s.at>=View.REST and now()>=(s.poll or 0)
                if due and s.missing~=s.path then
                    s.poll=now()+View.POLL
                    local t=o.load(s.path)
                    if t==nil then
                        s.missing=s.path
                        log('missions: not on this PC: '..s.path)
                    elseif t and alpha<=0 then
                        for _,a in ipairs(v.big) do
                            if a.slot==name and (a.wide==nil or a.wide==(s.wide==true)) then a.img.texture(t) end
                        end
                        s.shown,s.view,s.kind,s.from=s.path,v,s.wide==true,now()
                    end
                end
            end
            s.last=now()
            if alpha~=s.alpha or s.drawn~=v then
                s.alpha,s.drawn=alpha,v
                for _,a in ipairs(v.big) do
                    if a.slot==name then
                        local on=s.view==v and (a.wide==nil or a.wide==s.kind)
                        local dim=s.dim and 0.28 or 1
                        local c=a.tint*dim
                        a.img.tint(on and alpha>0 and {R=c,G=c,B=c,A=alpha} or THEME.clear)
                    end
                end
            end
        end
    end
    -- SBO's emblems, one a call, into this build's images: they hold the textures.
    local function warm(v)
        for i,name in ipairs(Art.EMBLEMS) do
            if v.emblem[name]==nil then
                local t=o.emblem(name)
                local img=v.tiers[i] and v.tiers[i].emblem or v.squad[1].icon
                if t~=nil then v.emblem[name]=t and img.texture(t) and t or false end
                return
            end
        end
    end
    -- An image of art() shown in a tint, or clear: also while it has no texture yet.
    local function lit(a,on,tint) a.img.tint(on and a.on and (tint or THEME.white) or THEME.clear) end
    local function draw()
        local v=open and kit.view(View.GROUP)
        if not v then return end
        local w=o.words()
        local s=w.adam.screen
        local d=model.view()
        for _,a in ipairs(v.art) do a.on=paint(a,Art.frame(a.key)) end
        v.title.set(d.title); v.foot.set(s.foot); v.said.set(d.none or said)
        lit(v.dots,true,THEME.beta)
        local labels,specs={s.keys.select,s.keys.tier,s.keys.back},{}
        for i,label in ipairs(labels) do
            specs[i]=Parts.hint(HINT_X+(i-1)*HINT_STEP,HINT_Y,label,HINTS[i][1],HINTS[i][2])
        end
        P.sync(hint_parts,View.GROUP,specs,#HINTS)
        for i,label in ipairs(labels) do
            local game=kit.alive(hint_parts[i])
            v.hints[i].set(game and '' or label)
            v.hints.icons[i].show(not game and i~=2) -- The kit has no picture of the tier keys.
        end
        v.count.set(d.count or '')
        for t,x in ipairs(v.tiers) do
            local tier=d.tiers and d.tiers[t]
            x.name.set(tier and tier.name or '')
            local on=tier and tier.state
            x.name.color(on=='on' and THEME.white or on=='open' and THEME.grey or THEME.dim)
            x.emblem.tint(v.emblem[Art.EMBLEMS[t]] and tier and white(on=='on' and 1 or on=='open' and 0.55 or 0.2)
                or THEME.clear)
        end
        for i,r in ipairs(v.rows) do
            local row=d.rows and d.rows[i]
            local on=row~=nil and d.col=='list' and d.row==i
            local picked=row~=nil and d.col=='act' and d.row==i
            local off=row and row.state=='locked'
            r.frame.img.show(row~=nil); r.n.show(row~=nil)
            r.name.set(row and row.name or ''); r.value.set(row and row.value or '')
            r.frame.img.tint(picked and THEME.white or SLOT)
            r.n.color(on and INK or THEME.dim)
            r.name.color(on and INK or off and THEME.dim or picked and THEME.white or THEME.text)
            r.value.color(on and INK or THEME.grey)
            r.icon_of=r.icon_of or {img=r.icon}
            local drawn=row and paint(r.icon_of,row.boss and Art.icon(i) or Art.frame('mission'))
            r.icon.tint(drawn and (on and not row.boss and INK or white(off and 0.25 or row.boss and 1 or 0.7)) or THEME.clear)
            lit(r.done,row and row.state=='done',on and INK or THEME.white)
            lit(r.lock,off,on and INK or white(0.35))
        end
        if not v.over_row.clear then v.over_row.clear=true; lit(v.over_row,false); lit(v.over_act,false) end
        lit(v.lit,d.rows~=nil and d.col=='list')
        if d.row then v.lit.img.move(LEFT-OUT,LIST_Y+(d.row-1)*STEP-OUT) end
        local c=d.card
        for _,f in ipairs(v.fades) do lit(f,c~=nil,DARK) end
        v.kicker.set(c and c.kicker or ''); v.name.set(c and c.name or ''); v.text.set(c and c.text or '')
        v.text.color(c and c.state=='locked' and THEME.warn or THEME.grey)
        v.boss.label.set(c and c.boss and s.boss or ''); v.boss.name.set(c and c.boss or '')
        v.boss.icon_of=v.boss.icon_of or {img=v.boss.icon}
        v.boss.icon.tint(c and c.boss and Art.icon(c.i) and paint(v.boss.icon_of,Art.icon(c.i)) and THEME.white
            or THEME.clear)
        -- Without a boss the tier and the reward take the columns from the left.
        local first=c and c.boss and 2 or 1
        v.tier.label.move(FACTS[first],1612); v.tier.icon.move(FACTS[first],1664); v.tier.name.move(FACTS[first]+136,1720)
        v.reward.label.move(FACTS[first+1],1612); v.reward.name.move(FACTS[first+1],1664)
        v.reward.note.move(FACTS[first+1],1726)
        v.tier.label.set(c and s.tier or ''); v.tier.name.set(c and c.tier or '')
        local e=c and v.emblem[Art.EMBLEMS[d.tier]]
        if e and v.tier.of~=e then v.tier.of=v.tier.icon.texture(e) and e or nil end
        v.tier.icon.tint(e and v.tier.of==e and THEME.white or THEME.clear)
        v.reward.label.set(c and s.reward or ''); v.reward.name.set(c and c.reward or ''); v.reward.note.set(c and c.note or '')
        lit(v.clear,c~=nil and c.state=='done')
        v.squad_label.set(s.squad)
        v.squad_count.set(d.squad and '1 / '..#v.squad or '')
        v.squad_note.set(d.squad and w.adam.talk.squad_off or '')
        for i,m in ipairs(v.squad) do
            local who=d.squad and d.squad[i]
            local here=who and who.here
            m.name.set(here and who.name or ''); m.line.set(here and who.line or '')
            m.free.set(who and not here and who.name or '')
            m.icon.tint(here and v.emblem.squad and THEME.white or THEME.clear)
        end
        local lit_act=nil
        for i,a in ipairs(v.acts) do
            local act=d.acts and d.acts[i]
            a.frame.img.show(act~=nil)
            a.label.set(act and act.label or '')
            a.shown=act~=nil
            if act and act.focus then lit_act=i end
            a.label.color(act and (act.focus and INK or act.off and THEME.dim) or THEME.text)
        end
        lit(v.act_lit,lit_act~=nil)
        if lit_act then v.act_lit.img.move(SIDE_X-OUT,ACT_Y+(lit_act-1)*ACT_STEP-OUT) end
        local picture=c and c.picture and Art.picture(c.picture)
        local dim=c~=nil and c.state=='locked'
        want('picture',picture and picture.path or nil,picture and picture.wide)
        want('portrait',c and c.portrait and Art.portrait(c.portrait) or nil)
        if slots.picture.dim~=dim then slots.picture.dim,slots.picture.drawn=dim,nil end
    end
    -- What the mouse is over: 'row', 'act' or 'tier' and its number, nil for nothing.
    local function under()
        local v=kit.view(View.GROUP)
        if not v then return nil end
        for what,list in pairs({row=v.rows,act=v.acts,tier=v.tiers}) do
            for i,x in ipairs(list) do if x.zone.hovered() then return what,i end end
        end
    end
    -- The thin frame over the mission or button the mouse is on: every HOVER s, once the mouse moved.
    local hover_at,mouse_x,mouse_y=0,nil,nil
    local function hover(v)
        if now()<hover_at then return end
        hover_at=now()+View.HOVER
        local x,y=kit.pointer()
        if x==mouse_x and y==mouse_y then return end
        mouse_x,mouse_y=x,y
        local what,i=under()
        lit(v.over_row,what=='row'); lit(v.over_act,what=='act' and v.acts[i].shown)
        if what=='row' then v.over_row.img.move(LEFT-OUT,LIST_Y+(i-1)*STEP-OUT) end
        if what=='act' then v.over_act.img.move(SIDE_X-OUT,ACT_Y+(i-1)*ACT_STEP-OUT) end
    end
    local function hide()
        anim=nil
        kit.show(View.GROUP,false)
        kit.fade(View.GROUP,1)
    end
    -- at_once: hidden now (sbo off, the view gone), else after the close's fade.
    local function close(why,at_once)
        if not open then return end
        open,said=false,''
        for i in ipairs(HINTS) do kit.drop(hint_parts[i]); hint_parts[i]=nil end
        if at_once then hide() else anim={at=now(),open=false} end
        kit.sound('close')
        back_at=now()+View.BACK
        log('missions: closed'..(why and ': '..why or ''))
    end
    -- Each frame while the screen shows: its fade and the large pictures. True once it is gone.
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
        if v and open then hover(v) end
        if not (open or anim) then looping=false return true end
        return false
    end
    function self.is_open() return open end
    -- True, or false and why: busy (another SBO screen) or off (the kit).
    function self.open()
        if open then return true end
        if o.busy() then return false,'busy' end
        if kit.off() or not kit.view(View.GROUP) then return false,'off' end
        model.open()
        open,said,back_at,armed_at,mouse_x=true,'',nil,now()+View.ARM,nil
        kit.fade(View.GROUP,0)
        anim={at=now(),open=true}
        kit.show(View.GROUP,true)
        kit.input(true,View.GROUP,true,true)
        kit.sound('open')
        draw()
        if not looping then looping=true o.loop(frame) end
        log('missions: open')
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
    -- up, down, left, right, tab_left, tab_right (LB and RB, Q and E: the tier), select (Enter, Space, pad A), back
    -- (Esc, pad B) or click (a left click: what is under the mouse takes the focus, a button is then selected).
    function self.nav(word)
        if not open then return end
        if word=='back' then
            kit.sound('back')
            close()
            if o.back then o.back() end
            return
        end
        local ok,why,done=true,nil,nil
        if word=='up' or word=='down' or word=='left' or word=='right' then
            model.move(word)
            said=''
            kit.sound('move')
        elseif word=='tab_left' or word=='tab_right' then
            ok,why=model.step(word=='tab_left' and -1 or 1)
            said=why or ''
            kit.sound(ok and 'tab' or 'refuse')
        elseif word=='select' or word=='click' then
            if now()<armed_at then return end
            local what,i
            if word=='click' then
                what,i=under()
                if not what then return end
                if what=='act' and not kit.view(View.GROUP).acts[i].shown then return end
                ok,why=model.point(what,i)
            end
            if word=='select' or what=='act' then ok,why,done=model.select() end
            said=why or ''
            kit.sound(ok==false and 'refuse' or what=='row' and 'move' or 'confirm')
        else return end
        if done then
            close('a mission was asked for')
            if why then o.say(function() return why end) end
            return
        end
        draw()
    end
    -- Every 250 ms: the input back once due; one emblem read; while open, the guards, then the screen drawn (a run or
    -- an invite that came, the art the keep serves now).
    function self.tick()
        if back_at and now()>=back_at then back_at=nil end
        -- Asked at each tick, as ui/kit/hub.lua does: with no player controller (a map change) the kit gives nothing
        -- back.
        if not (open or back_at) then kit.input(false,View.GROUP) end
        local v=kit.view(View.GROUP)
        if v and o.warm() then warm(v) end
        if not open then return end
        if kit.off() or not v then return close('its view went',true) end
        if o.fighting() then close('a fight') return o.say(function(w) return w.adam.screen.why_fight end) end
        if o.away() then close('a cutscene or EVE down') return o.say(function(w) return w.adam.screen.why_away end) end
        -- The host's join question (online/session/join.lua) took the input over this screen, then gave it to the game.
        if not kit.holding() then kit.input(true,View.GROUP,true,true) end
        draw()
    end
    return self
end
return View
