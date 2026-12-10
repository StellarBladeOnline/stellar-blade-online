-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/session/shield.lua over fake state: in a Coop session our EVE cannot be hurt while an SB menu is held with the
-- world running on (no_pause). It can be hurt again when the menu closes, at sbo off, when the Coop session ends and
-- during an SP run (SP's own shields). A map change's new EVE is not written and the old one, gone, is left alone. A
-- tick with no EVE keeps the shield, another EVE while the old one lives gives the old one its value back, and the lift
-- writes back the value read before the shield. Solo, a match lobby or Online write nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Shield=require('online.session.shield')

-- A fake EVE: every write of bCanBeDamaged recorded in writes; can is its value before any write.
local function eve(address,can)
    local writes,vals={},{bCanBeDamaged=can}
    return setmetatable({address=address,writes=writes,alive=true},{
        __index=function(_,k) return vals[k] end,
        __newindex=function(t,k,v)
            if k=='bCanBeDamaged' then writes[#writes+1]=v vals[k]=v else rawset(t,k,v) end
        end})
end
local s={held=false,coop=true,sp=false,off=false,eve=eve(1),lines={}}
local shield=Shield.new({held=function() return s.held end,coop=function() return s.coop end,
    sp_run=function() return s.sp end,off=function() return s.off end,eve=function() return s.eve end,
    address=function(e) return e.address end,valid=function(e) return e.alive end,
    log=function(m) s.lines[#s.lines+1]=m end})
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

-- c. A map change: neither EVE is written (the old one is gone). Once a menu is held on the new map, the new EVE is
-- shielded.
s.held,s.off,s.coop,s.sp=true,false,true,false; shield.tick()
local old=s.eve
local n=#old.writes
old.alive=false
s.eve=eve(2); s.held=false; shield.tick()
assert(#old.writes==n and #s.eve.writes==0,'a map change wrote an EVE')
assert(last():find('a new EVE',1,true),last())
s.held=true; shield.tick()
assert(s.eve.bCanBeDamaged==false,'the new EVE in a held menu')
s.held=false; shield.tick()
assert(s.eve.bCanBeDamaged==true)

-- e. No EVE for one tick (eve() nil), then the same EVE: the shield holds. The menu closes: hurtable again.
s.held,s.off,s.coop,s.sp=true,false,true,false
s.eve=eve(4); shield.tick()
local same=s.eve
assert(same.bCanBeDamaged==false)
s.eve=nil; shield.tick()
s.eve=same; shield.tick()
assert(same.bCanBeDamaged==false and #same.writes==1,'the nil tick dropped the shield')
s.held=false; shield.tick()
assert(same.bCanBeDamaged==true and last():find('the menu closed',1,true),last())
-- The menu closes during the tick with no EVE: the EVE it holds can be hurt again at once.
s.held=true; shield.tick()
assert(same.bCanBeDamaged==false)
s.eve=nil; s.held=false; shield.tick()
assert(same.bCanBeDamaged==true and last():find('the menu closed',1,true),last())
s.eve=same; shield.tick()
assert(same.bCanBeDamaged==true,'written again after the lift')

-- f. Another EVE while the old one lives: the old one gets its value back, the new one is shielded.
s.held=true; s.eve=eve(5); shield.tick()
local first=s.eve
s.eve=eve(6); shield.tick()
assert(first.bCanBeDamaged==true and s.eve.bCanBeDamaged==false,'the old EVE kept the shield')
assert(last():find("can't be hurt",1,true),last())
s.held=false; shield.tick()
assert(s.eve.bCanBeDamaged==true)

-- g. An EVE that could not be hurt before the menu (SB's or SP's false) gets false back at the lift.
s.eve=eve(7,false)
s.held=true; shield.tick()
s.held=false; shield.tick()
assert(s.eve.bCanBeDamaged==false and #s.eve.writes==2 and s.eve.writes[2]==false,'the lift made EVE hurtable')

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
