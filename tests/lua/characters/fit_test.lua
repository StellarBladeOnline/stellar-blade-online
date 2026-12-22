-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- A follower on a leader component (characters/fit.lua) over a fake actor: a new one is attached to the leader with
-- SnapToTarget, follows its pose (forced), takes its bounds, has no collision, starts hidden and carries the tag; a
-- second call and a new Lua load find it by its tag and its parent; one on another leader is not taken; a tag that
-- does not hold is said; a failing call destroys what it made, a collision that does not turn off too. find answers
-- the tagged follower or nil. A second tag on the same leader makes and finds a follower of its own. wear puts the
-- mesh, shows every section of each LOD, clears the old overrides, sets the material objects given, follows again and
-- shows; empty hides with no mesh and no override. hide keeps the option before, sets 0 and hides; show gives both
-- back. overrides lists the held slots 0-based.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
FName=function(x) return x end
local addresses=0
local function obj(path)
    addresses=addresses+1
    local o={path=path,alive=true,addr=addresses}
    function o:type() return 'UObject' end
    function o:IsValid() return self.alive end
    function o:GetAddress() return self.addr end
    function o:GetFullName() return 'Object '..self.path end
    return o
end
local CLASS=obj('/Script/Engine.SkeletalMeshComponent')
StaticFindObject=function(path) return path==CLASS.path and CLASS or nil end
local function component(path)
    local c=obj(path)
    c.OverrideMaterials,c.ComponentTags,c.calls,c.bHiddenInGame={},{},{},false
    c.VisibilityBasedAnimTickOption=3
    -- Rendering (characters/fit.lua's look): a new component's engine defaults; the studio body's set by the pak.
    c.LightingChannels={bChannel0=true,bChannel1=false,bChannel2=false,bChannel3=false}
    c.CastShadow,c.bRenderCustomDepth,c.CustomDepthStencilValue=true,false,0
    function c:SetLightingChannels(a,b,d) -- Channels 0 to 2 only, as SB's.
        local l=self.LightingChannels
        l.bChannel0,l.bChannel1,l.bChannel2=a,b,d
        self.channel_sets=(self.channel_sets or 0)+1
    end
    function c:SetCastShadow(x) self.CastShadow=x end
    function c:SetRenderCustomDepth(x) self.bRenderCustomDepth=x end
    function c:SetCustomDepthStencilValue(x) self.CustomDepthStencilValue=x end
    local function did(x) c.calls[#c.calls+1]=x end
    function c:SetSkeletalMesh(m,reset) assert(reset==true); did('mesh'); self.SkeletalMesh=m end
    function c:SetHiddenInGame(h,children) assert(children==false); did('hidden'); self.bHiddenInGame=h end
    function c:SetMaterial(i,m)
        did('material')
        for j=#self.OverrideMaterials+1,i do self.OverrideMaterials[j]=false end
        self.OverrideMaterials[i+1]=m or false
    end
    function c:SetMasterPoseComponent(leader,force) assert(force==true); did('master'); self.leader=leader end
    function c:K2_AttachToComponent(to,socket,l,r,s,weld)
        assert(socket=='None' and l==2 and r==2 and s==2 and weld==true); did('attach'); self.parent=to
    end
    function c:GetAttachParent() return self.parent end
    function c:SetCollisionEnabled(n) if not self.stuck then self.collision=n end end
    function c:GetCollisionEnabled() return self.collision or 1 end
    function c:GetNumLODs() return self.lods or 1 end
    -- A section hidden by an earlier look stays hidden on a new mesh unless shown (the closet's show_only).
    c.hidden_sections={}
    function c:ShowAllMaterialSections(lod) did('sections '..lod); self.hidden_sections[lod]=nil end
    function c:ComponentHasTag(tag) for _,t in ipairs(self.ComponentTags) do if t==tag then return true end end end
    function c:K2_DestroyComponent() self.alive=false end
    return c
end
local function actor()
    local a=obj('/Game/Maps/A/A_P.A_P:PersistentLevel.Studio')
    a.made={}
    function a:AddComponentByClass(cls,manual,tr,deferred)
        assert(cls==CLASS and manual==true and deferred==false and tr.Scale3D.X==1)
        if self.refuse then return nil end
        local c=component(self.path..'.Fit_'..(#self.made+1))
        if self.break_attach then function c:K2_AttachToComponent() error('attach refused',0) end end
        c.stuck=self.stuck
        if self.untagged then setmetatable(c.ComponentTags,{__newindex=function() end}) end
        self.made[#self.made+1]=c
        return c
    end
    function a:GetComponentsByTag(cls,tag)
        assert(cls==CLASS)
        local out={}
        for _,c in ipairs(self.made) do if c.alive and c:ComponentHasTag(tag) then out[#out+1]=c end end
        return out
    end
    return a
end
local Fit=require('characters.fit')
assert(Fit.TAG=='SBOFit' and Fit.ALWAYS==0)

-- A new follower: attached, following, bounds, no collision, hidden, tagged.
local a=actor()
local leader=component('/Game/Maps/A/A_P.A_P:PersistentLevel.Studio.Mesh_Body')
local c,why=Fit.follower(a,leader)
assert(c==a.made[1] and why==nil,'One made, its tag held')
assert(c.parent==leader and c.leader==leader and c.bUseBoundsFromMasterPoseComponent==true and c.collision==0)
assert(c.bHiddenInGame==true,'Hidden until it wears something')
assert(c.ComponentTags[1]=='SBOFit')
-- Found again: no second one, also from a new Lua load.
assert(Fit.follower(a,leader)==c and #a.made==1,'Found by its tag')
package.loaded['characters.fit']=nil
Fit=require('characters.fit')
assert(Fit.follower(a,leader)==c and #a.made==1,'A new Lua load finds it too')
-- A tagged follower of another leader is not taken.
local other=component('/Game/Maps/A/A_P.A_P:PersistentLevel.Studio.Lily_Mesh_Body')
local c2=Fit.follower(a,other)
assert(c2~=c and #a.made==2 and c2.parent==other,'Another leader: its own follower')
-- A tag that does not hold: said, the component kept.
a=actor()
a.untagged=true
c,why=Fit.follower(a,leader)
assert(c and why=='the tag did not hold',tostring(why))
-- A failing call: what it made is destroyed, the error raised.
a=actor()
a.break_attach=true
local ok,e=pcall(Fit.follower,a,leader)
assert(not ok and e=='attach refused' and a.made[1].alive==false,'Destroyed on a failing call')
a=actor()
a.refuse=true
ok,e=pcall(Fit.follower,a,leader)
assert(not ok and e=='no follower component made')
-- Its collision does not turn off: SB's physics blend would reach its bodies. Destroyed, the error raised.
a=actor()
a.stuck=true
ok,e=pcall(Fit.follower,a,leader)
assert(not ok and tostring(e):find('its collision did not turn off',1,true) and a.made[1].alive==false,tostring(e))
-- find: the tagged follower of that leader, or nil.
a=actor()
assert(Fit.find(a,leader)==nil)
c=Fit.follower(a,leader)
assert(Fit.find(a,leader)==c and Fit.find(a,other)==nil)
-- A second tag on the same leader (the stage's neck band, SBOFitNeck): its own follower, both found apart, also from a
-- new Lua load. SBOFit is the tag without one.
local band,band_why=Fit.follower(a,leader,'SBOFitNeck')
assert(band~=c and band_why==nil and #a.made==2 and band.parent==leader and band.leader==leader
    and band.ComponentTags[1]=='SBOFitNeck' and band.bHiddenInGame==true,'A follower of its own for the second tag')
package.loaded['characters.fit']=nil
Fit=require('characters.fit')
assert(Fit.follower(a,leader)==c and Fit.follower(a,leader,'SBOFitNeck')==band and #a.made==2,'Found apart')
assert(Fit.find(a,leader)==c and Fit.find(a,leader,'SBOFitNeck')==band and Fit.find(a,other,'SBOFitNeck')==nil)

-- wear: the mesh, the old overrides off, the objects given, the leader followed again, shown.
a=actor()
c=Fit.follower(a,leader)
local old,suit,mid=obj('/Game/Old.Old'),obj('/Game/Suit.Suit'),obj('/Transient.MID_1')
c:SetMaterial(3,old)
c.calls={}
c.lods,c.hidden_sections=2,{[0]=true,[1]=true} -- A closet look hid sections of both LODs.
Fit.wear(c,suit,{{slot=1,m=mid}},leader)
assert(c.SkeletalMesh==suit and c.OverrideMaterials[2]==mid and not c.OverrideMaterials[4],'Old override off')
assert(c.bHiddenInGame==false and c.leader==leader)
assert(next(c.hidden_sections)==nil,'Every section of each LOD shown')
local order=table.concat(c.calls,',')
assert(order:find('^mesh,sections 0,sections 1,') and order:find('master',1,true),
    'The sections after the mesh, the leader followed after them: '..order)
-- overrides and clear.
local list=Fit.overrides(c)
assert(#list==1 and list[1].slot==1 and list[1].m==mid,'0-based slots')
mid.alive=false
assert(#Fit.overrides(c)==0,'A freed object holds nothing')
mid.alive=true
-- empty: hidden, no mesh, no override.
Fit.empty(c)
assert(c.bHiddenInGame==true and c.SkeletalMesh==nil and #Fit.overrides(c)==0)

-- hide and show: the option before kept and given back.
local was=Fit.hide(leader)
assert(was==3 and leader.VisibilityBasedAnimTickOption==0 and leader.bHiddenInGame==true)
Fit.show(leader,was)
assert(leader.VisibilityBasedAnimTickOption==3 and leader.bHiddenInGame==false)
Fit.hide(leader)
Fit.show(leader,nil)
assert(leader.VisibilityBasedAnimTickOption==0 and leader.bHiddenInGame==false,'nil leaves the option')
-- look: the leader's four channels (bChannel3 on the field), shadow and custom depth; a change of channel 3 alone
-- turns channel 0 over and back so the render state is made again; a leader whose channels do not read leaves them.
local lead=component('/Game/Maps/A/A_P.A_P:PersistentLevel.Studio.Body')
lead.LightingChannels,lead.CastShadow,lead.bRenderCustomDepth,lead.CustomDepthStencilValue=
    {bChannel0=true,bChannel1=true,bChannel2=false,bChannel3=true},false,true,1
local fol=component('/Game/Maps/A/A_P.A_P:PersistentLevel.Studio.Fit_look')
local said=Fit.look(fol,lead)
local ch=fol.LightingChannels
assert(ch.bChannel0 and ch.bChannel1 and not ch.bChannel2 and ch.bChannel3,"The leader's four channels")
assert(fol.CastShadow==false and fol.bRenderCustomDepth==true and fol.CustomDepthStencilValue==1)
assert(said=="channels 1101 (the body's), shadow 0, custom depth 1 stencil 1",said)
assert(fol.channel_sets==1,'One set: channels 0 to 2 changed')
fol.channel_sets=0
ch.bChannel3=false -- Only channel 3 differs now.
said=Fit.look(fol,lead)
assert(ch.bChannel3 and ch.bChannel0 and fol.channel_sets==2,'Channel 0 turned over and back: '..fol.channel_sets)
fol.channel_sets=0
Fit.look(fol,lead)
assert(fol.channel_sets==1,'Nothing differs: one set')
-- A bChannel3 write that does not hold is said.
local stuck=component('/Game/Maps/A/A_P.A_P:PersistentLevel.Studio.Fit_stuck')
stuck.LightingChannels=setmetatable({bChannel0=true,bChannel1=false,bChannel2=false},{__index=function(_,k)
    if k=='bChannel3' then return false end end,__newindex=function() end})
said=Fit.look(stuck,lead)
assert(said:find("^channels 1101 %(the body's%), read back 1100"),said)
-- A leader whose channels do not read: the follower's left.
local blind=component('/Game/Maps/A/A_P.A_P:PersistentLevel.Studio.Body2')
blind.LightingChannels={}
local fol2=component('/Game/Maps/A/A_P.A_P:PersistentLevel.Studio.Fit_look2')
said=Fit.look(fol2,blind)
assert(said:find("^channels left 1000: the body's did not read") and fol2.channel_sets==nil,said)
print('characters_fit_test ok')
