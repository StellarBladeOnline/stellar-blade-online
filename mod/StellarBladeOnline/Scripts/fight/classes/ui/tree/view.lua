-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/view.lua: the class tree screen (export class_tree_screen), model.lua drawn over the whole
-- screen in the look of SB's own pages (shell.lua). The class and its XP on top, under them the six difficulty tiers
-- with the steps each lets a node have. Two pages, the 4 active skills and the 4 passive ones: LB and RB, Q and E or a
-- click on a page's name go to the other one. One lane a skill (layout.lua): the skill in SB's ring, its nodes
-- in SB's round frames with their kind and a row of dots (lit: bought, unlit: the tier sells them now, the bare line
-- after them: later tiers), its variant in SB's six-sided frame. On the right the panel of the focus with its button.
-- A ring marks the focus, a thin one what the mouse is over. The mouse alone moves no focus: a click on a node shows
-- it, a click on the one in focus or on the button is Select. The base is one kit group, each lane one more
-- (LANE..1 to 4).
local Model=require('fight.classes.ui.tree.model')
local Layout=require('fight.classes.ui.tree.layout')
local Shell=require('fight.classes.ui.shell')
local Art=require('fight.classes.ui.art')
local Page=require('fight.classes.ui.steps_page')
local THEME=require('ui.kit.kit').THEME
local View={GROUP='class_tree',LANE='class_tree_lane',LANES=Layout.LANES}
local OUT,X,W=Shell.OUT,Shell.SIDE_X,Shell.SIDE_W
-- Layout units (3840 x 2160).
local TIER_X,TIER_Y,TIER_STEP=Shell.LEFT,252,430
local PAGE_Y,PAGE_W,PAGE_STEP=440,560,600 -- The names of the two pages.
local FRAME,ICON,RING,ROOT_ICON=300,116,240,150 -- A node's frame and its icon, the skill's ring and its icon.
local FOCUS,ROOT_FOCUS=310,300
local EDGE,ROOT_EDGE=92,124 -- From the middle of a node or of the ring to where its line starts.
local DOT=15 -- One of the kit's big dots.
local PANEL_Y,PANEL_H=290,1610
local MID=X+W/2
local BAR=4 -- The panel's bar: dots a step.
local ACT_X,ACT_Y,ACT_W,ACT_H=X+40,1748,W-80,118
local HINTS={{'Positive',key='enter'},{'UI_LeftShoulder','UI_RightShoulder',key='arrows',bare=true},
    {'Negative',key='escape'}} -- bare: the kit has no picture of the pair's keys.
