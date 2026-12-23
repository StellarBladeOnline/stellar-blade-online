-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/ui/title/view.lua with a fake kit: its pictures are the files under assets/, one a call, each on its
-- images, all again after a new build of the root. A missing one ends the loading and the name is plain text. What is
-- not seen is not drawn, a colour is written on change only, no text changes its size.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Motion=require('online.arrival.ui.title.motion')
local View=require('online.arrival.ui.title.view')
-- the files
local DIR='sbo/SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/Scripts/online/arrival/ui/title/'
local h=assert(io.open('assets/manifest.json','rb')); local manifest=h:read('a'); h:close()
local files={}
for name in manifest:gmatch('"'..DIR:gsub('%-','%%-')..'(%w+)%.png"') do files[name]=true end
for _,name in ipairs(Motion.PICTURES) do assert(files[name],name..': no file') files[name]=nil end
assert(next(files)==nil,'a file the title does not show')

local made,build,view,asked,answer,refuses
local function widget(kind)
    return function(_,_,str,_,_,colour)
        local w={kind=kind,s=kind=='text' and str or nil,on=true,tints=0,c=colour}
        w.show=function(on) w.on=on end
        w.move=function(x,y) w.x,w.y=x,y end
        w.size=function(a,b) assert(kind=='image') w.w,w.h=a,b end
        w.turn=function(a) w.angle=a end
        w.tint=function(c) assert(c~=w.c) w.c,w.tints=c,w.tints+1 end
        w.color=w.tint
        w.set=function(s) w.s=s end
        w.texture=function(t) w.t=t return not refuses end
        made[#made+1]=w
        return w
    end
end
local kit={add=function(name,_,f) assert(name=='title') build=f end,view=function() return view end}
local function root() made={} view=build({image=widget('image'),text=widget('text')}) end
local function fresh()
    view,asked,refuses,answer=nil,{},false,function(name) return 'texture '..name end
    return View.new({kit=kit,group='title',place={},import=function(name) asked[#asked+1]=name return answer(name) end})
end
local function drawn() local n=0 for _,w in ipairs(made) do if w.on and w.s~='' then n=n+1 end end return n end

local title=fresh()
title.load(); title.draw(1); assert(#asked==0 and not title.ready(),'no root yet')
root(); assert(drawn()==0)
for i,name in ipairs(Motion.PICTURES) do
    assert(not title.ready()); title.load(); assert(#asked==i and asked[i]==name,'one a call')
end
assert(title.ready()); title.load(); assert(#asked==#Motion.PICTURES,'none twice')
for i,r in ipairs(Motion.parts().back) do assert(made[i].t=='texture '..r.picture,i) end
-- drawn as motion.lua says
title.draw(2.3)
local p=Motion.at(2.3)
for i,r in ipairs(p.back) do
    local w=made[i]
    assert(w.on==(r.a>0),i)
    if w.on then assert(w.x==r.x and w.y==r.y and w.w==r.w and w.h==r.h and w.angle==r.turn and w.c.A==r.a
        and w.c.R==r.colour.R) end
end
for i,r in ipairs(p.online) do local w=made[18+i] assert(w.on and w.s==r.sign and w.x==r.x and w.y==r.y and w.c.A==1) end
local tints=made[5].tints; title.draw(2.31); assert(made[5].tints==tints and tints==1,'its colour is the same')
title.draw(Motion.LAST-0.01); assert(drawn()==0)
-- a new build of the root has no pictures: all again, plain until then
root(); assert(not title.ready())
for _=1,#Motion.PICTURES do title.load() end
assert(title.ready() and #asked==2*#Motion.PICTURES and made[1].t=='texture upper')
title.draw(1.3,'NAME'); assert(drawn()==1 and made[#made].s=='NAME' and made[#made].on,'the name alone')
title.draw(1.3); assert(drawn()>10 and made[#made].s=='','the title again')
-- too early is asked again. One that is missing or refused is asked once, and none after it
title=fresh(); root(); answer=function() end
title.load(); title.load(); assert(asked[2]=='S' and not title.ready())
answer=function(name) return name~='T' and name end
for _=1,20 do title.load() end
assert(asked[#asked]=='T' and #asked==4 and not title.ready())
title=fresh(); root(); refuses=true
for _=1,20 do title.load() end
assert(#asked==1 and not title.ready())
print('arrival title view_test ok')
