-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/choice/view.lua: Lieutenant Aria's class screen, model.lua drawn over the whole screen in the look
-- of SB's own pages (shell.lua): the 8 classes under their pairs on the left, the class in focus in the middle (its
-- emblem in SB's rings, what it does, its 4 active and its 4 passive skills, dim while they are not in the game yet),
-- the class played, the steps of the class in focus with its self-heal and the buttons on the right. One lit frame
-- moves to the focus, a thin one shows what the mouse is over. A click on a class shows it, a click on a button presses
-- it. Select does nothing for ARM s after the open (the Select that opened it), nor for AGAIN s after a button's answer
-- unless the focus moved: Choose is No class by then, so a double click picked a class and dropped it.
local Model=require('fight.classes.ui.choice.model')
local Shell=require('fight.classes.ui.shell')
local Art=require('fight.classes.ui.art')
local Skills=require('fight.classes.burst.skills')
local THEME=require('ui.kit.kit').THEME
local View={GROUP='class_choice',AGAIN=0.5}
local LEFT,OUT,SIDE_X,SIDE_W=Shell.LEFT,Shell.OUT,Shell.SIDE_X,Shell.SIDE_W
-- Layout units (3840 x 2160).
local ROW_W,ROW_H=930,112
local PAIR_Y,PAIR_STEP,ROW_AT,ROW_STEP=284,392,62,132 -- A pair's heading, then its rows below it.
local MID=1970 -- The middle of the class in focus.
-- The skills: a heading and a row of tiles for each side, the active ones first.
local TILE_X,TILE_Y,TILE_W,TILE_H,TILE_STEP,SIDE_STEP=MID-843,1512,414,130,424,204
local OWN_Y,OWN_H=350,250
local SKILL_Y,SKILL_STEP,BAR=764,140,83 -- BAR: the dots of a bar.
local ACT_Y,ACT_H,ACT_STEP=1260,118,140
local NOTE,TILE_NAME=76,18 -- Columns of a line of the note and of a tile's name.
local HINTS={{'Positive',key='enter'},{'UI_LeftShoulder','UI_RightShoulder',key='arrows',bare=true},
    {'Negative',key='escape'}} -- bare: the kit has no picture of the pair's keys.
local function row_y(i)
    local pair,n=(i-1)//Model.PAIR,(i-1)%Model.PAIR
    return PAIR_Y+pair*PAIR_STEP+ROW_AT+n*ROW_STEP
end
-- The place of skill i.
local function tile_x(i) return TILE_X+(i-1)%Skills.SIDE*TILE_STEP end
local function tile_y(i) return TILE_Y+(i-1)//Skills.SIDE*SIDE_STEP end
local FAINT,UNBUILT=Shell.white(0.32),Shell.white(0.16)
-- Each pair's colour for the glow and SB's rings.
local GLOW,RING={},{}
for pair,c in pairs(Art.ROLE) do
    GLOW[pair],RING[pair]={R=c.R,G=c.G,B=c.B,A=0.8},{R=c.R,G=c.G,B=c.B,A=0.5}
