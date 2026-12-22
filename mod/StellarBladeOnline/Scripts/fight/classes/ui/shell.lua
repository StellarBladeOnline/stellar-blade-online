-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/shell.lua: what the class screen (choice/view.lua) and the class tree (tree/view.lua) share, after
-- story/adam/ui/missions/view.lua: a full screen over the game in the look of SB's own pages. Its background (the
-- class's painting under shades and a thin grid), SB's slot frames drawn as boxes, SB's key hints, the fade in and out,
-- the game's input held with the mouse cursor and given back BACK s after a close, and the guards that close it: a
-- fight, a cutscene or EVE down, its view gone (a map change), stop() (sbo off). The game is not paused. The class tree
-- fades in over the class screen and out from it (show's and close's under), so the game never shows between them.
-- SB's textures come from the keep (core/keep.lua, art.lua's paths), each set once a build. The painting is large:
-- o.load asks for it off the game thread once the class shown rested REST s. It fades in once it is in memory, the last
-- one fades out before. The images hold one painting at most and let it go once the screen is hidden, except below the
-- class tree, whose Back shows it again at once.
local Art=require('fight.classes.ui.art')
local Parts=require('ui.kit.parts')
local THEME=require('ui.kit.kit').THEME
local Shell={ARM=0.3,BACK=0.15,OPEN=0.25,CLOSE=0.18,REST=0.15,FADE=0.25,POLL=0.05,HOVER=0.1}
-- Layout units (3840 x 2160). A slot frame's texture is drawn OUT units beyond its slot on each side, with MARGIN of
-- the texture kept unstretched (SB's own slots).
Shell.OUT=62
Shell.LEFT,Shell.RIGHT,Shell.SIDE_X,Shell.SIDE_W=160,3680,2850,830 -- The page's edges and its right column.
local MARGIN,GRID=0.3,200
local HINT_X,HINT_Y,HINT_STEP=2560,1990,370
local function white(a) return {R=1,G=1,B=1,A=a} end
Shell.white=white
Shell.DARK={R=0.0012,G=0.0018,B=0.0033,A=1}
Shell.INK={R=0.0037,G=0.0048,B=0.007,A=1} -- Text on a lit frame.
Shell.LINE,Shell.SLOT=white(0.18),white(0.55)
Shell.COLD={R=0.21,G=0.29,B=0.42,A=1} -- The small headings.
local GRID_TINT={R=0.27,G=0.55,B=1,A=0.035}
-- The letters of a text, one from China, Japan or Korea as two, Thai and Arabic marks as none.
function Shell.columns(s)
    local n=0
    for _,c in utf8.codes(s) do
        local mark=c==0xE31 or c>=0xE34 and c<=0xE3A or c>=0xE47 and c<=0xE4E or c>=0x64B and c<=0x65F
        n=n+(mark and 0 or c>=0x1100 and 2 or 1)
    end
    return n
end
-- A text as two lines for the kit, whose own wrap cannot centre them: cut after its first sentence where both parts are
-- at most `most` columns, else at the place that leaves the shorter longest line. One line and '' when it is short.
function Shell.two(s,most)
    if Shell.columns(s)<=most then return s,'' end
    local best,a,b=math.huge,s,''
    local function try(i,j,bonus)
        local x,y=s:sub(1,i),s:sub(j)
        if x=='' or y=='' then return end
        local long=math.max(Shell.columns(x),Shell.columns(y))
        if long<=most and bonus then long=0 end
        if long<best then best,a,b=long,x,y end
    end
    for i,c in utf8.codes(s) do
        if c==0x20 then try(i-1,i+1,s:sub(i-1,i-1)=='.')
        elseif c==0x3002 or c==0x3001 or c==0xFF0C then try(i+2,i+3,c==0x3002)
        elseif c>=0x3041 and i>1 then try(i-1,i) end -- Between two letters of a text that has no spaces.
    end
    return a,b
end
-- o: kit, keep (core/keep.lua), load(path) (the object, false while it loads, nil when it is not on this PC),
-- log(line), now() in seconds, fighting(), away(), busy() (another SBO screen is open), say(f) (a notice: f(words) its
-- text). def: group (its kit group), groups (every kit group it fades), name (its log lines'), hints (each key hint's
-- resource actions), why(w,fight) (the notice when a fight, or else a cutscene, closed it).
function Shell.new(o,def)
    local kit,keep,now,log=o.kit,o.keep,o.now,o.log
    local self={}
    local open,back_at=false,nil
    local anim=nil -- The open or close under way: {at, open}, or {at, under}: shown below the other screen's fade.
    local told={}
    local P,hint_parts=Parts.new(kit,log,def.name),{}
    kit.warm_part(Parts.ASSET.hint)
    -- An image whose texture the keep gives: paint_all sets it (on once it has it).
    function self.art(v,img,key)
        local a={img=img,key=key}
        v.art[#v.art+1]=a
        return a
    end
    function self.slice(b,v,x,y,w,h,key,tint)
        return self.art(v,b.slice(x-Shell.OUT,y-Shell.OUT,w+2*Shell.OUT,h+2*Shell.OUT,MARGIN,tint),key)
    end
    -- The background of a view, its first widgets. light: how much of the painting shows. shades: {x, y, w, h, angle}
    -- each, SB's soft edge from clear to dark, turned clockwise about its middle (0: dark at the bottom).
    function self.background(b,light,shades)
        local v={art={},big={},shades={}}
        b.shade(0,0,3840,2160,Shell.DARK) -- Takes the mouse: no click reaches the game.
        local seen={}
        for _,p in pairs(Art.PAINTING) do
            local k=p[2]
            if not seen[k] then
                seen[k]=true
                v.big[#v.big+1]={scale=k,light=light,
                    img=b.image(1920-1920*k,1080-1080*k,3840*k,2160*k,nil,THEME.clear)}
            end
        end
        for i,s in ipairs(shades) do
            local img=b.image(s[1],s[2],s[3],s[4],nil,THEME.clear)
            if s[5]~=0 then img.turn(s[5]) end
            v.shades[i]=self.art(v,img,'fade')
        end
        for x=GRID,3840-GRID,GRID do b.image(x,0,2,2160,nil,GRID_TINT) end
        for y=GRID,2160-GRID,GRID do b.image(0,y,3840,2,nil,GRID_TINT) end
        v.dots=self.art(v,b.image(1920-190,34,379,48,nil,THEME.clear),'dots')
        v.title=b.text(1920,92,'','display',THEME.text,{X=0.5,Y=0})
        for _,y in ipairs({232,1950}) do b.image(Shell.LEFT,y,Shell.RIGHT-Shell.LEFT,2,nil,Shell.LINE) end
        v.foot=b.text(Shell.LEFT,2000,'','status',THEME.dim,nil,{wrap=HINT_X-Shell.LEFT-80})
        local empty={}
        for i,h in ipairs(def.hints) do empty[i]={h.key,''} end
        v.hints=b.hints(HINT_X+(3-#empty)*HINT_STEP,HINT_Y,HINT_STEP,empty)
        return v
    end
    -- An image's texture from the keep, once a build: true once it has it.
    local function paint(a,p)
        if a.path==p then return true end
        if not keep.serves(p) then return false end
        local t=keep.get(p)
        if t and a.img.texture(t) then a.path=p return true end
        if not told[p] then told[p]=true; log(def.name..': no texture '..p) end
        return false
    end
    -- An image of art() shown in a tint, or clear: also while it has no texture yet.
    function self.lit(a,on,tint) a.img.tint(on and a.on and (tint or THEME.white) or THEME.clear) end
    -- An image with one of SBO's drawings (pictures.lua's texture, nil: none yet) in a tint, or clear.
    function self.drawing(a,t,tint)
        if t and a.of~=t then a.of=a.img.texture(t) and t or nil end
        a.img.tint(t and a.of==t and tint or THEME.clear)
    end
    -- Every texture of a view the keep serves now.
    function self.paint(v) for _,a in ipairs(v.art) do a.on=paint(a,Art.frame(a.key)) end end
    -- What each draw starts with: the textures, the title, the footer and the key hints.
    function self.head(v,title,foot,labels)
        self.paint(v)
        for _,s in ipairs(v.shades) do self.lit(s,true,Shell.DARK) end
        self.lit(v.dots,true,THEME.beta)
        v.title.set(title); v.foot.set(foot)
        local specs,x={},HINT_X+(3-#labels)*HINT_STEP
        for i,label in ipairs(labels) do
            specs[i]=Parts.hint(x+(i-1)*HINT_STEP,HINT_Y,label,def.hints[i][1],def.hints[i][2])
        end
        P.sync(hint_parts,def.group,specs,#labels)
        for i,label in ipairs(labels) do
            local game=kit.alive(hint_parts[i])
            v.hints[i].set(game and '' or label)
            v.hints.icons[i].show(not game and not def.hints[i].bare)
        end
    end
    -- The painting: what the screen wants and has. It fades out when another one is wanted, then in once that one is in
    -- memory.
    local pic={alpha=0}
    function self.painting(class)
        local p,scale=Art.painting(class)
        if pic.path~=p then pic.path,pic.scale,pic.at,pic.from=p,scale,now(),nil end
    end
    local function pictures(v)
        local alpha
        if pic.path and pic.shown==pic.path and pic.view==v then
            pic.from=pic.from or now()
            alpha=math.min(1,(now()-pic.from)/Shell.FADE)
        else
            alpha=math.max(0,pic.alpha-(now()-(pic.last or now()))/Shell.FADE*2)
            if pic.path and pic.missing~=pic.path and now()-pic.at>=Shell.REST and now()>=(pic.poll or 0) then
                pic.poll=now()+Shell.POLL
                local t=o.load(pic.path)
                if t==nil then
                    pic.missing=pic.path
                    log(def.name..': not on this PC: '..pic.path)
                elseif t and alpha<=0 then
                    for _,a in ipairs(v.big) do a.img.texture(a.scale==pic.scale and t or nil) end
                    pic.shown,pic.view,pic.drawn_scale,pic.from=pic.path,v,pic.scale,now()
                end
            end
        end
        pic.last=now()
        if alpha==pic.alpha and pic.drawn==v then return end
        pic.alpha,pic.drawn=alpha,v
        for _,a in ipairs(v.big) do
            local on=pic.view==v and a.scale==pic.drawn_scale and alpha>0
            a.img.tint(on and {R=a.light,G=a.light,B=a.light,A=alpha} or THEME.clear)
        end
    end
    local function fade(a) for _,g in ipairs(def.groups) do kit.fade(g,a) end end
    local function hide(keep) -- keep: the painting too.
        anim=nil
        for _,g in ipairs(def.groups) do kit.show(g,false) end
        fade(1)
        if keep or not pic.view then return end
        for _,a in ipairs(pic.view.big) do a.img.tint(THEME.clear); a.img.texture(nil) end
        pic.shown,pic.view,pic.alpha=nil,nil,0
    end
    function self.is_open() return open end
    -- The view while the screen is open and up, else nil.
    function self.view() return open and kit.view(def.group) or nil end
    -- Why the screen cannot open now, nil when it can: busy (another SBO screen) or off (the kit).
    function self.barred()
        if o.busy() then return 'busy' end
        if kit.off() or not kit.view(def.group) then return 'off' end
    end
    -- under: whole at once, below the other screen, which fades out over it.
    function self.show(under)
        open,back_at=true,nil
        fade(under and 1 or 0)
        anim=not under and {at=now(),open=true} or nil
        kit.show(def.group,true)
        kit.input(true,def.group,true,true)
        kit.sound('open')
        log(def.name..': open')
    end
    -- at_once: hidden now (sbo off, the view gone), else after the close's fade. under: it stays below the other
    -- screen, which holds the input by now, until that one's fade in is over.
    function self.close(why,at_once,under)
        if not open then return end
        open=false
        for i in ipairs(def.hints) do kit.drop(hint_parts[i]); hint_parts[i]=nil end
        if at_once then hide() else anim={at=now(),under=under} end
        if not under then kit.sound('close') end
        back_at=now()+Shell.BACK
        log(def.name..': closed'..(why and ': '..why or ''))
    end
    -- sbo off: closed, the input back at once.
    function self.stop()
        self.close('stopped',true)
        if anim then hide() end
        back_at=nil
        kit.input(false,def.group)
    end
    -- Every 250 ms: the input back once due; while open, the guards. True when the screen draws.
    function self.tick()
        if back_at and now()>=back_at then back_at=nil end
        -- Asked at each tick, as ui/kit/hub.lua does: with no player controller (a map change) the kit gives nothing
        -- back.
        if not (open or back_at) then kit.input(false,def.group) end
        if not open then return false end
        if kit.off() or not kit.view(def.group) then self.close('its view went',true) return false end
        local fight=o.fighting()
        if fight or o.away() then
            self.close(fight and 'a fight' or 'a cutscene or EVE down')
            o.say(function(w) return def.why(w,fight) end)
            return false
        end
        -- The host's join question (online/session/join.lua) took the input over this screen, then gave it to the game.
        if not kit.holding() then kit.input(true,def.group,true,true) end
        return true
    end
    -- Each frame: the fade and the painting. The view every HOVER s once the mouse moved, for what the mouse is over.
    local hover_at,mouse_x,mouse_y=0,nil,nil
    function self.frame()
        if anim then
            local secs=anim.open and Shell.OPEN or anim.under and Shell.OPEN+0.05 or Shell.CLOSE
            local p=math.min(1,(now()-anim.at)/secs)
            local e=1-(1-p)^2 -- Fast first, settling.
            if not anim.under then fade(anim.open and e or 1-e) end
            if p>=1 then if anim.open then anim=nil else hide(anim.under) end end
        end
        local v=(open or anim) and kit.view(def.group)
        if not v then return nil end
        pictures(v)
        if not open or now()<hover_at then return nil end
        hover_at=now()+Shell.HOVER
        local x,y=kit.pointer()
        if x==mouse_x and y==mouse_y then return nil end
        mouse_x,mouse_y=x,y
        return v
    end
    return self
end
return Shell