local FAINT,DIM,LINE,OVER=Shell.white(0.3),Shell.white(0.45),Shell.white(0.2),Shell.white(0.4)
local OFF={R=0.075,G=0.088,B=0.11,A=1} -- An icon that cannot be bought yet.
local SOON={R=0.17,G=0.19,B=0.23,A=1} -- One that only waits for XP.
local SHADE={R=Shell.DARK.R,G=Shell.DARK.G,B=Shell.DARK.B,A=0.35}
-- o: shell.lua's, with model (model.lua's), words(), pictures (pictures.lua's), back() (run after a close by Back
-- only).
function View.new(o)
    local kit,model,pictures,now=o.kit,o.model,o.pictures,o.now
    local self={}
    local said,ok_said='',true
    local groups={View.GROUP}
    for c=1,View.LANES do groups[c+1]=View.LANE..c end
    local shell=Shell.new(o,{group=View.GROUP,groups=groups,name='class tree',hints=HINTS,
        why=function(w,fight) return fight and w.classes.screen.why_fight or w.classes.screen.why_away end})
    local function side(x,w,angle) return {x+w/2-1080,1080-w/2,2160,w,angle} end -- A shade over the full height.
    local centre,middle={X=0.5,Y=0},{X=0,Y=0.5}
    kit.add(View.GROUP,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function(b)
        local v=shell.background(b,0.45,{side(0,1500,90),side(2300,1540,-90),{0,900,3840,1260,0},{0,0,3840,900,180}})
        b.image(0,0,3840,2160,nil,SHADE)
        v.emblem={img=b.image(Shell.LEFT,68,130,130,nil,THEME.clear)}
        v.role=b.text(Shell.LEFT+160,74,'','head',THEME.white)
        v.name=b.text(Shell.LEFT+160,116,'','title',THEME.white)
        v.xp_label=b.text(Shell.RIGHT-750,106,'','status',THEME.grey)
        v.xp=b.text(Shell.RIGHT,100,'','name',THEME.white,{X=1,Y=0})
        v.xp_bar=b.dots(Shell.RIGHT-750,176,75,1,'small',THEME.beta)
        v.tiers={}
        for i=1,Model.TIERS do
            local x=TIER_X+(i-1)*TIER_STEP
            v.tiers[i]={icon={img=b.image(x,TIER_Y+20,120,120,nil,THEME.clear)},
                name=b.text(x+140,TIER_Y+28,'','status',THEME.grey),cap=b.text(x+140,TIER_Y+82,'','hint',THEME.grey)}
        end
        v.tier_line=b.image(TIER_X,TIER_Y+166,TIER_STEP-40,6,nil,THEME.clear)
        for i=2,View.LANES do b.image(Shell.LEFT,Layout.top(i),Layout.WIDTH,2,nil,Shell.LINE) end
        v.pages={}
        for i=1,2 do
            local x=Shell.LEFT+(i-1)*PAGE_STEP
            v.pages[i]={name=b.text(x,PAGE_Y,'','name',THEME.grey),line=b.image(x,PAGE_Y+60,PAGE_W,4,nil,THEME.clear),
                zone=b.zone(x,PAGE_Y-10,PAGE_W,78)}
        end
        -- The panel.
        v.panel=shell.slice(b,v,X,PANEL_Y,W,PANEL_H,'slot',Shell.SLOT)
        v.ring=shell.art(v,b.image(MID-165,PANEL_Y+60,330,330,nil,THEME.clear),'centre')
        v.icon={img=b.image(MID-105,PANEL_Y+120,210,210,nil,THEME.clear)}
        v.kicker=b.text(MID,PANEL_Y+416,'','status',THEME.white,centre)
        v.title2=b.text(MID,PANEL_Y+464,'','title',THEME.white,centre)
        v.track=b.image(MID-5*BAR*DOT,PANEL_Y+594,10*BAR*DOT,3,nil,THEME.clear)
        v.bar=b.dots(MID-5*BAR*DOT,PANEL_Y+562,10*BAR,2,'big',THEME.beta)
        v.count=b.text(MID,PANEL_Y+612,'','hint',THEME.grey,centre)
        b.image(X+50,PANEL_Y+690,W-100,2,nil,Shell.LINE)
        v.text=b.text(X+60,PANEL_Y+722,'','body',THEME.text,nil,{wrap=W-120})
        v.now_label=b.text(X+60,PANEL_Y+1040,'','status',Shell.COLD)
        v.now=b.text(X+60,PANEL_Y+1086,'','title',THEME.grey)
        v.next_label=b.text(X+W-60,PANEL_Y+1040,'','status',THEME.white,{X=1,Y=0})
        v.next=b.text(X+W-60,PANEL_Y+1086,'','title',THEME.white,{X=1,Y=0})
        v.price=b.text(MID,PANEL_Y+1206,'','name',THEME.white,centre)
        v.why=b.text(X+60,PANEL_Y+1276,'','status',THEME.warn,nil,{wrap=W-120})
        v.act=shell.slice(b,v,ACT_X,ACT_Y,ACT_W,ACT_H,'slot',Shell.SLOT)
        v.act_lit=shell.slice(b,v,ACT_X,ACT_Y,ACT_W,ACT_H,'focus',THEME.white)
        v.act_label=b.text(MID,ACT_Y+ACT_H/2,'','item',THEME.text,{X=0.5,Y=0.5})
        v.act_zone=b.zone(ACT_X,ACT_Y,ACT_W,ACT_H)
        v.act_over=shell.slice(b,v,ACT_X,ACT_Y,ACT_W,ACT_H,'line',THEME.white)
        return v
    end)
    local function build_lane(b)
        local v={art={},rows={}}
        local y=Layout.Y
        local function round(x,size,key) return shell.art(v,b.image(x-size/2,y-size/2,size,size,nil,THEME.clear),key) end
        -- The lines first: one to each row from the one before, and one over the place of a node a passive has not.
        for r=1,Layout.VARIANT do
            local from=Layout.x(r-1)+(r==1 and ROOT_EDGE or EDGE)
            v.rows[r]={line=b.image(from,y-2,Layout.x(r)-EDGE-from,4,nil,THEME.clear)}
            if r<Layout.VARIANT then v.rows[r].gap=b.image(Layout.x(r)-EDGE,y-2,2*EDGE,4,nil,THEME.clear) end
        end
        v.over=round(0,FOCUS,'hover')
        v.focus=round(0,FOCUS,'hover')
        v.root_focus=round(Layout.ROOT_X,ROOT_FOCUS,'hover')
        local root={frame=round(Layout.ROOT_X,RING,'centre'),
            icon={img=b.image(Layout.ROOT_X-ROOT_ICON/2,y-ROOT_ICON/2,ROOT_ICON,ROOT_ICON,nil,THEME.clear)},
            name=b.text(Layout.ROOT_X,y+116,'','item',THEME.text,centre),
            label=b.text(Layout.ROOT_X,y+160,'','head',THEME.grey,centre),zone=b.zone(0,0,2*Layout.ROOT_X,Layout.HEIGHT)}
        v.rows[0]=root
        for r=1,Layout.VARIANT do
            local n,x=v.rows[r],Layout.x(r)
            n.frame=round(x,FRAME,r==Layout.VARIANT and 'variant' or 'node')
            if r<Layout.VARIANT then n.full=round(x,FRAME,'full') end
            n.icon={img=b.image(x-ICON/2,y-ICON/2,ICON,ICON,nil,THEME.clear)}
            n.name=b.text(x,y+114,'','head',THEME.grey,centre)
            if r<Layout.VARIANT then
                n.track=b.image(x-5*DOT,y+174,10*DOT,3,nil,THEME.clear)
                n.dots=b.dots(x-5*DOT,y+164,10,1,'big',THEME.beta)
            else n.label=b.text(x,y+156,'','head',THEME.grey,centre) end
            n.zone=b.zone(x-Layout.STEP/2,0,Layout.STEP,Layout.HEIGHT)
        end
        return v
    end
    for c=1,View.LANES do
        kit.add(View.LANE..c,{x=Layout.LEFT,y=Layout.top(c),w=Layout.WIDTH,h=Layout.HEIGHT,hit=true,fixed=true},build_lane)
    end
    -- One lane: col a column of the model or nil, on the focused row or nil, role the pair's colour.
    local function draw_lane(v,col,on,role,t)
        shell.paint(v)
        local root=col.nodes[0]
        local open,r0=root.state=='open',v.rows[0]
        shell.lit(r0.frame,true,open and THEME.white or DIM)
        shell.drawing(r0.icon,pictures.get('icons',col.id),open and role or root.state=='closed' and SOON or OFF)
        r0.name.set(t.tools[col.id]); r0.name.color(on==0 and THEME.white or open and THEME.text or THEME.grey)
        r0.label.set(open and root.sum..' / '..root.all or root.state=='unbuilt' and t.choice.unbuilt
            or t.steps.open:format(root.price or 0))
        shell.lit(v.root_focus,on==0,THEME.white)
        shell.lit(v.focus,on~=nil and on>0,THEME.white)
        if on and on>0 then v.focus.img.move(Layout.x(on)-FOCUS/2,Layout.Y-FOCUS/2) end
        for r=1,Layout.VARIANT do
            local x,n=v.rows[r],col.nodes[r]
            local variant=r==Layout.VARIANT
            local some=n and (variant and n.state=='variant_on' or not variant and n.n>0)
            local usable,soon=n and (variant or n.state=='buy'),n and n.state=='xp'
            local full=n and n.state=='full'
            x.line.tint(open and some and role or (n or open) and LINE or THEME.clear)
            if x.gap then x.gap.tint(not n and open and LINE or THEME.clear) end
            shell.lit(x.frame,n~=nil and not full,(some or usable) and THEME.white or DIM)
            if x.full then shell.lit(x.full,full,THEME.white) end
            shell.drawing(x.icon,n and pictures.get(variant and 'variants' or 'kinds',variant and col.id or n.icon),
                full and Shell.INK or some and (variant and role or THEME.white) or usable and THEME.grey or soon and SOON or OFF)
            x.name.set(n and (variant and t.variants.names[col.id] or Page.word(t.steps,col.id,n.i)) or '')
            x.name.color(on==r and THEME.white or (some or usable or soon) and THEME.grey or THEME.dim)
            if variant then
                x.label.set(n and n.state~='variant_buy' and (some and t.variants.on or t.variants.off) or '')
                x.label.color(some and role or THEME.dim)
            else
                x.track.tint(n and n.sold>0 and LINE or THEME.clear)
                x.dots.set(n and n.n or 0,n and math.max(n.cap,n.n) or 0)
            end
        end
    end
    local function draw_panel(v,p,role,words)
        shell.lit(v.panel,true,Shell.SLOT); shell.lit(v.ring,true,THEME.white)
        shell.drawing(v.icon,pictures.get(p.icon[1],p.icon[2]),role)
        v.kicker.set(p.kicker); v.kicker.color(role); v.title2.set(p.title); v.count.set(p.count)
        v.track.tint(p.sold and p.sold>0 and LINE or THEME.clear)
        v.bar.set((p.n or 0)*BAR,math.max(p.cap or 0,p.n or 0)*BAR)
        v.text.set(p.text)
        v.now_label.set(p.now and words.now or ''); v.now.set(p.now or '')
        v.next_label.set(p.next and words.next or ''); v.next_label.color(role); v.next.set(p.next or '')
        v.price.set(p.price or ''); v.price.color(p.off and THEME.grey or THEME.white)
        local note=said~='' and said or p.why or ''
        v.why.set(note)
        v.why.color((said~='' and ok_said or p.act==nil) and THEME.grey or THEME.warn)
        shell.lit(v.act,p.act~=nil and p.off,FAINT); shell.lit(v.act_lit,p.act~=nil and not p.off)
        v.act_label.set(p.act or ''); v.act_label.color(p.off and THEME.dim or Shell.INK)
        v.act_shown=p.act~=nil
    end
    -- The columns before the page of column c.
    local function first(c) return (Layout.page(c)-1)*View.LANES end
    local function draw()
        local v=shell.view()
        if not v then return end
        local w=o.words()
        local t=w.classes
        local d,p,cols=model.head(w),model.panel(w),model.cols()
        if not (d and p) then return shell.close('no class or no progress') end
        local role=Art.ROLE[d.pair]
        shell.head(v,t.steps.title,t.choice.tiers,{t.choice.keys.select,t.choice.keys.switch,t.choice.keys.back})
        shell.painting(d.id)
        shell.drawing(v.emblem,pictures.get('emblems',d.id),role)
        v.role.set(d.role); v.role.color(role); v.name.set(d.name)
        v.xp_label.set(d.xp_label); v.xp.set(d.xp)
        v.xp_bar.set(math.floor((d.part or 0)*75),d.part and 75 or 0)
        local at=nil
        for i,x in ipairs(v.tiers) do
            local tier=d.tiers[i]
            if tier.on then at=i end
            shell.drawing(x.icon,pictures.get('tiers',Art.TIERS[i]),tier.on and THEME.white or tier.open and THEME.grey or FAINT)
            x.name.set(tier.name); x.name.color(tier.on and THEME.white or tier.open and THEME.grey or THEME.dim)
            x.cap.set(tier.cap); x.cap.color(tier.on and role or tier.open and THEME.grey or THEME.dim)
        end
        v.tier_line.tint(at and role or THEME.clear)
        if at then v.tier_line.move(TIER_X+(at-1)*TIER_STEP,TIER_Y+166) end
        local c,r=model.focus()
        for i,x in ipairs(v.pages) do
            local on=i==Layout.page(c)
            x.name.set(i==1 and t.choice.active or t.choice.passive); x.name.color(on and THEME.white or THEME.dim)
            x.line.tint(on and role or LINE)
        end
        for i=1,View.LANES do
            local at_c=first(c)+i
            kit.show(View.LANE..i,true)
            local lane=kit.view(View.LANE..i)
            if lane then draw_lane(lane,cols[at_c],c==at_c and r or nil,role,t) end
        end
        draw_panel(v,p,role,t.choice)
    end
    -- What the mouse is over: a column and its row, 'act' for the button or 'page' and its number; nil for nothing.
    local function under(v)
        if v.act_shown and v.act_zone.hovered() then return 'act' end
        for i,x in ipairs(v.pages) do if x.zone.hovered() then return 'page',i end end
        local from=first(model.focus())
        for i=1,View.LANES do
            local lane=kit.view(View.LANE..i)
            for r=0,lane and Layout.VARIANT or -1 do if lane.rows[r].zone.hovered() then return from+i,r end end
        end
    end
    local function hover(v)
        local c,r=under(v)
        shell.lit(v.act_over,c=='act')
        local fc,fr=model.focus()
        local cols=model.cols()
        for i=1,View.LANES do
            local lane,at_c=kit.view(View.LANE..i),first(fc)+i
            if lane then
                local on=c==at_c and r>0 and cols[at_c].nodes[r]~=nil and not (fc==at_c and fr==r)
                shell.lit(lane.over,on,OVER)
                if on then lane.over.img.move(Layout.x(r)-FOCUS/2,Layout.Y-FOCUS/2) end
            end
        end
    end
    self.is_open=shell.is_open
    -- True, or false and why: busy, off (shell.barred), class or the store's state (model.open).
    function self.open()
        if shell.is_open() then return true end
        local why=shell.barred()
        if why then return false,why end
        local ok,no=model.open()
        if not ok then return false,no end
        said=''
        shell.show()
        draw()
        return true
    end
    function self.close() shell.close() end
    self.stop=shell.stop
    -- up, down, left, right, tab_left, tab_right (LB and RB, Q and E: the other page), select (Enter, Space, pad A),
    -- back (Esc, pad B) or click (a left click).
    function self.nav(word)
        if not shell.is_open() then return end
        if word=='back' then
            kit.sound('back')
            shell.close()
            return o.back()
        end
        if word=='up' or word=='down' or word=='left' or word=='right' then
            model.move(word)
            said=''
            kit.sound('move')
        elseif word=='tab_left' or word=='tab_right' then
            model.move('page')
            said=''
            kit.sound('tab')
        elseif word=='select' or word=='click' then
            if word=='click' then
                local v=shell.view()
                local c,r
                if v then c,r=under(v) end
                if not c then return end
                local fc,fr=model.focus()
                if c=='page' then
                    if r==Layout.page(fc) then return end
                    model.move('page')
                    said=''
                    kit.sound('tab')
                    return draw()
                end
                if c~='act' and not (c==fc and r==fr) then
                    if not model.point(c,r) then return end
                    said=''
                    kit.sound('move')
                    return draw()
                end
            end
            local ok,text=model.select(o.words())
            said,ok_said=text or '',ok~=false
            kit.sound(ok==false and 'refuse' or 'confirm')
        else return end
        draw()
    end
    function self.tick() if shell.tick() then draw() end end
    function self.frame()
        local v=shell.frame()
        if v then hover(v) end
    end
    return self
end
return View
