-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/replay/credits.lua: SB's credits can be closed once an ending counts, and only then, with SB's hint shown.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local won,list,lines,read=false,nil,{},0
local c=require('story.replay.credits').new({won=function() return won end,
    all=function() read=read+1 return list end,log=function(l) lines[#lines+1]=l end})
local function yes() return true end
local function widget(set)
    local hint={vis=2,sets=0,IsValid=yes}
    function hint:GetVisibility() return self.vis end
    function hint:SetVisibility(v) self.vis=v self.sets=self.sets+1 end
    local w={bAllowClose=false,bNotifyEndScroll=false,said={},IsValid=yes,HB_Close=hint}
    for k,v in pairs(set or {}) do w[k]=v end
    function w:EventChangeCloseAllow(on) self.said[#self.said+1]=on end
    return w
end
local w=widget()
list={w}
c.tick()
assert(read==0 and not w.bAllowClose and w.HB_Close.vis==2,'nothing is looked for before the ending counts')
won,list=true,nil
c.tick()
assert(read==1 and #lines==0,'the credits are not open yet')
local gone,over=widget({IsValid=function() return false end}),widget({bNotifyEndScroll=true})
list={gone,over,w}
c.tick()
assert(w.bAllowClose==true and #w.said==1 and w.said[1]==true and #lines==1 and w.HB_Close.vis==4)
assert(not gone.bAllowClose and not over.bAllowClose and over.HB_Close.vis==2,'a gone widget and ended credits are left alone')
c.tick() c.tick()
assert(#w.said==1 and #lines==1 and w.HB_Close.sets==1,'allowed and shown once')
w.HB_Close.vis=2
c.tick()
assert(w.HB_Close.vis==4 and #w.said==1,'a hint SB hid again comes back')
list={widget({HB_Close={IsValid=function() return false end}})}
c.tick()
assert(list[1].bAllowClose==true,'credits with no hint yet can be closed')
print('story.replay_credits_test ok')
