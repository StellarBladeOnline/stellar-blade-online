-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/{art,pictures,shell}.lua: every drawing art.lua lists is a file under assets/ and no file there is
-- unlisted, all 64 skills' icons among them; every class has its painting; the drawings read one a call, one a screen
-- asked for first, a missing one once, all again after a new build of the root; the two lines of a centred text.
local F=dofile('tests/lua/fight/classes/ui/screens.lua')
local Art=require('fight.classes.ui.art')
local Pictures=require('fight.classes.ui.pictures')
local Shell=require('fight.classes.ui.shell')
local Classes=require('fight.classes.classes')
local Nodes=require('fight.classes.progress.skill_nodes')
local Page=require('fight.classes.ui.steps_page')
-- the files
local DIR='sbo/SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/Scripts/fight/classes/'
local h=assert(io.open('assets/manifest.json','rb')); local manifest=h:read('a'); h:close()
local files,listed={},{}
for path in manifest:gmatch('"'..DIR:gsub('%-','%%-')..'([%w_/]+)%.png"') do files[path]=true end
local list=Art.pictures()
for _,p in ipairs(list) do
    local path=p[1]..'/'..p[2]
    assert(files[path],path..': no file'); assert(not listed[path],path..': listed twice'); listed[path]=true
end
for path in pairs(files) do assert(listed[path],path..': shown nowhere') end
assert(#list==8+64+1+8+6+11+41,#list)
for id,e in pairs(Nodes) do
    for i,node in ipairs(e.nodes) do assert(listed['kinds/'..Page.kind(id,node)],id..' '..i) end
end
for _,c in ipairs(Classes.LIST) do
    local p,scale=Art.painting(c.id)
    assert(p:find('^/Game/Art/UI/Texture/ArtBook/') and scale>=1 and Art.ROLE[c.pair],c.id)
end
assert(#Art.paths()==13)
-- the drawings
local asked,answer={},{}
local pics=Pictures.new({kit=F.kit,list={{'a','x'},{'a','y'},{'b','z'}},import=function(folder,name)
    asked[#asked+1]=folder..'/'..name
    return answer[folder..'/'..name]
end})
assert(not pics.step() and #asked==1 and pics.get('a','x')==nil,'not yet: asked again')
answer['a/x'],answer['a/y'],answer['b/z']='X',false,'Z'
assert(not pics.step() and pics.get('a','x')=='X' and #asked==2,'one a call')
assert(not pics.step() and not pics.step() and pics.step() and #asked==4,'a missing one is asked once')
assert(pics.get('a','y')==nil and pics.get('b','z')=='Z' and pics.get('c','x')==nil)
F.rebuild(); assert(pics.get('a','x')==nil); for _=1,3 do pics.step() end; assert(pics.get('b','z')=='Z' and pics.step())
-- one a screen asks for goes before the others
F.rebuild(); asked={}
assert(pics.get('b','z')==nil); pics.step(); pics.step()
assert(asked[1]=='b/z' and asked[2]=='a/x' and pics.get('b','z')=='Z')
-- the lines
local function two(s,most) return table.concat({Shell.two(s,most)},'|') end
assert(two('Short.',10)=='Short.|' and two('One two. Three four five',16)=='One two.|Three four five')
assert(two('aaa bbb ccc ddd',12)=='aaa bbb|ccc ddd','the middle')
assert(two('回復する。敵を止める。',12)=='回復する。|敵を止める。' and two('一二三四五六',8)=='一二三|四五六')
assert(Shell.columns('ab一')==4 and Shell.columns('ที่')==1)
print('classes ui art_test ok')
