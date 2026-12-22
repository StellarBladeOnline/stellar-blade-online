-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/trainer_page.lua, Lieutenant Aria's page: no title off a coop save; the class page's rows to pick
-- and change; the respec row with its price, the wallet on its heading; one Select asks, a second within 3 s runs the
-- respec once, a later one asks again; a refusal in the player's words; no class or an empty tree: a plain row.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local TrainerPage=require('fight.classes.ui.trainer_page')
local W=require('ui.text').en
local t=W.classes
local now,off,clock,wallet='vitalist',nil,0,300
local price,spent=105,1250
local respecs,refuse,online=0,nil,false
local p=TrainerPage.new({
    online=function() return online end,
    state=function() if off then return nil,off end return now end,
    pick=function(id) now=id return true end,
    price=function() return price,spent end,
    respec=function()
        if refuse then return false,refuse[1],refuse[2] end
        respecs=respecs+1
        return true,price,spent
    end,
    points=function() return wallet end,
    clock=function() return clock end,
})
assert(p.title(W)=='Lieutenant Aria')
off='save'; assert(p.title(W)==nil)
off=nil
local function rows() return p.rows(W) end
local function row(id) for _,r in ipairs(rows()) do if r.id==id then return r end end end
-- every class and No class, as on the class page, between the two headings
local ids={}
for _,r in ipairs(rows()) do ids[#ids+1]=r.id end
local list=table.concat(ids,' ')
assert(list:find('^h_class h_healing vitalist overseer ',1,false),list)
assert(list:find(' tachyon splicer none h_respec respec$'),list)
assert(row('h_class').head and row('h_class').label==t.trainer.class_head)
assert(row('h_respec').head and row('h_respec').label==t.trainer.respec_head)
assert(row('h_respec').value=='You have 300 Beta Seeds',row('h_respec').value)
assert(row('vitalist').value==t.chosen)
assert(row('lancer').select() and now=='lancer')
now='vitalist'
-- the respec row: 100 + ceil(1250 / 256) = 105 Beta Seeds
local r=row('respec')
assert(r.label=='Respec Vitalist' and r.value=='105 Beta Seeds',r.label..' '..r.value)
local ok,note=r.select()
assert(ok==true and respecs==0 and note==t.trainer.confirm:format('Vitalist',105,1250),note)
clock=2
ok,note=row('respec').select()
assert(ok==true and respecs==1 and note=='1250 XP is back for 105 Beta Seeds.',note)
-- a second Select after 4 s asks again
clock=10; ok,note=row('respec').select(); assert(respecs==1 and note==t.trainer.confirm:format('Vitalist',105,1250))
clock=14; ok,note=row('respec').select(); assert(respecs==1 and note==t.trainer.confirm:format('Vitalist',105,1250))
-- a refusal in the player's words
refuse={'seeds',40}
clock=15; ok,note=row('respec').select()
assert(ok==false and note=='40 Beta Seeds missing.',tostring(note))
refuse={'asked'} -- Online: the record says it as a notice, then the answer; the page's line would stay.
clock=20; row('respec').select(); ok,note=row('respec').select()
assert(ok==false and note==nil,tostring(note))
refuse={'a Survival Protocol trip is on'}
row('respec').select(); ok,note=row('respec').select()
assert(ok==false and note=='a Survival Protocol trip is on',tostring(note))
refuse=nil
-- Online: no No class row once a class is picked; with no class it stays
online=true
assert(row('none')==nil and row('vitalist'),'Online with a class: no No class row')
now=nil; assert(row('none'),'Online with no class: No class stays')
now='vitalist'; online=false; assert(row('none'),'coop keeps No class')
-- Online under 5,000 XP spent: Free, the confirm and the note without seeds
price,spent=0,1250
clock=30
r=row('respec'); assert(r.value==t.trainer.free,r.value)
ok,note=r.select(); assert(ok==true and note==t.trainer.confirm_free:format('Vitalist',1250),note)
clock=31
ok,note=row('respec').select(); assert(ok==true and respecs==2 and note==t.trainer.done_free:format(1250),note)
price,spent=105,1250
-- an empty tree: nothing to respec; the wallet unread: no value on the heading
price,wallet=nil,nil
r=row('respec')
assert(r.value==t.trainer.nothing and row('h_respec').value=='')
ok,note=r.select(); assert(ok==false and note==t.why_nothing and respecs==2,tostring(note))
-- no class: one plain row
now=nil
r=row('respec')
assert(r.label==t.trainer.respec_none and r.value=='')
ok,note=r.select(); assert(ok==false and note==t.why_none and respecs==2)
print('classes trainer_page_test ok')
