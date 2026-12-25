-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/wiring.lua through main.lua (fixture.lua): the module is on, its exports are set, sbo raid is a word.
-- Without SP the page has no title, the kiosk no hint and a tick goes through. Then a kill and a god spot end to end.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(state,list)
    M=state
    local there=false
    for _,name in ipairs(list) do there=there or name=='story.escalation' end
    if not there then list[#list+1]='story.escalation' end
    return run(state,list)
end
-- The gap rule's rows (zones/gap_rows.lua, which has its own test): in and read back once rows_in is true.
local rows_in,row_ticks,rows_by,rows_raise=false,0,nil,false
local GapRows=require('world.raids.zones.gap_rows')
package.loaded['world.raids.zones.gap_rows']={new=function(o)
    rows_by=o
    return {title='the rows\' title',tick=function(off)
        if rows_raise then error('no rows today') end
        assert(not off==not M.off) row_ticks=row_ticks+1
    end,ready=function() return rows_in end}
end}
-- What the raid flow (raid.lua, which has its own test) pays through.
local Raid,raid_sp=require('world.raids.raid'),nil
local raid_new=Raid.new
Raid.new=function(o) raid_sp=o.sp return raid_new(o) end
local Trip,trip_of=require('world.raids.online.trip'),nil
local trip_new=Trip.new
Trip.new=function(o) trip_of=o return trip_new(o) end
load_main(true)
assert(M.raid.title=='the rows\' title')
assert(not M.off_modules['world.raids'],'world.raids is off')
assert(M.raid~=Loader.STUB and M.raid_page~=Loader.STUB and M.raid_kiosk~=Loader.STUB)
for _,k in ipairs({'tick','go','leave','state','status','tier'}) do
    assert(type(rawget(M.raid,k))=='function','raid.'..k..' is not a function')
end
for _,k in ipairs({'hint','press'}) do
    assert(type(rawget(M.raid_kiosk,k))=='function','raid_kiosk.'..k..' is not a function')
end
assert(type(M.commands.raid)=='function','sbo raid is not a word')
assert(M.raid_page.title({raids={title='Raid bosses'}})==nil and M.raid_kiosk.hint()==nil)
-- The map icons through world.areas' area_open: off the Online save all 12 (zones/icons_test checks closed areas).
assert(not M.off_modules['world.areas'] and not M.online() and #M.raid_icons()==12)
M.raid.tick()
assert(M.raid.state().phase=='idle' and row_ticks>0)
-- The real rows are asked at the title without one raid line of SP, once the class tools' rows are in.
local notes={}
rows_by.log=function(m) notes[#notes+1]=m end
local UE,found=require('UEHelpers'),StaticFindObject
local player=UE.GetPlayer
UE.GetPlayer,StaticFindObject=function() end,function() end -- The title: no EVE. No table to find either.
rows_by.status=function() return 'raidgap=off\n' end
local real,class_rows,ready=GapRows.new(rows_by),M.class_rows,false
M.class_rows={ready=function() return ready end}
real.title(true,true); assert(#notes==0,notes[1])
ready=true; real.title(true,true)
assert(notes[1] and notes[1]:find('rows asked before any save loads',1,true),notes[1])
M.class_rows=class_rows
UE.GetPlayer,StaticFindObject=player,found
-- main/pass.lua hands the rows the title and whether the save files are the coop ones.
local titles={}
M.raid.title=function(shown,coop) titles[#titles+1]={shown,coop} end
at_title,saves_info=true,{saves='coop'}
quarter()
assert(#titles==1 and titles[1][1]==true and titles[1][2]==true)
saves_info={saves='main'}
quarter()
assert(#titles==2 and titles[2][1]==true and titles[2][2]==false)
at_title,saves_info=false,{}
-- tier: the tier of the boss that is up on the native raid line, whichever flow asked for it; nil else
assert(M.raid.tier()==nil)
local was=status_text
status_text=was..'raid=up why=none tier=5 guid=9 hp=100 killer=0 by=0 world=1 guid2=0 asks=1\n'
assert(M.raid.tier()==5)
status_text=was..'raid=killed why=none tier=5 guid=9 hp=0 killer=1 by=1 world=1 guid2=0 asks=1\n'
assert(M.raid.tier()==nil)
status_text=was
-- the gap rule through core/effect.lua: the test boss two tiers above EVE. No row is asked before
-- the raidgap batch is in and read back, none without EVE's GUID, then the three rows of that gap; nothing while closed
local Effect,asked=require('core.effect'),{}
local target='no EVE in the world'
Effect.target=function() if target then return nil,target end return 77,'pc' end
Effect.apply=function(pc,guid,id) asked[#asked+1]=pc..' '..guid..' '..id end
FindAllOf=function() return nil end -- no boss bar and no SBCharacter in this world
local status='slot=coop index=1 marker=none saves=coop\n'
M.link.status=function() return status end
M.link.mode=function() return 'none' end
M.ask=function() return function() return true end end
M.kit.paused=function() return false end
local me=bt.me
bt.me={map=require('core.worlds').WasteLandA,at={X=0,Y=0,Z=0}}
local words={}
M.tell=function(f) words[#words+1]=f({raids={near='near',gap2='gap2'}}) end
local tier=1
local ever=nil
M.escalation={tier=function() return tier end,beaten=function() error('a raid kill raises nothing') end,
    ever_done=function(i) return ever and i<=ever end,result=function() end}
assert(M.commands.raid('try','raven','3'))
local function pass(line) status='slot=coop index=1 marker=none saves=coop\n'..line clock=clock+2 M.raid.tick() end
for _=1,3 do pass('raid=asked why=none tier=3') end
pass('raid=up why=none tier=3 guid=5'); pass('raid=up why=none tier=3 guid=5')
assert(words[1]=='near' and words[2]=='gap2' and #asked==0,table.concat(words,' '))
rows_in=true; pass('raid=up why=none tier=3 guid=5'); assert(#asked==0)
-- The Online raids: no boss while the engine line still has SBO Xion's zone type. A fight holds the way home until late.
do
    local Player=require('core.player')
    local kept,photo,hud,open,held,engaged=status,M.photo_state,M.hud_shown,M.open_screen,M.kit.menu_held,Player.engaged
    local her=Player.her
    M.photo_state,M.hud_shown,M.open_screen,M.kit.menu_held=function() return '0' end,true,function() end,function() end
    local function engine(type) status='x\nengine=on warp=idle me=1 zonetype='..type..' area=none theater=none\n' end
    engine(5) assert(trip_of.blocked()=='a load')
    engine(1) assert(trip_of.blocked()==nil,trip_of.blocked())
    Player.her,Player.engaged=function() return {} end,function() return true end
    local calm,why=trip_of.quiet(false) assert(calm==false and why=='a fight',tostring(why))
    assert(trip_of.quiet(true)==true)
    status,M.photo_state,M.hud_shown,M.open_screen,M.kit.menu_held,Player.engaged=kept,photo,hud,open,held,engaged
    Player.her=her
end
target=nil
pass('raid=up why=none tier=3 guid=5')
assert(table.concat(asked,',')=='pc 77 9103004,pc 77 9103005,pc 77 9103006',table.concat(asked,','))
tier=nil; pass('raid=up why=none tier=3 guid=5'); assert(#asked==3)
M.commands.raid('try','off')
-- a pause puts no row on her
tier=1; assert(M.commands.raid('try','raven','3'))
for _=1,3 do pass('raid=asked why=none tier=3') end
pass('raid=up why=none tier=3 guid=6'); pass('raid=up why=none tier=3 guid=6')
local n=#asked; assert(n>3)
M.kit.paused=function(any) return any==true end
pass('raid=up why=none tier=3 guid=6'); assert(#asked==n)
M.kit.paused=function() return false end; M.commands.raid('try','off')
-- one kill of a zone above EVE's tier: SP's ledger pays by her tier. Escalation is told nothing and its file stays
local List,ledger=require('world.raids.zones.list'),{}
local function at(id) for _,z in ipairs(List.LIST) do if z.id==id then return z end end end
local function stand(z) bt.me={map=require('core.worlds')[z.world],at={X=z.at[1],Y=z.at[2],Z=z.at[3]}} end
local SAVE='mod=x steamid=76561198000000000\n'
pass=function(line) status=SAVE..'slot=coop index=1 marker=none saves=coop\n'..line clock=clock+2 M.raid.tick() end
M.sp_raid={list=function() return {} end,points=function() return 0 end,keys=function() return ledger end,
    pay=function(key,amount) ledger[#ledger+1]={kind='pay',key=key,amount=amount,state='done'} return amount end}
local said={}
local EN=require('ui.text').en
M.tell=function(f) said[#said+1]=f(setmetatable({raid_glow={new='glow %d %s',colours={'','','C3'}}},{__index=EN})) end
local glow_text=nil
local GLOW='sbo-raid-glow-76561198000000000-1.txt'
-- The grade points' files by name; a name in denied cannot be read.
local grade_files,denied={},{}
M.link.read_file=function(name)
    if name==GLOW then return glow_text end
    if denied[name] then return nil,name..': Permission denied',13 end
    if grade_files[name] then return grade_files[name] end
    return nil,name..': No such file or directory',2
end
M.link.write_file=function(name,text)
    if name:find('^sbo%-raid%-grades%-') then grade_files[name]=text return true end
    assert(name==GLOW,name) glow_text=text return true
end
local asks={}; M.ask=function(line) asks[#asks+1]=line return function() return true end end
stand(at('W1')); pass('raid=idle why=none tier=0'); assert(asks[#asks]:find('^raid spawn 3 '),asks[#asks])
pass('raid=up why=none tier=3 guid=7'); pass('raid=killed why=none tier=3 guid=7 hp=0 killer=1')
assert(#ledger==1 and ledger[1].key:find('^raidzW1t3@') and ledger[1].amount==5,ledger[1] and ledger[1].amount)
-- the kill paid grade points under the same key: its body's rank x 3, EVE's tier 1 below the boss's. The notice says both.
local Grades,Bodies=require('world.raids.grades'),require('world.raids.zones.bodies')
local GRADES='sbo-raid-grades-76561198000000000-1.txt'
local row=math.tointeger(tonumber(asks[#asks-1]:match('^raid spawn 3 (%d+)') or asks[#asks]:match('^raid spawn 3 (%d+)')))
local body
for _,b in ipairs(Bodies.LIST) do if b.rows[1][2]==row then body=b end end
local points=Grades.reward(Grades.rank(body.home),3,true,1)
assert(grade_files[GRADES]=='v1 grades\npaid '..ledger[1].key..' '..points..'\n',grade_files[GRADES])
assert(M.raid_grades.have()==points)
assert(said[#said]==EN.raids.paid:format(5,5)..' '..EN.raids.graded:format(points,points),said[#said])
-- that kill unlocked the glow of tier 3: one notice, before the seeds'. A colour picked on the page reaches the sword's
-- own instances at the next passes. Off, Online and sbo off give the sword its values back and write nothing after.
local glows=0
for i,text in ipairs(said) do if text=='glow 3 C3' then glows=glows+1 assert(i==#said-1) end end
assert(glows==1,table.concat(said,'|'))
local words_of=require('ui.text').en
local sp_list=M.sp_raid.list
M.sp_raid.list=function() return {{tier=1,open=true,name='one'}} end
local function glow_row(n) for _,r in ipairs(M.raid_page.rows(words_of)) do if r.id=='glow'..n then return r end end end
clock=clock+3
assert(glow_row(3) and glow_row(3).value=='' and glow_row(4).value==words_of.raids.locked)
local values,writes={},0
local mid={type=function() return 'UObject' end,IsValid=function() return true end,GetAddress=function() return 0x77 end,
    IsA=function() return true end,K2_GetScalarParameterValue=function(_,name) return values[name] or 0 end,
    K2_GetVectorParameterValue=function() return {R=0,G=0,B=0,A=1} end,
    SetScalarParameterValue=function(_,name,x) values[name]=x writes=writes+1 end,
    SetVectorParameterValue=function(_,name,x) values[name]=x writes=writes+1 end}
local steel={type=mid.type,IsValid=mid.IsValid,GetAddress=function() return 0x78 end,
    GetFullName=function() return 'SkeletalMesh /Game/S.S' end}
local sword={type=mid.type,IsValid=mid.IsValid,GetAddress=function() return 0x79 end,SkeletalMesh=steel,
    GetNumMaterials=function() return 1 end,GetMaterial=function() return mid end}
local her={type=mid.type,IsValid=mid.IsValid,GetAddress=function() return 0x80 end,WeaponComponent=sword}
local V=require('core.unreal')
local controller_was,find_was,name_was=V.controller,V.find,FName
FName=function(text) return text end
V.controller=function() return {Pawn=her} end
V.find=function(path) return path end
local LINE='raid=idle why=none tier=0'
pass(LINE); assert(writes==0,'Off writes nothing')
assert(select(1,glow_row(4).select())==false and glow_text==nil)
assert(glow_row(3).select()==true and glow_text=='v1 glow=3\n')
pass(LINE); assert(writes==2 and values.Emissive_Intensity==20 and values.Emissive_Color.R==1)
assert(M.raid_glow.names(0x77).Emissive_Color and M.raid_glow.names(0x78)==nil)
local online_was=M.online
M.online=function() return true end
pass(LINE); assert(values.Emissive_Intensity==0 and writes==4 and not glow_row(0),'Online has no glow')
-- there the page is the Online save's (online/): one row and why until the server's mission record is read
local rows=M.raid_page.rows(words_of)
assert(#rows==1 and rows[1].id=='none' and M.raid_page.title(words_of)==words_of.raids.title)
ever=15
local List=require('world.raids.online.list')
local gigas,out=List.of('gigas'),nil
out,gigas.out=gigas.out,{map='E03_WasteLand_P',camp='a_camp',at='1 2 3 4'}
local row_of={}
for _,r in ipairs(M.raid_page.rows(words_of)) do row_of[r.id]=r end
assert(row_of.gigas and row_of.gigas.value==words_of.adam.page.is_open)
M.sp_raid.installed=function() return false end
status=SAVE..'slot=online index=0 marker=none saves=online\n'
local went,why_not=row_of.gigas.select()
assert(went==false and why_not==words_of.raids.missing,tostring(why_not))
M.sp_raid.installed,M.sp_raid.ready=function() return true end,function() return false end
went,why_not=row_of.gigas.select()
assert(went==false and why_not==words_of.raids.online.no_rows,tostring(why_not))
status=SAVE..'slot=online index=0 marker=none saves=online\nmission_save=00aa 1 1 1\n'
went,why_not=row_of.gigas.select()
assert(went==false and why_not==words_of.adam.page.server.wait,'a mission plays')
status=SAVE..'slot=none index=? marker=? saves=online\n'
went,why_not=row_of.gigas.select()
assert(went==false and why_not==words_of.raids.unavailable,'a load is no save in play')
gigas.out=out
M.online=online_was; pass(LINE); assert(values.Emissive_Intensity==20,'Back on the coop save: its pick')
local status_was=M.link.status
M.link.status=function() return nil end
M.raid.tick(); assert(values.Emissive_Intensity==20 and writes==6,'A missed status read is no save left')
M.link.status=status_was
M.off=true; pass(LINE); assert(values.Emissive_Intensity==0); M.off=false
-- another save's status: no pick there, so her sword is given back
pass(LINE); assert(values.Emissive_Intensity==20)
status=SAVE..'slot=main index=1 marker=none saves=main\n'..LINE; M.raid.tick()
assert(values.Emissive_Intensity==0 and not glow_row(0),'A save that is no coop save has no glow')
-- a fault of the gap rows at each pass: sbo off still gives the sword back
pass(LINE); assert(values.Emissive_Intensity==20)
M.off,rows_raise=true,true
assert(not pcall(pass,LINE) and values.Emissive_Intensity==0)
M.off,rows_raise=false,false
pass(LINE); assert(glow_row(0).select()==true); pass(LINE); assert(values.Emissive_Intensity==0)
local last=writes; pass(LINE); assert(writes==last)
V.controller,V.find,FName,M.sp_raid.list=controller_was,find_was,name_was,sp_list
-- the raid flow's kills: one notice for the first of a tier; none when the ledger had the line already; one when the
-- ledger's last write failed and the retry says already paid, none after it
local pay_was,ledger_was,answer=M.sp_raid.pay,ledger,nil
M.sp_raid.pay=function(key) ledger={{kind='pay',key=key,amount=5,state='done'}} return table.unpack(answer,1,2) end
local function notices(key,total,why)
    said,answer={},{total,why}
    raid_sp.pay(key,5)
    return #said
end
local KILL='raid3@2027-01-15#'
assert(notices(KILL..1,50)==1 and said[1]=='glow 3 C3')
assert(notices(KILL..1,50,'already paid')==0 and notices(KILL..2,50,'already paid')==0)
assert(notices(KILL..3,nil,'ledger not written')==0 and notices(KILL..3,50,'already paid')==1)
assert(notices(KILL..3,50,'already paid')==0)
M.sp_raid.pay,ledger=pay_was,ledger_was
-- one god spot: its boss (the raid line's ch=) is put behind EVE
local function actor(class,x)
    local a={type=function() return 'UObject' end,IsValid=function() return true end,GetAddress=function() return x end,
        K2_GetActorLocation=function() return {X=x,Y=0,Z=5} end,GetActorForwardVector=function() return {X=1,Y=0,Z=0} end,
        GetClass=function() return {GetFName=function() return {ToString=function() return class end} end} end}
    function a:K2_TeleportTo(to) a.to=to return true end
    return a
end
local boss,eve=actor('CH_M_NA_54_Blueprint_C',0xb0),actor('CH_P_EVE_01_Blueprint_C',1000)
local U=require('core.unreal')
local controller,actors_of,find=U.controller,U.actors_of,U.find
U.controller=function() return {Pawn=eve} end
U.find=function(path) return path end
U.actors_of=function(_,name) return name=='SBCharacter' and {eve,boss} or {} end
stand(at('G3')); pass('raid=gone why=none tier=0'); assert(asks[#asks]:find('^raid spawn 6 .* 21 1%.5'),asks[#asks])
for _=1,8 do pass('raid=up why=none tier=6 guid=8 ch=b0') end
assert(boss.to and boss.to.X==740 and boss.to.Z==5 and math.abs(boss.to.Y)<=70 and not eve.to,'no blink')
U.controller,U.actors_of,U.find=controller,actors_of,find
-- a fault of the glow at a kill stops neither the pay nor the zone
local paid,tell_was,raised=#ledger,M.tell,false
M.tell=function(f)
    if pcall(f,{raid_glow={new='%d %s',colours={1,2,3,4,5,6}}}) then raised=true error('no notice today') end
end
pass('raid=killed why=none tier=6 guid=8 hp=0 killer=1')
assert(raised and #ledger==paid+1 and ledger[#ledger].key:find('^raidzG3t6@'),'the kill is paid')
M.tell=tell_was
-- the god spot paid rank 4 x 6. raid_grades for other modules: spend once a key; nothing in Online.
assert(M.raid_grades.have()==points+24,M.raid_grades.have())
assert(M.raid_grades.spend('variant-test',points+24)==true and M.raid_grades.have()==0)
local ok,why=M.raid_grades.spend('variant-test',1)
assert(not ok and why==Grades.SPENT)
assert(grade_files[GRADES]:find('\nspent variant%-test '..(points+24)..'\n$'),grade_files[GRADES])
M.online=function() return true end
ok,why=M.raid_grades.have()
assert(ok==nil and why=='grade points are off in Online' and not M.raid_grades.spend('x',1))
M.online=online_was
-- sbo raid grades says the wallet in one line
ok,why=M.commands.raid('grades')
assert(ok and why=='grade points: 0 (2 kills paid, 1 spends)',why)
-- another save: its file is read, or its .tmp when a rename failed after the remove. A file that cannot be read is no
-- empty wallet: no answer until it reads.
status=SAVE..'slot=coop index=2 marker=none saves=coop\nraid=idle why=none tier=0'
grade_files['sbo-raid-grades-76561198000000000-2.txt.tmp']='v1 grades\npaid x 7\n'
assert(M.raid_grades.have()==7)
status=SAVE..'slot=coop index=3 marker=none saves=coop\nraid=idle why=none tier=0'
denied['sbo-raid-grades-76561198000000000-3.txt']=true
assert(M.raid_grades.have()==nil and M.raid_grades.spend('x',1)==false)
denied={}
assert(M.raid_grades.have()==0)
-- a replay save (coop slot 5) has the wallet of the save it was made from, as its class; one of an unknown save none
local source=M.story_replay.source
status=SAVE..'slot=coop index=4 marker=none saves=coop\nraid=idle why=none tier=0'
M.story_replay.source=function() return 2 end
assert(M.raid_grades.have()==7,tostring(M.raid_grades.have()))
M.story_replay.source=function() return false end
ok,why=M.raid_grades.have()
assert(ok==nil and why:find('unknown save') and not M.raid_grades.spend('x',1),tostring(why))
M.story_replay.source=source
assert(M.raid_grades.have()==0)
-- Nova at the kiosk (a made-up kiosk place, this test only): Online, the press starts her talk and marks her met on
-- this account; nova_met() reads it; off Online the kiosk is SP's again.
local Spots=require('world.raids.spots')
local nova_text=nil
local read,write=M.link.read_file,M.link.write_file
M.link.read_file=function(name)
    if name=='sbo-nova-76561198000000000.txt' then return nova_text end
    return read(name)
end
M.link.write_file=function(name,text)
    if name=='sbo-nova-76561198000000000.txt' then nova_text=text return true end
    return write(name,text)
end
assert(M.nova_met()==false,'not met yet')
local kiosk_at=Spots.KIOSK.at
Spots.KIOSK.at={100,200,300}
bt.me={map=Spots.XION,at={X=100,Y=200,Z=300}}
online_was=M.online
M.online=function() return true end
assert(M.raid_kiosk.hint().say(EN)==EN.nova.talk.hint,'Online: the kiosk hint names Nova')
M.raid.tick() -- Her box is made with the kit.
assert(M.raid_kiosk.press()==true,'Online: the press is Nova\'s')
M.raid.tick() -- The box would show her talk now: the fixture's kit has no view for its group.
assert(table.concat(printed,'|'):find('nova talk: no view',1,true),'her box was asked to show the talk')
local is_open=M.nova_talk.is_open
M.nova_talk.is_open=function() return true end
assert(M.open_screen()==M.nova_talk,'open, her talk holds the keys')
M.nova_talk.is_open=is_open
assert(nova_text=='met=1\n' and M.nova_met()==true,'the first talk marks her met')
M.nova_talk.stop(); assert(not M.nova_talk.is_open())
M.online=online_was
assert(M.raid_kiosk.hint()==nil or M.raid_kiosk.hint().say(EN)==EN.raids.title,'off Online: not Nova')
Spots.KIOSK.at=kiosk_at
status=''; assert(M.nova_met()==nil,'no SteamID: nil')
M.link.read_file,M.link.write_file=read,write
M.escalation=nil; bt.me=me
io.stdout:write('world.raids wiring_test ok\n')
