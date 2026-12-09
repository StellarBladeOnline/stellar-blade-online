-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/session/shield.lua over fake state: in a Coop session our EVE cannot be hurt while an SB menu is held with the
-- world running on (no_pause). It can be hurt again when the menu closes, at sbo off, when the Coop session ends and
-- during an SP run (SP's own shields). A map change's new EVE is not written and the old one is left alone. Solo, a
-- match lobby or Online write nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Shield=require('online.session.shield')

local function eve(address)
    local writes={}
    return setmetatable({address=address,writes=writes},{__newindex=function(t,k,v)
        if k=='bCanBeDamaged' then writes[#writes+1]=v end
        rawset(t,k,v)
    end})
end
local s={held=false,coop=true,sp=false,off=false,eve=eve(1),lines={}}
local shield=Shield.new({held=function() return s.held end,coop=function() return s.coop end,
    sp_run=function() return s.sp end,off=function() return s.off end,eve=function() return s.eve end,
    address=function(e) return e.address end,log=function(m) s.lines[#s.lines+1]=m end})
local function last() return s.lines[#s.lines] end

-- a. A held menu in a Coop session: unhurtable, written once. The menu closes: hurtable again.
shield.tick()
assert(#s.eve.writes==0,'nothing held: nothing written')
s.held=true; shield.tick(); shield.tick()
assert(s.eve.bCanBeDamaged==false and #s.eve.writes==1,'held: EVE can still be hurt')
s.held=false; shield.tick()
assert(s.eve.bCanBeDamaged==true and last():find('the menu closed',1,true),last())

-- b. sbo off, the Coop session's end and an SP run each lift it.
for _,c in ipairs({{'off','sbo off'},{'coop','no Coop session'},{'sp','an SP run'}}) do
    s.held,s.off,s.coop,s.sp=true,false,true,false; shield.tick()
    assert(s.eve.bCanBeDamaged==false,c[1])
    if c[1]=='coop' then s.coop=false else s[c[1]]=true end
    shield.tick()
    assert(s.eve.bCanBeDamaged==true and last():find(c[2],1,true),c[1]..': '..last())
    local n=#s.eve.writes
    shield.tick()
    assert(#s.eve.writes==n,c[1]..': written again')
end

-- c. A map change: neither EVE is written. Once a menu is held on the new map, the new EVE is shielded.
s.held,s.off,s.coop,s.sp=true,false,true,false; shield.tick()
local old=s.eve
local n=#old.writes
s.eve=eve(2); s.held=false; shield.tick()
assert(#old.writes==n and #s.eve.writes==0,'a map change wrote an EVE')
assert(last():find('a new EVE',1,true),last())
s.held=true; shield.tick()
assert(s.eve.bCanBeDamaged==false,'the new EVE in a held menu')
s.held=false; shield.tick()
assert(s.eve.bCanBeDamaged==true)

-- d. Solo, a match lobby or Online (coop false), an SP run or sbo off: a held menu writes nothing.
for _,c in ipairs({'coop','sp','off'}) do
    s.held,s.off,s.coop,s.sp=true,false,true,false
    s.eve=eve(3)
    if c=='coop' then s.coop=false else s[c]=true end
    shield.tick()
    assert(#s.eve.writes==0,c..': wrote '..#s.eve.writes)
end
-- No EVE (a loading screen): nothing written.
s.held,s.off,s.coop,s.sp,s.eve=true,false,true,false,nil
shield.tick()
print('online/session/shield_test ok')
