-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/view.lua: the class tree screen (export class_tree_screen), model.lua drawn with ui/kit parts
-- in the shape of SB's skill tree (layout.lua) and SB's own art (icons.lua). Kit group GROUP holds the background, the
-- class's name and XP, the panel of the focused node (its skill, the node, its value, what it does, the answer of the
-- last Select when it is not the note) and the key hints: SB's hint parts (ui/kit/parts.lua), which show the glyphs of the last device (D-pad,
-- Cross and Circle on a pad, keys on the keyboard), as ui/kit/guide.lua's; the kit's keys only where no part is alive. Kit group GRID holds the nodes and their lines, built once for MAX columns at the
-- places of MAX columns and moved right by half a pitch a column the class has less, so its columns stay centred.
-- A node: SB's frame, the skill's icon, its label beside it (layout.lua's Layout.label) and a zone that takes the mouse (b.row, 76 units high
-- across the node's middle). Every line any skill of the column can need is built; those of the class show.
-- Textures come from the keep only (core/keep.lua: wiring.lua wants icons.lua's paths when the module is made), set
-- once each time a node's look changes. Before the keep serves one, a frame is flat colour and an icon hidden. A
-- refused texture is said once a path.
-- Open, the screen holds the game's input with the mouse cursor. The game is not paused. Select does nothing for
-- Model.ARM s after the open (the Enter that opened it). The input comes back BACK s after a close. It closes on Back,
-- in a fight, in a cutscene or with EVE down, with no class, when its view goes (a map change) and on stop() (sbo off).
-- o: kit, model (model.lua's), words() (ui/text's table), keep (core/keep.lua), log(line), now() in seconds,
-- fighting(), away(), busy() (another SBO screen is open), say(f) (a notice: f(words) its text), back() or nil (run
-- after a close by Back only: wiring.lua goes back to the menu that opened the screen).
local Skills=require('fight.classes.burst.skills')
local Layout=require('fight.classes.ui.tree.layout')
local Icons=require('fight.classes.ui.tree.icons')
local Parts=require('ui.kit.parts')
local THEME=require('ui.kit.kit').THEME
local View={GROUP='class_tree',GRID='class_tree_grid',BACK=0.15,HOVER=0.1}
View.MAX=0 -- The most skills a class has.
for class in pairs(Skills.OF) do View.MAX=math.max(View.MAX,#Skills.list(class)) end
local AREA={160,200,2320,1800} -- The tree's area: SB's background under it.
local PANEL_X,PANEL_Y,PANEL_W,PANEL_H,WRAP=2600,240,1080,1640,1000
local ICON,LINE=120,6
local HINT_X,HINT_Y,HINT_STEP=PANEL_X+40,1990,360
-- The key hints' resource actions in SB's hint widget (as ui/kit/guide.lua's): move, buy, close.
local HINT_ACTIONS={{'UI_DPad_Up','UI_DPad_Down'},{'Positive'},{'Negative'}}
-- A node's look by state: its frame (a FRAME key of icons.lua) and its icon's tint.
local LOOK={closed={'closed','dim'},open={'get','white'},buy={'normal','white'},full={'get','teal'},
    locked={'locked','dim'},variant_off={'normal','white'},variant_on={'get','teal'},variant_buy={'normal','white'}}
-- Every pair of rows that a line may join in column c: those of each class's skill there, open.
local function pairs_of(c)
    local out,seen={},{}
    for class in pairs(Skills.OF) do
        local id=Skills.list(class)[c]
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
    local open,held,back_at,hover_at,last_hover,said=false,false,nil,0,nil,''
    local told,keep_told={},false
    local P,hint_parts=Parts.new(kit,log,'class tree'),{} -- SB's key hints, by slot.
    kit.warm_part(Parts.ASSET.hint)
    local function words() return o.words() end
    kit.add(View.GROUP,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function(b)
        local v={}
        v.back=b.image(AREA[1],AREA[2],AREA[3],AREA[4],nil,THEME.panel)
        v.name=b.text(200,110,'','title',THEME.white)
        v.xp=b.text(2480,120,'','item',THEME.text,{X=1,Y=0})
        b.panel(PANEL_X,PANEL_Y,PANEL_W,PANEL_H)
        local x=PANEL_X+60
        v.title=b.text(x,PANEL_Y+60,'','title',THEME.white)
        v.line=b.text(x,PANEL_Y+200,'','item',THEME.grey)
        v.value=b.text(x,PANEL_Y+280,'','item',THEME.teal)
        v.note=b.text(x,PANEL_Y+380,'','body',THEME.text,nil,{wrap=WRAP})
        v.said=b.text(x,PANEL_Y+PANEL_H-260,'','status',THEME.warn,nil,{wrap=WRAP})
        v.hints=b.hints(HINT_X,HINT_Y,HINT_STEP,{{'arrows',''},{'enter',''},{'escape',''}})
        return v
    end)
    kit.add(View.GRID,{x=0,y=0,w=AREA[1]+AREA[3],h=2160,hit=true,fixed=true},function(b)
        local v={lines={},nodes={}}
        local half,inset=Layout.NODE/2,(Layout.NODE-ICON)/2
        for c=1,View.MAX do
            v.lines[c]={}
            for _,p in ipairs(pairs_of(c)) do
                local x,y=Layout.at(c,p[1],View.MAX)
                local x2,y2=Layout.at(c,p[2],View.MAX)
                local img=b.image(x,y-LINE/2,math.sqrt((x2-x)^2+(y2-y)^2),LINE,nil,THEME.rail,{X=0,Y=0.5})
                img.turn(math.deg(math.atan(y2-y,x2-x)))
                v.lines[c][p[1]..'-'..p[2]]=img
            end
        end
        for c=1,View.MAX do
            v.nodes[c]={}
            for r=0,Layout.ROWS-1 do
                local x,y=Layout.at(c,r,View.MAX)
                local lx,ly,ax=Layout.label(c,r,View.MAX)
                v.nodes[c][r]={frame=b.image(x-half,y-half,Layout.NODE,Layout.NODE,nil,THEME.panel),
                    icon=b.image(x-half+inset,y-half+inset,ICON,ICON,nil,THEME.white),
                    count=b.text(lx,ly,'','num',THEME.text,{X=ax,Y=0.5}),
                    zone=b.row(x-half,y-38,Layout.NODE,0)}
            end
        end
        return v
    end)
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
    local function draw()
        local v,g=open and kit.view(View.GROUP),open and kit.view(View.GRID)
        if not (v and g) then return end
        local w=words()
        local t=w.classes
        local cols=model.cols(w)
        local n=#cols
        local fc,fr=model.focus()
        kit.move(View.GRID,(View.MAX-n)*Layout.PITCH_X/2,0)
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
        for c=1,View.MAX do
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
                    node.icon.show(paint(icon,Icons.icon(col.id)))
                    node.icon.tint(THEME[l[2]])
                    node.count.set(d.count)
                else node.icon.show(false) end
            end
            for key,line in pairs(g.lines[c]) do
                local from,to=key:match('^(%d+)-(%d+)$')
                from,to=tonumber(from),tonumber(to)
                local on=false
                for k,r in ipairs(col and col.rows or {}) do on=on or r==from and col.rows[k+1]==to end
                line.show(on)
                if on then line.tint(col.nodes[to].bought and THEME.teal or THEME.rail) end
            end
        end
    end
    -- The zone under the mouse: c, r of a present node, nil for none. The last hovered one asked first.
    local function under()
        local g=kit.view(View.GRID)
        if not g then return nil end
        local cols=model.cols()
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
    local function close(why)
        if not open then return end
        open,said=false,''
        for _,rec in pairs(hint_parts) do kit.drop(rec) end
        hint_parts={}
        kit.show(View.GROUP,false); kit.show(View.GRID,false)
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
        kit.show(View.GROUP,true); kit.show(View.GRID,true)
        kit.input(true,View.GROUP,true,true)
        held=true
        kit.sound('open')
        draw()
        log('class tree: open')
        return true
    end
    function self.close() close() end
    -- sbo off: closed, the input back at once.
    function self.stop()
        close('stopped')
        back_at=nil
        if held then kit.input(false,View.GROUP) end
        held=false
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
        if back_at and now()>=back_at then
            back_at=nil
            if held then kit.input(false,View.GROUP) end
            held=false
        end
        if not open then return end
        if kit.off() or not kit.view(View.GROUP) then return close('its view went') end
        if o.fighting() then return closes('why_fight','a fight') end
        if o.away() then return closes('why_away','a cutscene or EVE down') end
        if #model.cols()==0 then return close('no class') end
        draw()
    end
    -- Each frame: every HOVER s, a node the mouse came onto takes the focus. A still mouse moves nothing.
    function self.frame()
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
