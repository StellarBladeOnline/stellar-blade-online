-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/economy/rules.lua: Beta Seeds earned by a run and the price of each reward.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local R=require('online.modes.sp.economy.rules')

local function run(tier,waves,sub,fin,ended) return R.earned({tier=tier,waves=waves,subboss=sub,final=fin,ended=ended}) end
local full={40,67,75,102,130,180}
for t=1,6 do assert(run(t,20,true,true,'clear')==full[t],'full '..t..' '..run(t,20,true,true,'clear')) end
assert(run(3,12,true,false,'fail')==34,'t3 fail')
assert(run(2,9,false,false,'fail')==18,'t2 fail')
assert(run(4,20,true,true,'quit')==0,'quit')
-- a raid run pays 0 here: world.raids pays the raid itself
assert(R.earned({tier=4,waves=0,subboss=false,final=true,ended='clear',kind='raid'})==0,'raid')
assert(R.price('colour',1)==15 and R.price('accessory',2)==37 and R.price('track',4)==37)
assert(R.price('colour',6)==60 and R.price('prime',6)==150 and R.price('prime',1)==150)
assert(R.price('hat',1)==nil and R.price('colour',7)==nil and R.price('colour',0)==nil)

-- earned_from_join_wave: a joiner is paid for the waves from the join wave on
local function from(tier,waves,joined,sub,fin,ended)
    return R.earned({tier=tier,waves=waves,joined=joined,subboss=sub,final=fin,ended=ended})
end
assert(from(3,12,5,false,false,'fail')==16,'t3 joined 5: (12-5+1)*2') -- 8 waves x 2
assert(from(1,20,1,true,true,'clear')==40 and run(1,20,true,true,'clear')==40,'joined 1 = default')
assert(from(4,3,5,false,false,'fail')==0,'joined past waves pays 0, never below')
-- boss_bonus_after_join_only: sub-boss only if joined <= 10, final only if joined <= 20
assert(from(2,20,10,true,true,'clear')==11*2+7+20,'joined 10 keeps both bonuses')
assert(from(2,20,11,true,true,'clear')==10*2+20,'joined 11 loses the sub-boss bonus')
assert(from(2,20,20,true,true,'clear')==2+20,'joined 20 keeps the final bonus')
assert(from(2,20,21,true,true,'clear')==0,'joined 21 gets neither')
-- left_and_host_pay_waves: they pay like fail, quit and raid still 0
assert(from(3,12,1,true,false,'left')==34 and from(3,12,1,true,false,'host')==34,'left/host')
assert(from(3,12,1,true,false,'quit')==0)

-- sp_rules.txt: the fixture the SBO server's api/test/sp_rules.test.ts reads too (a copy of api/test/fixtures/
-- sp_rules.txt). A rule changed on one side alone fails the other side's test.
local earned,priced=0,0
for line in io.lines('tests/lua/online/modes/sp/economy/sp_rules.txt') do
    if line:sub(1,1)~='#' and line~='' then
        local tier,waves,joined,sub,fin,ended,kind,n=
            line:match('^earned (%d+) (%d+) (%d+) ([01]) ([01]) (%a+) (%S+) (%d+)$')
        if tier then
            local r={tier=tonumber(tier),waves=tonumber(waves),joined=tonumber(joined),subboss=sub=='1',final=fin=='1',
                ended=ended,kind=kind~='-' and kind or nil}
            assert(R.earned(r)==tonumber(n),line..': rules.lua pays '..R.earned(r))
            earned=earned+1
        else
            local pk,pt,price=line:match('^price (%a+) (%d+) (%S+)$')
            assert(pk,'bad fixture line: '..line)
            local want=price~='-' and tonumber(price) or nil
            assert(R.price(pk,tonumber(pt))==want,line..': rules.lua asks '..tostring(R.price(pk,tonumber(pt))))
            priced=priced+1
        end
    end
end
assert(earned>0 and priced>0,'the fixture has no earned or price line')
print('rules_test ok')
