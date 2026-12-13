-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/session/nopause.lua over fake state: no_pause may act in a Coop session only while a member past the
-- handshake stands on our map. A member on another map or with no map known yet leaves it off. It comes back when
-- they meet. Online keeps it on as before. Outside a session it answers yes, since the native part acts only while a
-- peer is linked. Solo areas are not read here: the native part's solo_area still drops the want there.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Nopause=require('online.session.nopause')

local s={online=false,mode='host',mine='/game/e04',members={},maps={}}
local shared=Nopause.shared({online=function() return s.online end,mode=function() return s.mode end,
    members=function() return s.members end,her_map=function(slot) return s.maps[slot] end,
    my_map=function() return s.mine end})

-- a. A pair in one Coop session: on while she stands on our map, off on another map, on again when they meet.
s.members={{id='9',slot=0,linked=true}}
s.maps[0]='/game/e04'; assert(shared()==true,'peer on our map')
s.maps[0]='/game/e07'; assert(shared()==false,'peer on another map')
s.maps[0]='/game/e04'; assert(shared()==true,'peer back on our map')

-- b. Her map not known yet (no table from her): not shared.
s.maps[0]=nil; assert(shared()==false,'peer map unknown')

-- c. A member not past the handshake does not count, even on our map.
s.members={{id='9',slot=0,linked=false}}; s.maps[0]='/game/e04'
assert(shared()==false,'a member not linked counts')

-- d. More players: one member on our map is enough, whatever the others' maps.
s.members={{id='9',slot=0,linked=true},{id='8',slot=1,linked=true},{id='7',slot=2,linked=true}}
s.maps={[0]='/game/e07',[1]=nil,[2]='/game/e04'}; assert(shared()==true,'third member on our map')
s.maps[2]='/game/e09'; assert(shared()==false,'nobody on our map')

-- e. Hosting with nobody linked yet, or joined before the handshake: not shared.
s.members={}; assert(shared()==false,'a session with no member')
s.mode='guest'; assert(shared()==false,'a guest before the handshake')

-- f. Our map not read for a moment (a load, a pawn that is not EVE): the last one read counts.
s.members={{id='9',slot=0,linked=true}}; s.maps={[0]='/game/e04'}
s.mine=nil; assert(shared()==true,'our map unknown dropped the last one')
s.maps[0]='/game/e07'; assert(shared()==false)

-- f2. Our map never read yet and hers not known either: not shared, the two unknowns are no match. A fresh answer, as
-- the one above keeps the last map it read.
local fresh=Nopause.shared({online=function() return false end,mode=function() return 'host' end,
    members=function() return {{id='9',slot=0,linked=true}} end,her_map=function() end,my_map=function() end})
assert(fresh()==false,'two unknown maps count as one')

-- g. Online: on as before, whatever the maps (the rule holds, the server decides later).
s.online=true; assert(shared()==true,'Online')
s.members={}; assert(shared()==true,'Online with no member')
s.online=false

-- h. No session (mode none, or nil before Steam is ready): yes, the native part's linked gate decides.
s.mode='none'; assert(shared()==true,'no session')
s.mode=nil; assert(shared()==true,'Steam not ready')

-- i. Solo areas are the native part's: a member on our map in a Boss Challenge still answers yes here. nopause.h's
-- solo_area drops the want there (tests/native/online/session/nopause_test.cpp).
s.mode,s.members='host',{{id='9',slot=0,linked=true}}
s.mine,s.maps[0]='/game/bosschallenge','/game/bosschallenge'
assert(shared()==true,'a solo area read here')
io.stdout:write('online/session/nopause_test ok\n')
