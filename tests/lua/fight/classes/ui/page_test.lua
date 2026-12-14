-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/page.lua in the SBO menu's tab (ui/kit/hub_help.lua): no title while classes are off here; a row a
-- class under its pair's heading, then No class; Select and a click choose and say what the tools do or why not; left
-- and right name the tools and choose nothing. The level of a class is its value, none while its progress cannot be
-- read. Each refusal of choice.lua, tools/use.lua and wiring.lua has its words.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Page=require('fight.classes.ui.page')
local W=require('ui.text').en
local t=W.classes
local now,off,refuse,picks,levels=nil,nil,nil,{},{}
local p=Page.new({
    state=function() if off then return nil,off end return now end,
    pick=function(id)
        if refuse then return false,refuse[1],refuse[2] end
        picks[#picks+1]=id or 'none'; now=id
        return true
    end,
    level=function(id) return levels[id] end,
})
assert(p.title(W)=='Class')
now='lancer'; assert(p.title(W)=='Class')
off='save'; assert(p.title(W)==nil)
off,now=nil,nil
local out={}
for _,r in ipairs(p.rows(W)) do out[#out+1]=r.id..'|'..r.label..'|'..tostring(r.head and 'head' or r.value) end
assert(table.concat(out,'\n')=='h_healing|Healing|head\nvitalist|Vitalist|\noverseer|Overseer|\n'
    ..'h_defense|Defense|head\nexoguard|Exoguard|\nmechanist|Mechanist|\n'
    ..'h_attack|Attack|head\ndescender|Descender|\nlancer|Lancer|\n'
    ..'h_balanced|Balanced|head\ntachyon|Tachyon|\nsplicer|Beta Splicer|\nnone|No class|Chosen',table.concat(out,'\n'))
-- the levels, the chosen class's with it
levels={vitalist=1,tachyon=30}
local values={}
for i,r in ipairs(p.rows(W)) do values[i]=not r.head and r.value~='' and r.label..'|'..r.value or nil end
assert(values[2]=='Vitalist|Level 1' and values[11]=='Tachyon|Level 30' and values[3]==nil)
now='tachyon'; assert(p.rows(W)[11].value=='Chosen, level 30'); now=nil
levels={}
-- In the tab: the controller's and the keyboard's words, then the mouse.
local drawn,hovered={},nil
local tab=require('ui.kit.hub_help').new({id='modes',plain=true,words=function() return W end,
    rows={draw=function(specs,focus,detail,status) drawn={specs=specs,focus=focus,detail=detail,status=status} end,
        hovered=function() return hovered end,drop=function() end},
    pages=function() return {p} end,close=function() end,log=function() end})
local function nav(word) tab.nav(word); tab.draw() end
local function lit() return drawn.specs[drawn.focus] end
tab.enter(); tab.draw()
assert(lit().label=='Class')
nav('select')
assert(lit().label=='Vitalist' and drawn.specs[1].kind=='header' and drawn.status=='Class','headings are skipped')
nav('right')
assert(drawn.detail=='Heal pulse, Second wind' and #picks==0,drawn.detail)
nav('select')
assert(picks[1]=='vitalist' and drawn.detail==t.notes.vitalist and lit().value=='Chosen')
nav('down'); nav('down')
assert(lit().label=='Exoguard','the heading between is skipped')
hovered=3 -- Overseer
nav('click')
assert(picks[2]=='overseer' and lit().label=='Overseer' and lit().value=='Chosen' and drawn.specs[2].value=='')
nav('up'); nav('up')
assert(lit().label=='No class','up wraps to the last row')
refuse={'cooling',12}
nav('select')
assert(drawn.detail=='Not now: the tools of your class are ready again in 12 s.' and now=='overseer',drawn.detail)
refuse={'sbo off is active'} -- A reason with no words shows as it is.
nav('select')
assert(drawn.detail=='sbo off is active')
refuse=nil
nav('select')
assert(picks[3]=='none' and now==nil and drawn.detail==t.note_none and lit().value=='Chosen')
-- every reason that the module gives has its words, and no word is left over
local function source(path)
    local h=assert(io.open('mod/StellarBladeOnline/Scripts/fight/classes/'..path,'rb'))
    local s=h:read('a')
    h:close()
    return s
end
local given,n={},0
for why in (source('choice.lua')..source('wiring.lua')..source('tools/use.lua')
        ..source('ui/wheel.lua')):gmatch("return [%a ,]*'(%a+)'") do
    given[why]=true
    assert(t['why_'..why],why..': no words')
end
for key in pairs(t) do
    local why=key:match('^why_(%a+)$')
    if why then n=n+1; assert(given[why],key..': nobody gives it') end
end
assert(n==15,n..' reasons')
print('classes page_test ok')