end
-- o: shell.lua's, with model (model.lua's), words(), pictures (pictures.lua's), back() (run after a close by Back
-- only).
function View.new(o)
    local kit,model,pictures,now=o.kit,o.model,o.pictures,o.now
    local self={}
    local armed_at,said,ok_said=0,'',true
    local shell=Shell.new(o,{group=View.GROUP,groups={View.GROUP},name='class screen',hints=HINTS,
        why=function(w) return w.classes.choice.closed end})
    local function side(x,w,angle) return {x+w/2-1080,1080-w/2,2160,w,angle} end -- A shade over the full height.
    kit.add(View.GROUP,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function(b)
        local v=shell.background(b,0.55,{side(0,1700,90),side(2300,1540,-90),{0,900,3840,1260,0},{0,0,3840,520,180}})
        v.wallet=b.text(Shell.RIGHT,120,'','name',THEME.grey,{X=1,Y=0})
        -- The class in focus.
        v.glow=shell.art(v,b.image(MID-640,280,1280,1280,nil,THEME.clear),'glow')
        v.ring=shell.art(v,b.image(MID-470,290,940,940,nil,THEME.clear),'ring')
        v.rim=shell.art(v,b.image(MID-370,390,740,740,nil,THEME.clear),'rim')
        v.hero={img=b.image(MID-230,530,460,460,nil,THEME.clear)}
        local centre={X=0.5,Y=0}
        v.role=b.text(MID,1150,'','head',THEME.white,centre)
        v.name=b.text(MID,1194,'','display',THEME.white,centre)
        v.note={b.text(MID,1328,'','body',THEME.text,centre),b.text(MID,1388,'','body',THEME.text,centre)}
        v.sides,v.tiles={},{}
        for side=1,2 do v.sides[side]=b.text(TILE_X,TILE_Y+(side-1)*SIDE_STEP-46,'','head',Shell.COLD) end
        for i=1,2*Skills.SIDE do v.tiles[i]={frame=shell.slice(b,v,tile_x(i),tile_y(i),TILE_W,TILE_H,'slot',Shell.SLOT)} end
        for i,t in ipairs(v.tiles) do
            local x,y=tile_x(i),tile_y(i)
            t.icon={img=b.image(x+16,y+17,96,96,nil,THEME.clear)}
            t.name={b.text(x+126,y+28,'','head',THEME.text),b.text(x+126,y+68,'','head',THEME.text)}
        end
        v.unbuilt={mark=b.image(TILE_X,TILE_Y+2*SIDE_STEP-34,24,24,nil,THEME.clear),
            text=b.text(TILE_X+40,TILE_Y+2*SIDE_STEP-42,'','head',THEME.dim)}
        -- The classes: every row's frame first, then the lit one, then the words over them.
        v.pairs,v.rows={},{}
        for i=1,4 do v.pairs[i]=b.text(LEFT+4,PAIR_Y+(i-1)*PAIR_STEP,'','head',THEME.grey) end
        for i=1,4*Model.PAIR do v.rows[i]={frame=shell.slice(b,v,LEFT,row_y(i),ROW_W,ROW_H,'slot',Shell.SLOT)} end
        v.lit=shell.slice(b,v,LEFT,row_y(1),ROW_W,ROW_H,'focus',THEME.white)
        for i,r in ipairs(v.rows) do
            local y=row_y(i)
            r.icon={img=b.image(LEFT+30,y+15,82,82,nil,THEME.clear)}
            r.name=b.text(LEFT+142,y+ROW_H/2,'','name',THEME.text,{X=0,Y=0.5})
            r.value=b.text(LEFT+ROW_W-30,y+ROW_H/2,'','head',THEME.grey,{X=1,Y=0.5})
            r.zone=b.zone(LEFT,y,ROW_W,ROW_H)
        end
        v.over_row=shell.slice(b,v,LEFT,row_y(1),ROW_W,ROW_H,'line',THEME.white)
        -- The class played.
        local x,right=SIDE_X,SIDE_X+SIDE_W
        v.own={label=b.text(x,OWN_Y-66,'','status',Shell.COLD),frame=shell.slice(b,v,x,OWN_Y,SIDE_W,OWN_H,'slot',Shell.SLOT),
            icon={img=b.image(x+36,OWN_Y+36,112,112,nil,THEME.clear)},name=b.text(x+180,OWN_Y+30,'','item',THEME.white),
            note=b.text(x+180,OWN_Y+102,'','status',THEME.grey),xp=b.text(right-36,OWN_Y+100,'','hint',THEME.text,{X=1,Y=0}),
            bar=b.dots(x+40,OWN_Y+194,75,1,'small',THEME.beta)}
        -- The steps of the class in focus.
        v.skill_label=b.text(x,SKILL_Y-70,'','status',Shell.COLD)
        v.skills={}
        for i=1,2 do
            local y=SKILL_Y+(i-1)*SKILL_STEP
            v.skills[i]={name=b.text(x,y,'','name',THEME.text),value=b.text(right,y+6,'','hint',THEME.grey,{X=1,Y=0}),
                bar=b.dots(x,y+66,BAR,1,'small',THEME.beta)}
        end
        local y=SKILL_Y+2*SKILL_STEP
        v.dressing={icon={img=b.image(x,y,92,92,nil,THEME.clear)},name=b.text(x+120,y,'','name',THEME.text),
            about=b.text(x+120,y+50,'','head',THEME.grey,nil,{wrap=SIDE_W-120})}
        -- The buttons.
        v.acts={}
        for i=1,Model.ACTS do
            v.acts[i]={frame=shell.slice(b,v,x,ACT_Y+(i-1)*ACT_STEP,SIDE_W,ACT_H,'slot',Shell.SLOT)}
        end
        v.act_lit=shell.slice(b,v,x,ACT_Y,SIDE_W,ACT_H,'focus',THEME.white)
        for i,a in ipairs(v.acts) do
            local y=ACT_Y+(i-1)*ACT_STEP
            a.label=b.text(x+40,y+ACT_H/2,'','item',THEME.text,{X=0,Y=0.5})
            a.value=b.text(right-40,y+ACT_H/2,'','head',THEME.grey,{X=1,Y=0.5})
            a.zone=b.zone(x,y,SIDE_W,ACT_H)
        end
        v.over_act=shell.slice(b,v,x,ACT_Y,SIDE_W,ACT_H,'line',THEME.white)
        v.said=b.text(x,ACT_Y+Model.ACTS*ACT_STEP+20,'','status',THEME.warn,nil,{wrap=SIDE_W})
        return v
    end)
    local function draw()
        local v=shell.view()
        if not v then return end
        local w=o.words()
        local d,keys=model.view(w),w.classes.choice.keys
        shell.head(v,d.title,d.foot,{keys.select,keys.role,keys.back})
        shell.painting(d.id)
        local role=Art.ROLE[d.pair]
        v.wallet.set(d.wallet)
        shell.lit(v.glow,true,GLOW[d.pair]); shell.lit(v.ring,true,RING[d.pair]); shell.lit(v.rim,true,role)
        shell.drawing(v.hero,pictures.get('heroes',d.id),THEME.white)
        v.role.set(d.role); v.role.color(role); v.name.set(d.name)
        local one,two=Shell.two(d.note,NOTE)
        v.note[1].set(one); v.note[2].set(two)
        for side,s in ipairs(v.sides) do s.set(d.skills[side].name) end
        for i,t in ipairs(v.tiles) do
            local tile=d.tiles[i]
            shell.lit(t.frame,true,tile.built and Shell.SLOT or UNBUILT)
            shell.drawing(t.icon,pictures.get('icons',tile.icon),tile.built and role or UNBUILT)
            local a,b=Shell.two(tile.name,TILE_NAME)
            t.name[1].move(tile_x(i)+126,tile_y(i)+(b=='' and 48 or 28))
            t.name[1].set(a); t.name[2].set(b)
            for _,n in ipairs(t.name) do n.color(tile.built and THEME.text or THEME.dim) end
        end
        v.unbuilt.mark.tint(d.unbuilt and UNBUILT or THEME.clear); v.unbuilt.text.set(d.unbuilt or '')
        for i,p in ipairs(d.pairs) do v.pairs[i].set(p.name); v.pairs[i].color(Art.ROLE[p.id]) end
        for i,r in ipairs(v.rows) do
            local row=d.rows[i]
            local on,picked=d.row==i and d.col=='list',d.row==i
            shell.lit(r.frame,true,picked and THEME.white or Shell.SLOT)
            shell.drawing(r.icon,pictures.get('emblems',row.id),on and Shell.INK or Art.ROLE[row.pair])
            r.name.set(row.name); r.name.color(on and Shell.INK or picked and THEME.white or THEME.text)
            r.value.set(row.value); r.value.color(on and Shell.INK or THEME.grey)
        end
        shell.lit(v.lit,d.col=='list')
        v.lit.img.move(LEFT-OUT,row_y(d.row)-OUT)
        local own,y=v.own,d.yours
        own.label.set(y.label); own.name.set(y.name); own.note.set(y.xp_label or y.note); own.xp.set(y.xp or '')
        shell.lit(own.frame,true,Shell.SLOT)
        shell.drawing(own.icon,y.id and pictures.get('emblems',y.id),y.id and Art.ROLE[y.pair])
        own.bar.set(math.floor((y.part or 0)*75),y.part and 75 or 0)
        v.skill_label.set(w.classes.steps.title)
        for i,s in ipairs(v.skills) do
            local k=d.skills[i]
            s.name.set(k.name); s.value.set(k.value)
            s.bar.set(math.ceil(k.part*BAR),BAR)
        end
        local heal=d.dressing
        shell.drawing(v.dressing.icon,heal and pictures.get('kinds',heal.icon),THEME.grey)
        v.dressing.name.set(heal and heal.name or ''); v.dressing.about.set(heal and heal.about or '')
        local lit=nil
        for i,a in ipairs(v.acts) do
            local act=d.acts[i]
            if act.focus then lit=i end
            shell.lit(a.frame,true,act.off and FAINT or Shell.SLOT)
            a.label.set(act.label); a.label.color(act.focus and Shell.INK or act.off and THEME.dim or THEME.text)
            a.value.set(act.value or ''); a.value.color(act.focus and Shell.INK or THEME.grey)
        end
        shell.lit(v.act_lit,lit~=nil)
        if lit then v.act_lit.img.move(SIDE_X-OUT,ACT_Y+(lit-1)*ACT_STEP-OUT) end
        v.said.set(said); v.said.color(ok_said and THEME.text or THEME.warn)
    end
    -- What the mouse is over: 'row' or 'act' and its number, nil for nothing.
    local function under(v)
        for i,r in ipairs(v.rows) do if r.zone.hovered() then return 'row',i end end
        for i,a in ipairs(v.acts) do if a.zone.hovered() then return 'act',i end end
    end
    local function hover(v)
        local what,i=under(v)
        shell.lit(v.over_row,what=='row'); shell.lit(v.over_act,what=='act')
        if what=='row' then v.over_row.img.move(LEFT-OUT,row_y(i)-OUT) end
        if what=='act' then v.over_act.img.move(SIDE_X-OUT,ACT_Y+(i-1)*ACT_STEP-OUT) end
    end
    self.is_open=shell.is_open
    -- True, or false and why: busy, off (shell.barred) or the class state's own. again: back from the class tree, on
    -- the button that opened it.
    function self.open(again)
        if shell.is_open() then return true end
        local why=shell.barred()
        if why then return false,why end
        local id,no=o.state()
        if not id and no then return false,no end
        if not again then model.open() end
        said,armed_at='',now()+Shell.ARM
        shell.show(again)
        draw()
        return true
    end
    function self.close() shell.close() end
    self.stop=shell.stop
    -- up, down, left, right, tab_left, tab_right (LB and RB, Q and E: the pair), select (Enter, Space, pad A), back
    -- (Esc, pad B) or click (a left click).
    function self.nav(word)
        if not shell.is_open() then return end
        if word=='back' then
            kit.sound('back')
            shell.close()
            return o.back()
        end
        local ok,text,went=true,nil,nil
        if word=='up' or word=='down' or word=='left' or word=='right' then
            model.move(word)
            armed_at=0
            kit.sound('move')
        elseif word=='tab_left' or word=='tab_right' then
            model.step(word=='tab_left' and -1 or 1)
            kit.sound('tab')
        elseif word=='select' or word=='click' then
            if now()<armed_at then return end
            local what,i
            if word=='click' then
                local v=shell.view()
                if v then what,i=under(v) end
                if not what then return end
                model.point(what,i)
            end
            if what~='row' then ok,text,went=model.select() end
            kit.sound(ok==false and 'refuse' or what=='row' and 'move' or 'confirm')
        else return end
        said,ok_said=text or '',ok~=false
        if text then armed_at=now()+View.AGAIN end
        if went=='tree' then return shell.close('the class tree is open',false,true) end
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
