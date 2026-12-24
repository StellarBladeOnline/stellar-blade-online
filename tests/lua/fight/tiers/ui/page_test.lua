-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/ui/page.lua over a fake tiers flow: no title without SP; the save's setting, the state and the open
-- seeds; Select turns the setting over, pays now or says why the tiers are off, in the words of the text table (an
-- unknown reason as it is). Each language table has each reason the page looks up.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Page=require('fight.tiers.ui.page')
local W={tiers={title='World tiers',save='This save',on='On',off='Off',now_on='World tiers are on for this save.',
    now_off='World tiers are off for this save.',state='State',active='Active',held='Held',pay='Pay now',
    seeds='%d seeds',why_load='W load',why_net='W net',why_zone='W zone',why_theater='W theater',why_photo='W photo',
    why_off='W off',why_wait='W wait',why_host='W host',why_save='W save',why_steam='W steam',why_race='W race'}}
local f={installed=true,save=false,native='off',want='off',why='off on this save',open=0,sets={},pays=0}
local p=Page.new({
    installed=function() return f.installed end,
    state=function() return {want=f.want,why=f.why,native=f.native,held=f.held,save=f.save,open=f.open} end,
    set=function(on) f.sets[#f.sets+1]=on if f.refuse then return false,f.refuse end f.save=on return true end,
    pay=function() f.pays=f.pays+1 if f.refuse then return nil,f.refuse end return 4 end,
})
local function row(id) for _,r in ipairs(p.rows(W)) do if r.id==id then return r end end end
local function ids()
    local out={}
    for _,r in ipairs(p.rows(W)) do out[#out+1]=r.id..'|'..r.label..'|'..r.value end
    return table.concat(out,'\n')
end
assert(p.title(W)=='World tiers')
f.installed=false
assert(p.title(W)==nil,'No row without SP')
f.installed=true
assert(ids()=='save|This save|Off\nstate|State|Off\npay|Pay now|0 seeds',ids())
local ok,said=row('state').select()
assert(ok==false and said=='W off',said)
ok,said=row('save').select()
assert(ok and said==W.tiers.now_on and f.sets[1]==true)
f.native,f.want,f.why='on','on',nil
f.open=7
assert(row('save').value=='On' and row('state').value=='Active' and row('pay').value=='7 seeds')
ok,said=row('state').select()
assert(ok==true and said=='Active')
f.native,f.held='held','photo'
assert(row('state').value=='Held')
ok,said=row('state').select()
assert(ok==false and said=='W photo',said)
ok,said=row('pay').select()
assert(ok and f.pays==1 and said=='4 seeds',tostring(said))
ok,said=row('save').select()
assert(ok and said==W.tiers.now_off and f.sets[2]==false)
f.refuse='world tiers run on a coop save only'
ok,said=row('save').select()
assert(ok==false and said=='W save',said)
f.refuse='the Steam link is not ready yet'
ok,said=row('pay').select()
assert(ok==false and said=='W steam',said)
-- a reason with no words (Survival Protocol's own, a file error): as it is
f.refuse='a Night Operation run is on'
ok,said=row('pay').select()
assert(ok==false and said==f.refuse)
f.native,f.why='off','a Survival Protocol trip is on'
ok,said=row('state').select()
assert(ok==false and said==f.why)
-- each reason the page knows is a string fight/tiers/tiers.lua or its wiring gives or a hold word of
-- native/src/fight/tiers/tiers.h. It has its words in every language.
local function source(path)
    local h=assert(io.open(path,'rb'))
    local s=h:read('a')
    h:close()
    return s
end
local lua=source('mod/StellarBladeOnline/Scripts/fight/tiers/tiers.lua')
    ..source('mod/StellarBladeOnline/Scripts/fight/tiers/wiring.lua')
local holds=source('native/src/fight/tiers/tiers.h'):match('w%[%] = {"none", ([^}]*)}')
local T=require('ui.text')
local n=0
for reason,key in pairs(Page.WHY) do
    n=n+1
    assert(lua:find("'"..reason.."'",1,true) or holds:find('"'..reason..'"',1,true),reason..': nobody says it')
    for name,t in pairs(T) do
        if type(t)=='table' then assert(type(rawget(t.tiers,key))=='string',name..'.tiers.'..key..': missing') end
    end
end
for word in holds:gmatch('"(%a+)"') do assert(Page.WHY[word],word..': a hold with no words') end
-- the other way round: each reason written in tiers.lua has words. force() and remix() are the console's only.
local shown,cut=lua:gsub('    function self%.force%(.-\n    end\n','')
assert(cut==1)
shown,cut=shown:gsub('    function self%.remix%(.-\n    end\n','')
assert(cut==1)
local given=0
for _,says in ipairs({"return %a+,'([^'\n]*)'","why='([^'\n]*)'}","why or '([^'\n]*)'"}) do
    for reason in shown:gmatch(says) do
        given=given+1
        assert(Page.WHY[reason],reason..': a reason with no words')
    end
end
assert(given==11,given..' reasons given')
assert(n==15,n..' reasons')
print('tiers page_test ok')
