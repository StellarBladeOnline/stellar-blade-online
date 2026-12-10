-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua's rlTintNew: the tier colour goes only on the slots that carry the parameter, with
-- each channel at 1.0 at most and no glow power. reset() gives a pooled body its materials back. The test switches each
-- turn one old write off. main.lua runs only in game, so this test loads RL_TINT and rlTintNew from the source. Fake
-- meshes, materials and instances stand in for the game's.
local src=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=src:read('a')
src:close()
-- From the line that starts with first to the next line that is only close (both at column 0).
local function chunk(first,close)
    local at=assert(s:find('\n'..first,1,true),first)
    local stop=assert(s:find('\n'..close..'\n',at+1,true),first..' end')
    return s:sub(at+1,stop+#close)
end
local env=setmetatable({},{__index=_G})
assert(load(chunk('RL_TINT = {','}'),'RL_TINT','t',env))()
assert(load(chunk('function rlTintNew(','end'),'rlTintNew','t',env))()
local Tint={new=env.rlTintNew}

local next_at=0
local function address() next_at=next_at+16 return next_at end
-- A material: its parameter defaults; a parameter it lacks reads (0,0,0,1).
local function material(name,params)
    local m={name=name,params=params or {},at=address()}
    function m:GetFName() return self.name end
    return m
end
local function instance_of(parent)
    local mid={parent=parent,values={},at=address(),dynamic=true}
    function mid:K2_GetVectorParameterValue(n)
        local v=self.values[n] or self.parent.params[n]
        return v and {R=v.R,G=v.G,B=v.B,A=v.A} or {R=0,G=0,B=0,A=1}
    end
    function mid:SetVectorParameterValue(n,v) self.values[n]=v end
    function mid:GetFName() return 'MID_'..self.parent.name end
    return mid
end
local function enemy(slots,names)
    local mesh={slots=slots,names=names,at=address(),wide={},scalar={},made=0}
    function mesh:GetNumMaterials() return #self.slots end
    function mesh:GetMaterial(i) return self.slots[i+1] end
    function mesh:SetMaterial(i,m) self.slots[i+1]=m end
    function mesh:GetMaterialSlotNames() return self.names end
    function mesh:CreateDynamicMaterialInstance(i,source)
        self.slots[i+1]=source
        local m=self.slots[i+1]
        if m.dynamic then return m end
        self.made=self.made+1
        local mid=instance_of(m)
        self.slots[i+1]=mid
        return mid
    end
    function mesh:SetVectorParameterValueOnMaterials(n,v)
        self.wide[#self.wide+1]={n,v}
        for i,m in ipairs(self.slots) do
            if not m.dynamic then self.slots[i]=instance_of(m) end
            self.slots[i].values[n]=v
        end
    end
    function mesh:SetScalarParameterValueOnMaterials(n,v) self.scalar[#self.scalar+1]={n,v} end
    return {Mesh=mesh,at=address()}
end
local U={
    valid=function(o) return o end,
    address=function(o) return o.at end,
    each=function(a,f) for i,v in ipairs(a or {}) do f(i,v) end end,
    text=function(n) return n end,
}
local WHITE={R=1,G=1,B=1,A=1}
local RED={1.00,0.05,0.05}
local function make(f)
    local logs={}
    local t=Tint.new({U=U,FName=function(n) return n end,log=function(l) logs[#logs+1]=l end,
        flags=function() return f end,base_classes={CH_BODY=true}})
    return t,logs
end
local function max_channel(v) return math.max(v.R,v.G,v.B) end

-- A body-tint class: only the slot with 'Base Color Tint' gets a colour, blended toward red, every channel <= 1.
do
    local skin=material('M_Skin',{['Base Color Tint']=WHITE,EmissiveColor={R=0.5,G=0.5,B=0.5,A=1}})
    local marks=material('M_Marks',{EmissiveColor={R=1,G=1,B=1,A=1}})
    local c=enemy({skin,marks},{'Body','Glyphs'})
    local t,logs=make({})
    t.apply(c,'CH_BODY',RED)
    local s0,s1=c.Mesh.slots[1],c.Mesh.slots[2]
    assert(s0.dynamic and s1==marks,'only the skin slot is an instance')
    local v=s0.values['Base Color Tint']
    assert(v and max_channel(v)<=1 and v.R>0.9 and v.G<0.3 and v.A==1,'blended toward red, under 1.0')
    assert(s0.values.EmissiveColor==nil,'no glow write on a body-tint class')
    assert(#c.Mesh.wide==0 and #c.Mesh.scalar==0,'no every-slot write, no glow power')
    assert(#logs==2 and logs[1]:find('TINT MAT CH_BODY [0/2] slot=Body mat=M_Skin',1,true) and logs[1]:find('coloured')
        and logs[2]:find('slot=Glyphs mat=M_Marks',1,true) and logs[2]:find('left alone'),'one MAT line a slot')
    -- reset: the pooled body has its own materials back.
    t.reset(c)
    assert(c.Mesh.slots[1]==skin and c.Mesh.slots[2]==marks,'materials back after reset')
    -- A second body of the class: no MAT line again, only the planned slot made.
    local c2=enemy({material('M_Skin',skin.params),material('M_Marks',marks.params)},{'Body','Glyphs'})
    t.apply(c2,'CH_BODY',RED)
    assert(#logs==2,'the class is learnt once')
    assert(c2.Mesh.made==1 and not c2.Mesh.slots[2].dynamic,'second body: only slot 0 made an instance')
end

-- A glow class: 'EmissiveColor' only where the glow is on, times its brightness, never 'EmissivePower'.
do
    local body=material('M_Body',{EmissiveColor={R=0.4,G=0.2,B=0.1,A=1}})
    local dark=material('M_Dark',{EmissiveColor={R=0,G=0,B=0,A=1}})
    local c=enemy({body,dark},{'Body','Eyes'})
    local t=make({})
    t.apply(c,'CH_GLOW',RED)
    local v=c.Mesh.slots[1].values.EmissiveColor
    assert(v and math.abs(v.R-0.4)<1e-9 and max_channel(v)<=0.4,'colour times the glow brightness')
    assert(c.Mesh.slots[2]==dark,'a slot whose glow is off is left alone')
    assert(#c.Mesh.scalar==0,'no EmissivePower')
end

-- A game instance already on the slot: reset writes the values from before back onto it.
do
    local mid=instance_of(material('M_Skin',{['Base Color Tint']=WHITE}))
    local c=enemy({mid},{'Body'})
    local t=make({})
    t.apply(c,'CH_BODY',RED)
    assert(c.Mesh.slots[1]==mid and mid.values['Base Color Tint'].G<0.3,'the existing instance is coloured')
    t.reset(c)
    assert(mid.values['Base Color Tint'].G==1,'its value from before is back')
end

-- A body at a reused address: reset() and apply() never touch the old body's instance or put its material back.
do
    local function watched(mid)
        local calls=0
        local set=mid.SetVectorParameterValue
        mid.SetVectorParameterValue=function(self,...) calls=calls+1 return set(self,...) end
        return function() return calls end
    end
    local skin=material('M_Skin',{['Base Color Tint']=WHITE})
    local c=enemy({skin},{'Body'})
    local t=make({})
    t.apply(c,'CH_BODY',RED)
    local old_mid=c.Mesh.slots[1]
    local count=watched(old_mid)
    -- A new body with a new mesh at the same actor address.
    local skin2=material('M_Skin',skin.params)
    local c2=enemy({skin2},{'Body'})
    c2.at=c.at
    t.reset(c2)
    assert(count()==0 and c2.Mesh.slots[1]==skin2,'reset: new mesh, old instance untouched, slot untouched')
    -- Same actor and mesh address, the slot no longer holds the saved instance.
    t.apply(c,'CH_BODY',RED)
    local mid2=c.Mesh.slots[1]
    count=watched(mid2)
    local other=material('M_Other',{})
    c.Mesh.slots[1]=other
    t.reset(c)
    assert(count()==0 and c.Mesh.slots[1]==other,'reset: slot replaced, saved instance untouched')
    -- apply() makes a fresh instance of the slot's material now instead of writing to the saved one.
    t.apply(c,'CH_BODY',RED)
    local mid3=c.Mesh.slots[1]
    count=watched(mid3)
    c.Mesh.slots[1]=skin2
    t.apply(c,'CH_BODY',RED)
    assert(count()==0 and c.Mesh.slots[1]~=mid3 and c.Mesh.slots[1].parent==skin2,'apply: replaced slot gets a new instance')
    -- clear() drops every record: reset after it writes nothing.
    local live_mid=c.Mesh.slots[1]
    count=watched(live_mid)
    t.clear()
    t.reset(c)
    assert(count()==0 and c.Mesh.slots[1]==live_mid,'clear: no record left')
end

-- Switches: one old write at a time; each switch logged once.
do
    local function run(f,cls)
        local c=enemy({material('M_Skin',{['Base Color Tint']=WHITE}),material('M_Marks',{})},{'Body','Glyphs'})
        local t,logs=make(f)
        t.apply(c,cls,RED)
        t.apply(c,cls,RED)
        return c.Mesh,logs,c,t
    end
    local m,logs=run({tintoff=true},'CH_BODY')
    assert(#m.wide==0 and m.made==0 and not m.slots[1].dynamic,'tintoff: nothing written')
    assert(#logs==1 and logs[1]=='TINT switch tintoff is on','tintoff logged once')
    local m2,_,c,t=run({tintold=true},'CH_BODY')
    assert(m2.wide[1][1]=='Base Color Tint' and math.abs(m2.wide[1][2].X-1.8)<1e-9 and m2.wide[2][1]=='EmissiveColor','tintold: old x 1.8')
    t.reset(c)
    assert(not m2.slots[1].dynamic and not m2.slots[2].dynamic,'tintold: every slot back after reset')
    m=run({tintnoboost=true},'CH_BODY')
    assert(m.wide[1][2].X==1,'tintnoboost: the colour as it is')
    m=run({tintbaseonly=true},'CH_BODY')
    assert(#m.wide==2 and m.wide[1][1]=='Base Color Tint' and m.wide[2][1]=='Base Color Tint','tintbaseonly: body tint only')
    m=run({tintglowonly=true},'CH_BODY')
    assert(#m.wide==2 and m.wide[1][1]=='EmissiveColor','tintglowonly: glow colour only')
    m=run({tintold=true},'CH_GLOW')
    assert(m.scalar[1][1]=='EmissivePower' and m.scalar[1][2]==4.0,'tintold: glow power 4 on a glow class')
    m=run({tintnoglow=true},'CH_GLOW')
    assert(#m.scalar==0 and m.wide[1][1]=='EmissiveColor','tintnoglow: no EmissivePower')
end

-- main.lua's applyTier and resetLook call it. The every-slot writes and the glow power stay only in the old path that
-- the switches bring back.
do
    assert(s:find('rlTint.apply(c, className(c), T.color)',1,true),'applyTier uses rlTintNew')
    assert(s:find('rlTint.reset(c)',1,true),'resetLook resets the tint')
    local at=assert(s:find('\n    local function old(r, cls, col, f)',1,true))
    local stop=assert(s:find('\n    end\n',at+1,true))
    local rest=s:sub(1,at)..s:sub(stop)
    assert(not rest:find(':SetScalarParameterValueOnMaterials(',1,true),'no glow power outside the old path')
    assert(not rest:find(':SetVectorParameterValueOnMaterials(',1,true),'no every-slot write outside the old path')
    assert(s:find('tintflags.txt',1,true),'the switches have a file SBO reads')
end
print('tint_test ok')
