-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/view.lua: the class tree screen (export class_tree_screen), model.lua drawn with ui/kit parts
-- in the look of SB's skill page (the pause menu's WB_Skill_Master; the study of 15 Dec 2026): one round tree in SB's
-- ring (layout.lua), SB's own art (icons.lua). Kit group GROUP holds the background, the ring (its dark sphere, its rim
-- and its glow), the focus wedge behind the focused skill's branch (SB's sector, turned to the branch), the middle
-- (SB's frame_center with the class's emblem, a picture of the mod folder, and the class's name), the XP where SB shows
-- its SP, the panel of the focused node top left where SB describes the focused skill (its skill, the node as `Tier 2:
-- healing`, its value and what it does, the answer of the last Select when it is not the note) and the key hints at
-- SB's place, bottom right: SB's hint parts (ui/kit/parts.lua), which show the glyphs of the last device, as
-- ui/kit/guide.lua's; the kit's keys only where no part is alive. One kit group a number of skills a class can have
-- (GRID..n: 2 or 3) holds the nodes and lines of a tree of that many branches; the one of the class's count shows.
-- A node: SB's frame, the skill's icon, its steps beside it (layout.lua's Layout.label; a tier's or a variant's words
-- only in the panel) and a zone that takes the mouse (b.row, 76 units high across the node's middle). Every line any skill of the
-- branch can need is built; those of the class show, lit (SB's white-blue) once the outer node has a step.
-- Textures come from the keep only (core/keep.lua: wiring.lua wants icons.lua's paths when the module is made), set
-- once each time a node's look changes. Before the keep serves one, a frame is flat colour and an icon hidden. A
-- refused texture is said once a path. The emblem comes from o.emblem(class) (wiring.lua's import of the picture), set
-- once a class; without it the middle shows SB's frame alone.
-- Open, the screen holds the game's input with the mouse cursor. The game is not paused. Select does nothing for
-- Model.ARM s after the open (the Enter that opened it). The input comes back BACK s after a close. It closes on Back,
-- in a fight, in a cutscene or with EVE down, with no class, when its view goes (a map change) and on stop() (sbo off).
-- o: kit, model (model.lua's), words() (ui/text's table), keep (core/keep.lua), log(line), now() in seconds,
-- fighting(), away(), busy() (another SBO screen is open), say(f) (a notice: f(words) its text), back() or nil (run
-- after a close by Back only: wiring.lua goes back to the menu that opened the screen), skill_icon(id) -> Texture2D
-- or nil (SBO's drawn icon of a skill), emblem(class) -> Texture2D or
-- nil (nil: none).
local Skills=require('fight.classes.burst.skills')
local Classes=require('fight.classes.classes')
local Layout=require('fight.classes.ui.tree.layout')
local Icons=require('fight.classes.ui.tree.icons')
local Parts=require('ui.kit.parts')
local THEME=require('ui.kit.kit').THEME
local View={GROUP='class_tree',GRID='class_tree_grid',BACK=0.15,HOVER=0.1}
-- The open and the close, as SB's Skills page moves (STUDY_sb_skills_screen_2026-12-15.md, his recording): the screen
-- fades in from the dark in OPEN s while the ring settles from SPIN degrees; the close fades it out in CLOSE s.
View.OPEN,View.CLOSE,View.SPIN=0.3,0.2,12
View.COUNTS={} -- The numbers of skills a class can have, ascending: one grid each.
do
    local seen={}
    for class in pairs(Skills.OF) do
        local n=#Skills.list(class)
        if n>0 and not seen[n] then seen[n]=true; View.COUNTS[#View.COUNTS+1]=n end
    end
    table.sort(View.COUNTS)
end
View.MAX=View.COUNTS[#View.COUNTS] or 0 -- The most skills a class has.
local CX,CY,RING,MID=Layout.CX,Layout.CY,Layout.RING,Layout.MIDDLE
-- The focused node's words where SB's skill page describes its focused skill: top left, left of the ring.
local PANEL_X,PANEL_Y,WRAP=150,300,840
local ICON,LINE=96,4
-- SB's hint bar's row (WB_Common_Indicator, bottom right, its last hint ending about 3670 in a 3840 capture).
local HINT_X,HINT_Y,HINT_STEP=2560,1990,370
local EMBLEM=200 -- The class's emblem inside SB's frame_center.
-- The neighbour classes' rings, as SB shows its neighbour trees: smaller, dim, cut by the screen's edge, left (the class
-- before in classes.lua's LIST) and right (the one after), each with its emblem and name at the visible edge.
local SIDE_RING,SIDE_DX,SIDE_EMBLEM,SIDE_X=1500,2350,150,190
local DIM={R=1,G=1,B=1,A=0.22}
local DIM_EMBLEM={R=1,G=1,B=1,A=0.35}
-- The class before (side -1) or after (side 1) class in LIST, round the list.
function View.neighbour(class,side)
    local list=Classes.LIST
    for i,c in ipairs(list) do
        if c.id==class then return list[(i-1+side)%#list+1].id end
    end
end
-- The key hints' resource actions in SB's hint widget (as ui/kit/guide.lua's): move, buy, close.
local HINT_ACTIONS={{'UI_DPad_Up','UI_DPad_Down'},{'Positive'},{'Negative'}}
-- A node's look by state: its frame (a FRAME key of icons.lua) and its icon's tint.
local LOOK={closed={'closed','dim'},open={'get','white'},buy={'normal','white'},full={'get','teal'},
    locked={'locked','dim'},variant_off={'normal','white'},variant_on={'get','teal'},variant_buy={'normal','white'}}
-- Every pair of rows that a line may join in branch c of a tree of n: those of each such class's skill there, open.
local function pairs_of(c,n)
    local out,seen={},{}
    for class in pairs(Skills.OF) do
        local id=#Skills.list(class)==n and Skills.list(class)[c]
        if id then
            for _,l in ipairs(Layout.lines({{rows=Layout.rows(id,true)}})) do
                local key=l.from..'-'..l.to
                if not seen[key] then seen[key]=true; out[#out+1]={l.from,l.to} end
            end
        end
    end
    table.sort(out,function(a,b) return a[1]<b[1] or a[1]==b[1] and a[2]<b[2] end)
    return out
end
function View.new(o)
    local kit,model,keep=o.kit,o.model,o.keep
    local now,log=o.now or os.clock,o.log or function() end
    local self={}
    local open,back_at,hover_at,last_hover,said=false,nil,0,nil,''
    local told,keep_told={},false
    local P,hint_parts=Parts.new(kit,log,'class tree'),{} -- SB's key hints, by slot.
    kit.warm_part(Parts.ASSET.hint)
    local function words() return o.words() end
    kit.add(View.GROUP,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function(b)
        local v={}
        v.back=b.image(0,0,3840,2160,nil,THEME.panel)
        v.sides={}
        for i,side in ipairs({-1,1}) do
            local sx=CX+side*SIDE_DX-SIDE_RING/2
            local ex=side<0 and SIDE_X or 3840-SIDE_X
            v.sides[i]={side=side,sphere=b.image(sx,CY-SIDE_RING/2,SIDE_RING,SIDE_RING,nil,THEME.clear),
                ring=b.image(sx,CY-SIDE_RING/2,SIDE_RING,SIDE_RING,nil,THEME.clear),
                emblem=b.image(ex-SIDE_EMBLEM/2,CY-SIDE_EMBLEM/2-30,SIDE_EMBLEM,SIDE_EMBLEM,nil,DIM_EMBLEM),
                name=b.text(ex,CY+80,'','status',THEME.dim,{X=0.5,Y=0.5})}
        end
        local x0,y0=CX-RING/2,CY-RING/2
        v.sphere=b.image(x0,y0,RING,RING,nil,THEME.clear)
        v.wedge=b.image(x0,y0,RING,RING,nil,THEME.clear,{X=0.5,Y=0.5})
        v.ring=b.image(x0,y0,RING,RING,nil,THEME.clear)
        v.glow=b.image(x0,y0,RING,RING,nil,THEME.clear)
        v.middle=b.image(CX-MID/2,CY-MID/2,MID,MID,nil,THEME.panel)
        v.emblem=b.image(CX-EMBLEM/2,CY-EMBLEM/2-30,EMBLEM,EMBLEM,nil,THEME.white)
        v.name=b.text(CX,CY+70,'','item',THEME.white,{X=0.5,Y=0.5})
        v.xp=b.text(3700,120,'','title',THEME.warn,{X=1,Y=0})
        v.title=b.text(PANEL_X,PANEL_Y,'','title',THEME.white)
        v.line=b.text(PANEL_X,PANEL_Y+90,'','item',THEME.warn)
        v.value=b.text(PANEL_X,PANEL_Y+160,'','item',THEME.beta)
        v.note=b.text(PANEL_X,PANEL_Y+250,'','body',THEME.grey,nil,{wrap=WRAP})
        v.said=b.text(PANEL_X,PANEL_Y+640,'','status',THEME.warn,nil,{wrap=WRAP})
        v.hints=b.hints(HINT_X,HINT_Y,HINT_STEP,{{'arrows',''},{'enter',''},{'escape',''}})
        return v
    end)
    -- One grid a number of skills: built once, the one of the class's count shown.
    for _,n in ipairs(View.COUNTS) do
        kit.add(View.GRID..n,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function(b)
            local v={lines={},nodes={}}
            local half,inset=Layout.NODE/2,(Layout.NODE-ICON)/2
            for c=1,n do
                v.lines[c]={}
                for _,p in ipairs(pairs_of(c,n)) do
                    local x,y=Layout.at(c,p[1],n)
                    local x2,y2=Layout.at(c,p[2],n)
                    local img=b.image(x,y-LINE/2,math.sqrt((x2-x)^2+(y2-y)^2),LINE,nil,THEME.rail,{X=0,Y=0.5})
                    img.turn(math.deg(math.atan(y2-y,x2-x)))
                    v.lines[c][p[1]..'-'..p[2]]=img
                end
            end
            for c=1,n do
                v.nodes[c]={}
                for r=0,Layout.ROWS-1 do
                    local x,y=Layout.at(c,r,n)
                    local lx,ly,ax=Layout.label(c,r,n)
                    v.nodes[c][r]={frame=b.image(x-half,y-half,Layout.NODE,Layout.NODE,nil,THEME.panel),
                        icon=b.image(x-half+inset,y-half+inset,ICON,ICON,nil,THEME.white),
                        count=b.text(lx,ly,'','num',THEME.text,{X=ax,Y=0.5}),
                        zone=b.row(x-half,y-38,Layout.NODE,0)}
                end
            end
            return v
        end)
    end
    -- The keep's object for a path, nil while it does not serve it. The keep off: said once.
    local function served(p)
        if not keep.wanted(p) then
            if not keep_told then keep_told=true; log('class tree: the keep does not hold its art: flat colours') end
            return nil
        end
        return keep.serves(p) and keep.get(p) or nil
    end
    -- An image's texture once path p is served and differs from the one it has. True once it has p.
    local function paint(img,p)
        if img.path==p then return true end
        local t=served(p)
        if not t then return false end
        if img.view.texture(t) then img.path=p; return true end
        if not told[p] then told[p]=true; log('class tree: texture refused: '..p) end
        return false
    end
    -- The images' texture states, kept beside their views (the kit's texture() skips nothing).
    local looks=setmetatable({},{__mode='k'}) -- A map change's new views start bare.
    local function look(view)
        local l=looks[view]
        if not l then l={view=view}; looks[view]=l end
        return l
    end
    -- The grid of n branches shown, every other one hidden (n nil: none).
    local grid_n=nil
    local function show_grid(n)
        if n==grid_n then return end
        for _,k in ipairs(View.COUNTS) do kit.show(View.GRID..k,k==n) end
        grid_n=n
    end
    -- An image of the group with SB's texture of RING key: white once it shows, else clear (a flat ring would cover
    -- the tree).
    local function art(img,key,tint)
        img.tint(paint(look(img),Icons.art(key)) and (tint or THEME.white) or THEME.clear)
    end
    local emblem_of=nil -- The class whose emblem the middle shows.
    local sides_of=nil -- The class whose neighbours the side rings show.
    -- The open or close under way: {at, open}; nil once done.
    local anim=nil
    local function fade(a)
        if not kit.fade then return end
        kit.fade(View.GROUP,a)
        for _,k in ipairs(View.COUNTS) do kit.fade(View.GRID..k,a) end
    end
    local function draw()
        local v=open and kit.view(View.GROUP)
        if not v then return end
        local w=words()
        local t=w.classes
        local cols=model.cols(w)
        local n=#cols
        show_grid(n)
        local g=kit.view(View.GRID..n)
        if not g then return end
        local fc,fr=model.focus()
        local p=model.panel(w)
        v.name.set(p.name)
        v.xp.set(p.xp_label..'  '..p.xp)
        v.title.set(p.title); v.line.set(p.line); v.value.set(p.value); v.note.set(p.note)
        v.said.set(said~=p.note and said or '') -- A refusal or news, not the note again.
        local labels,specs={t.screen.move,t.screen.buy,t.screen.close},{}
        for i,label in ipairs(labels) do
            specs[i]=Parts.hint(HINT_X+(i-1)*HINT_STEP,HINT_Y,label,HINT_ACTIONS[i][1],HINT_ACTIONS[i][2])
        end
        P.sync(hint_parts,View.GROUP,specs,#labels)
        for i,label in ipairs(labels) do
            local game=kit.alive(hint_parts[i])
            v.hints[i].set(game and '' or label)
            v.hints.icons[i].show(not game)
        end
        local bg=look(v.back)
        v.back.tint(paint(bg,Icons.art('back')) and THEME.white or THEME.panel)
        art(v.sphere,'sphere'); art(v.ring,'ring'); art(v.glow,'glow'); art(v.wedge,'wedge')
        -- SB's sector points up: turned to the focused branch.
        v.wedge.turn(Layout.angle(fc,n)-Layout.ANGLE)
        v.middle.tint(paint(look(v.middle),Icons.art('middle')) and THEME.white or THEME.panel)
        local class=model.class and model.class()
        if class~=emblem_of then
            local e=class and o.emblem and o.emblem(class)
            v.emblem.show(e~=nil and v.emblem.texture(e))
            emblem_of=class
        end
        for _,s in ipairs(v.sides) do art(s.sphere,'sphere',DIM); art(s.ring,'ring',DIM) end
        if class~=sides_of then
            for _,s in ipairs(v.sides) do
                local other=class and View.neighbour(class,s.side)
                local e=other and o.emblem and o.emblem(other)
                s.emblem.show(e~=nil and s.emblem.texture(e))
                s.name.set(other and t.names[other] or '')
            end
            sides_of=class
        end
        for c=1,n do
            local col=cols[c]
            for r,node in pairs(g.nodes[c]) do
                local d=col and col.nodes[r]
                node.frame.show(d~=nil); node.count.show(d~=nil)
                local icon=look(node.icon)
                if d then
                    local l=LOOK[d.state]
                    local focused=c==fc and r==fr
                    local framed=paint(look(node.frame),Icons.art(focused and 'focus' or l[1]))
                    node.frame.tint(focused and not framed and THEME.beta or framed and THEME.white or THEME.panel)
                    -- SBO's drawn icon (o.skill_icon) once it imported, else SB's placeholder from the keep.
                    local drawn=o.skill_icon and o.skill_icon(col.id)
                    if drawn then
                        if icon.drawn~=drawn then icon.drawn=node.icon.texture(drawn) and drawn or nil end
                        node.icon.show(icon.drawn~=nil)
                    else node.icon.show(paint(icon,Icons.icon(col.id))) end
                    node.icon.tint(THEME[l[2]])
                    -- Steps only ('3/10'): a tier's or a variant's words are the panel's, a long one would cross the
                    -- next branch.
                    node.count.set(tostring(d.count):match('^%d+ ?/ ?%d+$') and d.count or '')
                else node.icon.show(false) end
            end
            for key,line in pairs(g.lines[c]) do
                local from,to=key:match('^(%d+)-(%d+)$')
                from,to=tonumber(from),tonumber(to)
                local on=false
                for k,r in ipairs(col and col.rows or {}) do on=on or r==from and col.rows[k+1]==to end
                line.show(on)
                if on then line.tint(col.nodes[to].bought and THEME.beta or THEME.rail) end
            end
        end
    end
    -- The zone under the mouse: c, r of a present node, nil for none. The last hovered one asked first.
    local function under()
        local cols=model.cols()
        local g=kit.view(View.GRID..#cols)
        if not g then return nil end
        if last_hover then
            local c,r=last_hover[1],last_hover[2]
            if cols[c] and cols[c].nodes[r] and g.nodes[c][r].zone.hovered() then return c,r end
        end
        for c,col in ipairs(cols) do
            for _,r in ipairs(col.rows) do
                if g.nodes[c][r].zone.hovered() then return c,r end
            end
        end
    end
    local function hide()
        anim=nil
        kit.show(View.GROUP,false); show_grid(nil)
        fade(1)
    end
    -- at_once: hidden now (sbo off, the view gone), else after the close's fade.
    local function close(why,at_once)
        if not open then return end
        open,said=false,''
        for _,rec in pairs(hint_parts) do kit.drop(rec) end
        hint_parts={}
        if at_once or not kit.fade then hide() else anim={at=now(),open=false} end
        kit.sound('close')
        back_at=now()+View.BACK
        log('class tree: closed'..(why and ': '..why or ''))
    end
    function self.is_open() return open end
    -- True, or false and why: busy (another SBO screen), off (the kit), or the model's.
    function self.open()
        if open then return true end
        if o.busy() then return false,'busy' end
        if kit.off() or not kit.ready() then return false,'off' end
        local ok,why=model.open()
        if not ok then return false,why end
        open,said,last_hover,back_at=true,'',nil,nil
        fade(0)
        anim={at=now(),open=true}
        kit.show(View.GROUP,true)
        kit.input(true,View.GROUP,true,true)
        kit.sound('open')
        draw()
        log('class tree: open')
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
    -- up, down, left, right, select (Enter, pad A), back (Esc, pad B) or click (a left click: the node under the
    -- mouse takes the focus, then Select).
    function self.nav(word)
        if not open then return end
        local w=words()
        if word=='back' then
            kit.sound('back')
            close()
            if o.back then o.back() end
            return
        elseif word=='up' or word=='down' or word=='left' or word=='right' then
            model.move(word)
            said=''
            kit.sound('move')
        elseif word=='select' or word=='click' then
            if word=='click' then
                local c,r=under()
                if not c then return end
                model.point(c,r)
                last_hover={c,r}
            end
            local _,text=model.select(w)
            said=text or ''
            kit.sound('select')
        else return end
        draw()
    end
    local function closes(key,why)
        close(why)
        o.say(function(w) return w.classes.screen[key] end)
    end
    -- The classes tick (250 ms): the input back once due; while open, the guards, then the screen drawn (the art the
    -- keep serves now, a step bought elsewhere).
    function self.tick()
        if back_at and now()>=back_at then back_at=nil end
        -- Asked at each tick, as ui/kit/hub.lua does: with no player controller (a map change) the kit gives nothing
        -- back.
        if not (open or back_at) then kit.input(false,View.GROUP) end
        if not open then return end
        if kit.off() or not kit.view(View.GROUP) then return close('its view went',true) end
        if o.fighting() then return closes('why_fight','a fight') end
        if o.away() then return closes('why_away','a cutscene or EVE down') end
        if #model.cols()==0 then return close('no class') end
        draw()
    end
    -- Each frame: every HOVER s, a node the mouse came onto takes the focus. A still mouse moves nothing.
    function self.frame()
        if anim then
            local p=math.min(1,(now()-anim.at)/(anim.open and View.OPEN or View.CLOSE))
            local e=1-(1-p)^2 -- Ease out: fast first, settling.
            fade(anim.open and e or 1-e)
            local v=kit.view(View.GROUP)
            if v then
                local a=anim.open and View.SPIN*(1-e) or 0
                v.ring.turn(a); v.glow.turn(a)
            end
            if p>=1 then
                if anim.open then anim=nil else hide() end
            end
        end
        if not open or now()<hover_at then return end
        hover_at=now()+View.HOVER
        local c,r=under()
        if not c or last_hover and last_hover[1]==c and last_hover[2]==r then return end
        last_hover={c,r}
        if model.point(c,r) then said=''; draw() end
    end
    return self
end
return View
