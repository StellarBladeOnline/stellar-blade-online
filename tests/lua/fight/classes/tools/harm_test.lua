-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/harm.lua over a fake EffectTable: the five flags written once, one for each row, and put back as
-- None, by the next Lua load too; a look every 2 s repairs them while they are on; another mod's flag left alone with
-- one log line; a row that is not there tried again. The flags are those that SBOClass_Purge names in rows/list.lua.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Harm=require('fight.classes.tools.harm')
local writes,looks={},0
local function name(text) return {text=text,ToString=function(n) return n.text end} end
function FName(text) return name(text) end
local rows,flags={},{} -- flags: by row, what its Flag is.
for _,r in ipairs(Harm.ROWS) do
    flags[r[1]]='None'
    rows[r[1]]=setmetatable({},{__index=function(_,f) if f=='Flag' then return name(flags[r[1]]) end end,
        __newindex=function(_,f,v)
            assert(f=='Flag',f)
            writes[#writes+1]=r[1]..'='..v.text
            flags[r[1]]=v.text
        end})
end
function StaticFindObject(path)
    assert(path=='/Game/Local/Data/EffectTable.EffectTable',path)
    return {type=function() return 'UObject' end,IsValid=function() return true end,
        FindRow=function(_,key) looks=looks+1 return rows[key] end}
end
local now,logs=0,{}
local function new() return Harm.new({clock=function() return now end,log=function(m) logs[#logs+1]=m end}) end
local h=new()
local function pass(on) writes={}; now=now+0.25; h.tick(on); return #writes end
local function are(want) -- want: true for our flags, false for None.
    for _,r in ipairs(Harm.ROWS) do assert(flags[r[1]]==(want and r[2] or 'None'),r[1]..' '..flags[r[1]]) end
end
assert(#Harm.ROWS==5)
-- off from the start: read once, nothing written
assert(pass(false)==0 and looks==5); for _=1,20 do pass(false) end; assert(looks==5); are(false)
-- on: all five at once, then a look every 2 s that writes nothing
assert(pass(true)==5); are(true)
looks=0; for _=1,24 do assert(pass(true)==0) end; assert(looks==15,looks)
-- a name the game keeps in another case is the same one. One that was changed back is written again
flags.HitStun='sboclass_harmstun'; for _=1,8 do assert(pass(true)==0) end
flags.HitStun='None'; for _=1,8 do pass(true) end; are(true)
-- off: put back at once, then no look
assert(pass(false)==5); are(false); looks=0; for _=1,20 do pass(false) end; assert(looks==0)
-- a Lua reload while they are on: the new load puts them back in its first pass
pass(true); h=new(); assert(pass(false)==5); are(false); assert(#logs==0,logs[1])
-- another mod's flag is left alone: one line, the others written. Ours again once it is gone
flags.BlockEnergySkill='Other_Flag'
assert(pass(true)==4); for _=1,20 do pass(true) end
assert(flags.BlockEnergySkill=='Other_Flag' and flags.HitStun=='SBOClass_HarmStun' and #logs==1,logs[2])
assert(logs[1]=='purge, field medic: the flag of BlockEnergySkill is not written: another mod changed its flag',logs[1])
assert(pass(false)==4 and flags.BlockEnergySkill=='Other_Flag')
flags.BlockEnergySkill='None'; pass(true); are(true)
-- a row that is not there: one line, tried again every 2 s, also while they are put back
local gone=rows.HitStun; rows.HitStun=nil; logs={}
pass(false); for _=1,20 do pass(false) end
assert(#logs==1 and logs[1]:find('no EffectTable row HitStun',1,true),logs[1])
rows.HitStun=gone; for _=1,8 do pass(false) end; are(false)
-- Purge and Field Medic's row end these five and no other
local named={}
for _,r in ipairs(Harm.ROWS) do named[#named+1]=r[2] end
for _,r in ipairs(require('fight.classes.rows.list').ROWS) do
    if r[2]=='SBOClass_Purge' or r[2]=='SBOClass_Cleanse' then
        for _,c in ipairs(r[4]) do if c[1]=='DispelFlagsArray' then named[r[2]]=c[3] end end
    end
end
assert(table.concat(named,'|')==named.SBOClass_Purge and named.SBOClass_Cleanse==named.SBOClass_Purge)
-- Whether she is down or her skills are blocked: each row that stuns her, has her on the ground or gets her up, never in
-- a grab and not in the flight. The native part names no other row
for _,id in ipairs({2003000,2002500,3000300,3000301,3000302,3000303,3000304,3000318,3000319,3000321,3000322,3000326,
    3000327,3000502,3000503,3000506,3000507,5901088,5901089}) do
    assert(Harm.down({[id]=true})==true and Harm.blocked({[id]=true})==false,id)
    assert(Harm.down({[id]=true,[2006001]=true})==false,id)
end
for _,on in ipairs({{},{[4100001]=true},{[2006001]=true},{[3000317]=true},{[3000500]=true},{[3000505]=true}}) do
    assert(Harm.down(on)==false)
end
assert(Harm.blocked({[4100001]=true})==true and Harm.blocked({[4100001]=true,[3000300]=true})==true)
assert(Harm.blocked({})==false)
local h=assert(io.open('native/src/fight/classes/passives/passives.h','rb'))
local list=assert(h:read('a'):match('kStates%[%] = {(.-)};')); h:close()
local n=0
for id in list:gmatch('(%d%d%d%d%d%d%d), //') do
    n=n+1; id=math.tointeger(tonumber(id))
    assert(Harm.down({[id]=true}) or Harm.blocked({[id]=true}) or id==2006001,id)
end
assert(n==21)
-- What a Purge that cost nothing takes: its price, as a minus
for _,r in ipairs(require('fight.classes.rows.list').ROWS) do
    if r[3]==Harm.PRICE then named.price=r[4][1][3] end
end
assert(named.price==-require('fight.classes.progress.skill_nodes').purge.cost)
print('classes harm_test ok')
