-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The characters' wiring (characters/wiring.lua) with the Steam link: M.characters.tick runs wear's tick, then the
-- stage's; M.characters.stop gives EVE's look back on the menu stage, then leaves it, then runs wear's stop; the stage's
-- DLL calls go through package.loadlib on the mod folder's StellarBladeOnline.dll; a new Lua load whose first tick
-- finds the stage still entered leaves it. The character creator's export, uses, guards and its place in the tick and
-- the stop. Each part of the tick runs in its own M.guarded: an error in the stage's still runs the creator's. A
-- refused open from the Online page says its ui/text notice.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={GetPlayer=function() return nil end}
local order={}
local Wear=require('characters.wear')
local wear_new=Wear.new
Wear.new=function(o)
    local w=wear_new(o)
    w.tick=function() order[#order+1]='wear tick' end
    w.stop=function() order[#order+1]='wear stop' end
    w.sword=function() order[#order+1]='sword' end
    return w
end
-- The face hook and its rule as the wiring makes them (plan C's switch, S19).
local Face=require('characters.face')
local face_new,rule_new=Face.new,Face.rule
local face_o,rule
Face.new=function(o) face_o=o; return face_new(o) end
Face.rule=function(o) rule=rule_new(o); return rule end
-- Online (true: today's wear, the cases below until S19's) or Coop; the save files the title reads.
local online,saves=true,nil
local Stage=require('characters.stage')
local stage_new=Stage.new
Stage.new=function(o)
    local st=stage_new(o)
    local off=st.off
    st.off=function() order[#order+1]='restore'; return off() end
    return st
end
local answer={state=1,leave=6}
local dlls,raise,errors={},nil,{}
package.loadlib=function(dll,name)
    dlls[#dlls+1]=dll
    local which=name:match('^sbo_stage_(%a+)$')
    if not which then return nil,'not exported' end
    return function(...)
        assert(select('#',...)==8,name..': 8 arguments')
        order[#order+1]=which
        if raise==which then error(name..' raised') end
        return table.unpack({...},1,answer[which])
    end
end
local stores={} -- The names of the files asked through link.store.
local function store(name) stores[name]=true; return {save=function() return true end,load=function() end,clear=function() end} end
local function wired()
    order={}
    -- main/frame.lua's M.guarded: the error's name in errors, nothing given back.
    local M={off_modules={},folder='C:\\SB\\Mods\\StellarBladeOnline',print=function() end,tell=function() end,
        guarded=function(name,f,...)
            local ok,a,b=pcall(f,...)
            if ok then return a,b end
            errors[#errors+1]=name
        end,
        link={store=store,status=function() end,mode=function() return 'none' end,saves=function() return saves end,
            read_file=function() end,write_file=function() return true end},
        closet={worn=function() end},wear={worn=function() end},online=function() return online end}
    require('characters.wiring').new(M)
    return M
end
-- A new Lua load with the stage entered (state on) and no creator open: the first tick leaves it, after wear's tick.
local M=wired()
M.characters.tick()
assert(table.concat(order,',')=='wear tick,state,leave',table.concat(order,','))
assert(dlls[1]=='C:\\SB\\Mods\\StellarBladeOnline\\StellarBladeOnline.dll',tostring(dlls[1]))
order={}
M.characters.tick()
assert(table.concat(order,',')=='wear tick','Left: wear tick only')
-- sbo off: EVE's look back on the stage, the leave, then wear's stop.
M=wired()
M.characters.stop()
assert(table.concat(order,',')=='restore,leave,wear stop',table.concat(order,','))
-- A leave answered wait at sbo off: wear's stop still runs (the DLL's sbo_tick finishes the leave).
answer.leave=7
M=wired()
M.characters.stop()
assert(table.concat(order,',')=='restore,leave,wear stop',table.concat(order,','))
-- Idle at the first tick: no leave.
answer.state=8
M=wired()
M.characters.tick()
assert(table.concat(order,',')=='wear tick,state',table.concat(order,','))
-- The character creator: exported as character_creator, built at main/ui.lua's step creator (with the Steam link).
-- characters' uses names each module its late reads reach. The guards read M and are fed to the model: the first that
-- fails refuses the open with its why; a lobby without arrival_held holds nothing. The wrapped tick runs the creator's
-- tick after the stage's; the wrapped stop runs the creator's stop first.
local W=require('characters.wiring')
assert(table.concat(W.uses,',')=='closet,eve,fight.gunmode,online.modes.race,online.mmo,online.lobby',
    table.concat(W.uses,','))
assert(table.concat(W.exports,',')
    =='characters,character_creator,character_look,character_block,character_roster,character_take,character_title,'
    ..'character_frame,character_stage_body,character_stage_off,character_stage_beside',
    table.concat(W.exports,','))
-- character_take: the title's Online flow hands over the slot's character to the arrival (characters/arrival.lua's
-- take): a roster id or eve is taken, any other id refused.
do
    local id=require('characters.roster').list[1]
    local ok,why=M.character_take('no_such_row')
    assert(ok==false and why=='no character of this mod: no_such_row',tostring(why))
    assert(M.character_take(id)==true and M.character_take('eve')==true)
end
-- character_roster: EVE first, then each roster row's id and name, in the roster's order (online.entry's create
-- screen lists them).
do
    local list,Roster=M.character_roster(),require('characters.roster')
    assert(list[1].id=='eve' and list[1].name=='EVE' and #list==#Roster.list+1)
    for i,id in ipairs(Roster.list) do assert(list[i+1].id==id and list[i+1].name==Roster.get(id).name) end
end
local U,Player=require('core.unreal'),require('core.player')
local her,engaged_of,player_of=U.her,Player.engaged,package.loaded.UEHelpers.GetPlayer
local eve={battle=false,seq=false}
eve.IsBattle=function() return eve.battle end
eve.IsAttachedToLevelSequenceWithoutPlayable=function() return eve.seq end
local present,near=true,false
U.her=function(p) return p end
Player.engaged=function(e,cm) assert(e==eve and cm==3000); return near end
package.loaded.UEHelpers.GetPlayer=function() return present and eve or nil end
answer.state,answer.enter=8,1
M=wired()
local status,match,photo,paused,screen,holder='',nil,'0',false,nil,nil
local held,busy=false,{}
local held_menu=false -- A game menu held while the world runs (no_pause: kit.menu_held).
local kit={add=function() end,view=function() end,off=function() return false end,ready=function() return true end,
    show=function() end,move=function() end,sound=function() end,input=function(on,who) holder=on and who or nil end,
    holding=function(who) return holder~=nil and (who==nil or holder==who) end,paused=function() return paused end,
    menu_held=function() return held_menu end}
M.kit,M.hud_shown,M.photo_state=kit,true,function() return photo end
M.link.status=function() return status end
M.link.match=function() return match end
M.link.me=function() return 'Nine' end
M.open_screen=function() return screen end
M.sbo={in_lobby=function() return false end}
M.realm={name_state=function() end,state=function() return {joined=false} end,look=function() return true end}
M.words=function() return require('ui.text').en end
M.riding=function() return busy.bike end
M.doro={active=function() return busy.doro end}
M.gun={out=function() return busy.rifle end}
M.emote={active=function() return busy.emote end}
M.wear={worn=function() return busy.wear end}
local stored=nil
M.link.store=function() return {save=function() return true end,load=function() return stored end,
    clear=function() end} end
W.build.creator(M,{})
local C=M.character_creator
local Mc=M -- The build's M, for the Online page row below.
local function refused(why)
    local ok,line=C.open(2)
    assert(ok==false and line==why and not C.is_open(),tostring(line))
end
M.hud_shown=false; refused('the character creator opens in the game world only'); M.hud_shown=true
present=false; refused('EVE is not in the world yet'); present=true
status='theater=intro'; refused('a cutscene plays'); status='theater=none'
eve.seq=true; refused('a cutscene plays'); eve.seq=false
photo='1'; refused('the photo mode is on'); photo='0'
paused=true; refused('the game is paused or shows one of its screens'); paused=false
held_menu=true; refused('the game is paused or shows one of its screens'); held_menu=false
eve.battle=true; refused('EVE is in a fight'); eve.battle=false
near=true; refused('EVE is in a fight'); near=false
busy.rifle=true; refused('the rifle is out: put it away first'); busy.rifle=nil
busy.bike=true; refused('EVE rides the bike: bike_key gets her off'); busy.bike=nil
match={}; refused('a match is on'); match=nil
screen={}; refused('another screen of ours is open'); screen=nil -- No arrival_held yet (M9 adds it): not held.
M.sbo.arrival_held=function() return held end
held=true; refused('the lobby arrival is on'); held=false
M.off_modules['online.lobby']=true; held=true
screen={}; refused('another screen of ours is open'); screen=nil
holder='menu'; refused('another panel of ours has the game\'s input'); holder=nil
-- Every guard passes (the lobby off holds nothing): open on the Character tab, the screen's group holding the input.
local ok,line=C.open(2)
assert(ok and C.is_open() and holder=='character_creator',tostring(line))
M.off_modules['online.lobby']=nil; held=false
-- The Online flow's creator: refused while the in-game one is open.
local T=M.character_title
local got='none'
ok,line=T.open({slot=2,first_time=true,keep=true,done=function(r) got=r or false end,where=function() return true end})
assert(not ok and line=='the character creator is open',tostring(line))
-- The Online map (online.entry's flow owns SB's menu stage there): enter, state and leave are the DLL's own stage calls;
-- open with o.where as its guard, the stage through the DLL; o.keep: a close leaves the stage entered.
C.close()
answer.leave=6
M.characters.tick()
order={}
assert(T.enter()==true and table.concat(order,',')=='enter',table.concat(order,','))
answer.state=1
assert(T.state()=='on')
local where_ok=false
local function mopen()
    M.at_title=false
    return T.open({slot=1,first_time=false,keep=true,done=function(r) got=r or false end,
        where=function() return where_ok,'not on the Online map' end})
end
ok,line=mopen()
assert(not ok and line=='not on the Online map' and not T.is_open(),tostring(line))
where_ok=true
order={}
ok,line=mopen()
assert(ok and T.is_open() and table.concat(order,','):find('enter'),table.concat(order,','))
order={}
T.close()
assert(got==false and not T.is_open() and not table.concat(order,','):find('leave'),'keep: no leave: '..table.concat(order,','))
order={}
T.leave()
assert(table.concat(order,','):find('leave'),'The flow leaves the stage itself: '..table.concat(order,','))
-- The next in-game open takes the in-game model again (no release call on the map).
ok,line=C.open(2)
assert(ok and not T.is_open() and C.is_open(),tostring(line))
C.close()
M.characters.tick()
-- hold: while its f answers true no in-game creator opens (the arrival's checks read the same guard).
local holding=true
T.hold(function() return holding end)
refused('the Online flow holds the menu stage')
holding=false
answer.state=8
ok,line=C.open(2)
assert(ok,tostring(line))
M.character_creator={tick=function() order[#order+1]='creator tick' end,
    stop=function() order[#order+1]='creator stop' end}
order={}
M.characters.tick()
assert(table.concat(order,',')=='wear tick,state,creator tick',table.concat(order,','))
-- The stage's tick raises (its first tick's state call, in a new Lua load): the creator's tick still runs.
local creator=M.character_creator
raise,errors='state',{}
M=wired()
M.character_creator=creator
M.characters.tick()
assert(table.concat(order,',')=='wear tick,state,creator tick' and table.concat(errors,',')=='characters stage',
    table.concat(order,',')..' / '..table.concat(errors,','))
raise=nil
order={}
M.characters.stop()
assert(table.concat(order,',')=='creator stop,restore,leave,wear stop',table.concat(order,','))
-- The look hand-over: character_look() is the worn row's look (0 for EVE); the tick gives it to the realm at its first
-- tick (the native part may hold an earlier Lua load's look), then at each change only, again after a refused ask;
-- none while online.mmo is off.
answer.state=8
M=wired()
-- character_frame: wear's frame (EVE's sword in her hair), then the stage's (fit mode, the fit probe), run by
-- main/frame.lua each frame, each in its own M.guarded: an error in wear's still runs the stage's.
do
    local frames={}
    local wear_frame=Wear.new
    Wear.new=function(o)
        local w=wear_frame(o)
        w.frame=function() frames[#frames+1]='wear'; error('sword') end
        return w
    end
    local stage_frame,given=Stage.new,nil
    Stage.new=function(o)
        given=o
        local st=stage_frame(o)
        st.frame=function() frames[#frames+1]='stage' end
        st.body=function(studio) return studio=='studio' and 'follower' or nil end
        st.look_gone=function(studio,empty) return studio..' '..tostring(empty) end
        st.beside=function(studio,mesh,mats) return {studio..' '..mesh..' '..mats[1]} end
        return st
    end
    errors={}
    local F=wired()
    Wear.new,Stage.new=wear_frame,stage_frame
    F.character_frame()
    assert(table.concat(frames,',')=='wear,stage' and errors[1]=='characters frame',table.concat(frames,','))
    -- character_stage_body: the stage's body, the follower the closet's studio dresses in fit mode.
    assert(F.character_stage_body('studio')=='follower' and F.character_stage_body('other')==nil)
    -- character_stage_off: the stage's look_gone, asked by the closet's off.
    assert(F.character_stage_off('studio',true)=='studio true')
    -- character_stage_beside: the stage's beside, what the closet's warm asks async with a look's own assets.
    assert(F.character_stage_beside('studio','mesh',{'mat'})[1]=='studio mesh mat')
    -- The stage's menu(): SB's menu pauses the game (the kit's paused(true)); false with no kit.
    assert(given.menu()==false,'No kit: no menu')
    F.kit={paused=function(always) return always==true end,menu_held=function() return false end}
    assert(given.menu()==true,"The kit's paused(true)")
    -- SB's menu held while the world runs (no_pause: kit.menu_held) is SB's menu too.
    F.kit={paused=function() return false end,menu_held=function() return true end}
    assert(given.menu()==true,"The kit's menu_held()")
    F.kit.menu_held=function() return false end
    assert(given.menu()==false,'Neither')
    errors={}
end
-- Without the Steam link: character_frame runs the stage's frame (the fit probe) alone.
do
    local frames={}
    local stage_frame=Stage.new
    Stage.new=function(o)
        local st=stage_frame(o)
        st.frame=function() frames[#frames+1]='stage' end
        return st
    end
    local M0={off_modules={},print=function() end,tell=function() end,guarded=function(_,f,...) return f(...) end,
        closet={worn=function() end},wear={worn=function() end}}
    require('characters.wiring').new(M0)
    Stage.new=stage_frame
    assert(M0.characters==nil)
    M0.character_frame()
    assert(table.concat(frames,',')=='stage','No link: the stage frame alone: '..table.concat(frames,','))
end
M.link.status=function() return '' end
local worn,looks,ask_ok=nil,{},true
M.characters.worn=function() return worn end
M.realm={state=function() return {joined=false} end,look=function(n) looks[#looks+1]=n; return ask_ok end}
assert(M.character_look()==0)
worn='kaya'
assert(M.character_look()==3)
worn=nil
M.characters.tick(); M.characters.tick()
assert(table.concat(looks,',')=='0','EVE: 0 once, at the first tick')
worn='lily_yorha'
ask_ok=false
M.characters.tick()
ask_ok=true
M.characters.tick(); M.characters.tick()
assert(table.concat(looks,',')=='0,17,17',table.concat(looks,','))
worn=nil
M.off_modules['online.mmo']=true
M.characters.tick()
M.off_modules['online.mmo']=nil
M.characters.tick(); M.characters.tick()
assert(table.concat(looks,',')=='0,17,17,0',table.concat(looks,','))
M.character_creator=C
C.stop()
assert(not C.is_open() and holder==nil,'sbo off: closed, the input given back')
-- The Online page's row (character_block, main/input.lua lists it): the stored pick's name, EVE when none is stored.
-- Its press answers ok and a function, run once SB's menu closed: the creator on its Character tab. A refused open
-- says its why on screen.
local en=require('ui.text').en
local t=en.characters.creator
local b=Mc.character_block(en)
assert(b.id=='character' and b.label==t.head and #b.rows==1 and b.rows[1].text==t.character
    and b.rows[1].shown=='EVE' and b.rows[1].desc==t.change and t.change~=nil,tostring(b.rows[1].shown))
stored='eve'; assert(Mc.character_block(en).rows[1].shown=='EVE')
stored='kaya'; assert(Mc.character_block(en).rows[1].shown=='Kaya')
stored='lily_yorha'
local row=Mc.character_block(en).rows[1]
assert(row.shown=='Lily (YoRHa No.9 Type S)',row.shown)
local tabs,told={},{}
Mc.character_creator={open=function(tab,at) tabs[#tabs+1]=tab; return C.open(tab,at) end}
Mc.tell=function(build) told[#told+1]=build(en) end
local pressed,note,run=row.press(1)
assert(pressed==true and note==nil and type(run)=='function' and #tabs==0,'Nothing opens before the close')
run()
assert(tabs[1]==2 and C.is_open() and holder=='character_creator' and #told==0,tostring(told[1]))
C.stop()
Mc.hud_shown=false
run()
assert(not C.is_open() and told[1]==t.later,tostring(told[1]))
Mc.hud_shown=true
answer.enter=4 -- No menu stage in this map (Ending_P).
run()
assert(not C.is_open() and told[2]==t.no_stage,tostring(told[2]))
-- SB still leaves the stage as its menu closes: asked again at each tick, a notice after 3 s only.
local clock,now=os.clock,os.clock()
os.clock=function() return now end
answer.enter=3
run()
assert(not C.is_open() and #told==2,'busy: no notice yet')
answer.enter=1; now=now+0.25; Mc.characters.tick()
assert(C.is_open() and #told==2,'open once SB left the stage')
C.stop(); Mc.characters.tick()
assert(not C.is_open(),'asked no more once open')
answer.enter=3
run(); now=now+3; Mc.characters.tick()
assert(not C.is_open() and told[3]==t.busy,tostring(told[3]))
Mc.characters.tick(); assert(#told==3,'one notice')
os.clock=clock
answer.enter=1
U.her,Player.engaged,package.loaded.UEHelpers.GetPlayer=her,engaged_of,player_of

-- Plan C's switch (S19) in Coop: no wear tick (her sword found each tick instead), the cut swap asked on once a Lua
-- load; a body event re-puts nothing (Online: today's re-put); the face hook's rule says what is worn, so worn(),
-- the stage's worn() and character_look() follow it, with no look 0 at a load's re-dress; sbo off equips nothing over
-- one of SB's suits, gives back what the hook changed, releases the size claim, asks the swap off and drops the hook.
do
    local swaps,hooked,looks,reput,offs={},{},{},0,0
    local loadlib=package.loadlib
    package.loadlib=function(dll,name)
        if name:match('^sbo_char_cut_') then return function(...) swaps[#swaps+1]=name; return 1 end end
        return loadlib(dll,name)
    end
    local Size=require('characters.size')
    local size_new=Size.new
    Size.new=function()
        local z=size_new()
        z.apply=function() swaps[#swaps+1]='claim'; return true,'claimed' end
        z.restore=function() swaps[#swaps+1]='release'; return true,'released' end
        return z
    end
    local given
    local stage_new2=Stage.new
    Stage.new=function(o) given=o; return stage_new2(o) end
    RegisterHook=function(path,f) hooked[path]=f end
    online,saves=false,{saves='coop'}
    -- The rows in and EVE in the world, for the title check below (the Coop block's gate).
    local Rows=require('characters.rows.rows')
    local rows_new=Rows.new
    Rows.new=function(o) local r=rows_new(o); r.ok=function() return true end; return r end
    local C=wired()
    Rows.new=rows_new
    Stage.new=stage_new2
    C.realm={state=function() return {joined=false} end,look=function(n) looks[#looks+1]=n; return true end}
    C.link.read_file=function() return 'slot=2 id=lily_stargazer row=lily_stargazer worn=SBOChar_lily_stargazer suit=BS_37\n' end
    -- The title with the coop saves on (slot=none): no one-time read and no store write before a coop save loads.
    local writes,write_file=0,C.link.write_file
    C.link.write_file=function(...) writes=writes+1; return write_file(...) end
    C.link.status=function() return 'slot=none index=2 x' end
    local player_her=Player.her
    Player.her=function() return {} end
    C.characters.tick()
    Player.her=player_her
    assert(writes==0,'The title: the store untouched, the read once kept for the coop load')
    C.link.write_file=write_file
    C.link.status=function() return 'slot=coop index=2 x' end
    C.characters.event=function() reput=reput+1 end
    order={}
    C.characters.tick(); C.characters.tick()
    local said=table.concat(order,',')
    assert(not said:find('wear tick') and said:find('sword'),'Coop: no wear tick, the sword each tick: '..said)
    assert(table.concat(swaps,',')=='sbo_char_cut_on','The swap asked on once: '..table.concat(swaps,','))
    -- The Tachy cut on the coop save only (review N1): SB's own save 2 and Online index 2 must not take coop slot 2's row.
    local TACHY='/Game/Art/Character/PC/CH_P_EVE_10/CH_P_EVE_10.CH_P_EVE_10'
    assert(face_o.tachy_cut(TACHY)=='/Game/Art/Character/SBO/LilyCuts/all/CH_P_EVE_10.CH_P_EVE_10','Coop: the row\'s Tachy cut')
    saves,C.link.status={saves='main'},function() return 'slot=main index=2 x' end
    assert(face_o.tachy_cut(TACHY)==nil,'SB\'s own save: no Tachy cut on plain EVE')
    saves,C.link.status={saves='online'},function() return 'slot=online index=2 x' end
    assert(face_o.tachy_cut(TACHY)==nil,'Online: no Tachy cut')
    saves,C.link.status={saves='coop'},function() return 'slot=coop index=2 x' end
    -- Body events: in Coop the size claim at SB's dress and no re-put; in Online today's re-put and no claim.
    local CUT='/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_09.CH_P_EVE_09'
    face_o.body(0,CUT,{})
    assert(reput==0 and swaps[#swaps]=='claim','Coop: the claim for the cut, no re-put')
    online=true
    face_o.body(0,CUT,{})
    assert(reput==1 and swaps[#swaps]=='claim' and #swaps==2,'Online: today\'s re-put')
    -- The rule gets Coop's events only: a cut's event in Online changes nothing.
    local n=7000
    local function obj(full,fields)
        n=n+1
        local id,o=n,fields or {}
        o.type=function() return 'UObject' end
        o.IsValid=function() return true end
        o.GetAddress=function() return id end
        o.GetFullName=function() return full end
        return o
    end
    local function pawn() return obj('P /x.y',{Mesh=obj('C /x.y:Mesh'),Mesh_Face=obj('C /x.y:Mesh_Face')}) end
    local p=pawn()
    face_o.rule.event(p,0,CUT)
    online=false
    assert(C.characters.worn()==nil and rule.worn()==nil,'Online: the rule sees nothing')
    face_o.rule.event(p,0,CUT)
    assert(C.characters.worn()=='lily_stargazer' and given.worn()=='lily_stargazer',
        'Coop: worn() and the stage follow the hook after her cut\'s event')
    -- The stage follows SB's equipment in Coop (review of her test, D2): an SBOChar_ item in slot 5 goes on at SB's
    -- rebuild of the stage before the world's dress (SB's menu pauses it); an EVE suit there: the coop slot's Lily row;
    -- slot 5 unread: the hook's; Online: the wear's. sbo_char_items gives one character a call (characters/sb.lua).
    local items
    local zeros={}
    for i=1,129 do zeros[i]=0 end
    local with=package.loadlib
    package.loadlib=function(dll,name)
        if name~='sbo_char_items' then return with(dll,name) end
        local i=0
        return function()
            if not items then return end
            i=i+1
            if i>#items then i=0; return 0 end
            return table.unpack(zeros,1,items:byte(i)+1)
        end
    end
    local held=string.rep('11',#require('characters.sb').ids())
    items='SBOChar_tachy '..held
    assert(given.worn()=='tachy' and C.characters.worn()=='lily_stargazer','Slot 5 SBOChar_tachy: Tachy on the stage')
    items='BS_37 '..held
    assert(given.worn()=='lily_stargazer','An EVE suit in slot 5: the coop slot\'s Lily row')
    items=nil
    assert(given.worn()=='lily_stargazer','Slot 5 unread: the hook\'s')
    online,items=true,'SBOChar_tachy '..held
    assert(given.worn()==C.characters.worn() and given.worn()~='tachy','Online: the wear\'s')
    online,items,package.loadlib=false,nil,with
    C.characters.tick()
    -- A load's re-dress (a new EVE, the same cut): still her look, never 0.
    face_o.rule.event(pawn(),0,CUT)
    C.characters.tick()
    assert(table.concat(looks,',')=='0,12','EVE first, then her look once, no 0 at the re-dress: '..table.concat(looks,','))
    face_o.rule.event(p,0,'/Game/Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09.CH_P_EVE_09')
    assert(C.characters.worn()==nil and C.character_look()==0,'Plain EVE: none worn')
    -- sbo off: what the hook changed given back, the claim released, the swap asked off, the hook dropped.
    local real_off=rule.off
    rule.off=function() offs=offs+1; return real_off() end
    face_o.hook('X',function() reput=reput+10 end)
    hooked.X({})
    assert(reput==11,'The hook runs while on')
    -- The module off (main/loader.lua's off_modules, review F9): the hook drops SB's calls, so the rule writes
    -- nothing. The stop below runs with the module off too: the swap asked off, the claim released.
    C.off_modules['characters']=true
    hooked.X({})
    assert(reput==11,'Module off: the hook dropped')
    C.off=true
    C.characters.stop()
    hooked.X({})
    assert(reput==11 and offs==1,'sbo off: the hook dropped, the rule\'s give-back ran')
    -- The swap is asked off before front's stop (review F5): its equip of slot 5 then dresses SB's suit.
    assert(table.concat(swaps,','):find('claim,sbo_char_cut_off,release$'),table.concat(swaps,','))
    package.loadlib,Size.new=loadlib,size_new
end
-- The pick and the one-time read ask characters/wear.lua for a mesh missing on this PC. The face rule keeps what it
-- changed in a file of its own (a Lua reload gives it back).
do
    local Front,Slots=require('characters.front'),require('characters.slots')
    local front_new,slots_new=Front.new,Slots.new
    local front_o,slots_o
    Front.new=function(o) front_o=o; return front_new(o) end
    Slots.new=function(o) slots_o=o; return slots_new(o) end
    wired()
    Front.new,Slots.new=front_new,slots_new
    assert(front_o.missing==Wear.missing and slots_o.missing==Wear.missing and Wear.missing~=nil)
    assert(stores['sbo-character-face.txt'],'The face rule\'s file')
end
-- EVE picked (the creator's Confirm, the arrival's take) while a character's files still load: that one is taken off
-- too. Nothing is called when none is on and none loads.
do
    local made,Creator,Arrival={},require('characters.ui.creator'),require('characters.arrival')
    local creator_new,arrival_new=Creator.new,Arrival.new
    Creator.new=function(o) if not o.title then made[#made+1]=o end; return creator_new(o) end
    Arrival.new=function(o) made[#made+1]=o; return arrival_new(o) end
    M=wired()
    M.kit=kit
    W.build.creator(M,{})
    Creator.new,Arrival.new=creator_new,arrival_new
    assert(#made==2)
    local loading,offs=nil,0
    online=true -- Today's path: a coop save takes her off through SB's equipment.
    M.characters.worn=function() end
    M.characters.loading=function() return loading end
    M.characters.off=function() offs=offs+1; return true,'No character is worn.' end
    for _,o in ipairs(made) do o.off() end
    assert(offs==0)
    loading='raven_47'
    for _,o in ipairs(made) do o.off() end
    assert(offs==2,offs)
end
print('characters_wiring_test ok')
