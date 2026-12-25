-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua's rlTintNew: world tiers' colours on every slot (body tint at
-- 1+(colour-1)*0.35, glow power 8), no glow on a placeholder slot. reset() gives a pooled body its materials back. The
-- test switches each turn one old write off. main.lua runs only in game, so this test loads RL_TINT and
-- rlTintNew from the source. Fake meshes, materials and instances stand in for the game's.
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
    function mid:SetScalarParameterValue(n,v) self.values[n]=v end
    function mid:K2_GetTextureParameterValue(n)
        local t=n=='Emissive' and self.parent.mask
        return t and {GetFName=function() return {ToString=function() return t end} end} or nil
    end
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
local function near(v,r,g,b) return math.abs(v.R-r)<1e-9 and math.abs(v.G-g)<1e-9 and math.abs(v.B-b)<1e-9 end

-- A body-tint class: 1+(colour-1)*0.35 as body tint and the glow at power 8. A slot with no glow mask of its own (the
-- placeholder texture of words): the body tint and no glow.
do
    local skin=material('M_Skin',{['Base Color Tint']=WHITE})
    skin.mask='T_Own_Mask'
    local marks=material('M_Marks',{EmissiveColor=WHITE})
    marks.mask='DefaultTexture_RGB'
    local c=enemy({skin,marks},{'Body','Glyphs'})
    local t,logs=make({})
    t.apply(c,'CH_BODY',RED)
    local a,b=c.Mesh.slots[1].values,c.Mesh.slots[2].values
    assert(near(a['Base Color Tint'],1,0.6675,0.6675) and near(a.EmissiveColor,1,0.05,0.05) and a.EmissivePower==8)
    assert(near(b['Base Color Tint'],1,0.6675,0.6675) and near(b.EmissiveColor,0,0,0) and b.EmissivePower==0)
    assert(#logs==1 and logs[1]=='TINT CH_BODY: base tint and glow, placeholder slots tinted: 1',logs[1])
    t.reset(c)
    assert(c.Mesh.slots[1]==skin and c.Mesh.slots[2]==marks,'materials back after reset')
    t.apply(c,'CH_BODY',RED)
    assert(#logs==1,'one line a class')
end

-- A glow class: the glow at power 8, no body tint but on its placeholder slots.
do
    local body,none,marks=material('M_Body'),material('M_None'),material('M_Marks')
    body.mask,marks.mask='T_Own_Mask','DefaultTexture_RGB'
    local c=enemy({body,none,marks},{})
    local t,logs=make({})
    t.apply(c,'CH_GLOW',RED)
    for i=1,2 do
        local v=c.Mesh.slots[i].values
        assert(near(v.EmissiveColor,1,0.05,0.05) and v.EmissivePower==8)
    end
    -- beside a placeholder slot the slot with its own mask gets the body tint too; one with no mask does not
    assert(near(c.Mesh.slots[1].values['Base Color Tint'],1,0.6675,0.6675),'the masked slot')
    assert(c.Mesh.slots[2].values['Base Color Tint']==nil,'the slot with no mask')
    local v=c.Mesh.slots[3].values
    assert(near(v['Base Color Tint'],1,0.6675,0.6675) and v.EmissivePower==0)
    assert(logs[1]=='TINT CH_GLOW: glow, placeholder slots tinted: 1',logs[1])
end

-- A body with placeholder slots alone glows nowhere: 5 times the colour as body tint on a floor tentacle,
-- the usual body tint on any other.
do
    local none,marks=material('M_None'),material('M_Marks')
    marks.mask='DefaultTexture_RGB'
    local c=enemy({none,marks},{})
    local t=make({})
    t.apply(c,'CH_M_NA_14_Blueprint_C',RED)
    assert(near(c.Mesh.slots[2].values['Base Color Tint'],5,0.25,0.25),'5 times the colour')
    assert(c.Mesh.slots[1].values['Base Color Tint']==nil)
end
do
    local none,marks=material('M_None'),material('M_Marks')
    marks.mask='DefaultTexture_RGB'
    local c=enemy({none,marks},{})
    local t=make({})
    t.apply(c,'CH_M_NA_05_Blueprint_C',RED)
    assert(near(c.Mesh.slots[2].values['Base Color Tint'],1,0.6675,0.6675),'the usual tint')
    assert(c.Mesh.slots[1].values['Base Color Tint']==nil)
end

-- A game instance already on the slot: reset writes the values from before back onto it.
do
    local mid=instance_of(material('M_Skin',{['Base Color Tint']=WHITE}))
    local c=enemy({mid},{'Body'})
    local t=make({})
    t.apply(c,'CH_BODY',RED)
    assert(c.Mesh.slots[1]==mid and near(mid.values['Base Color Tint'],1,0.6675,0.6675)
        and mid.values.EmissivePower==nil,
        'the existing instance is coloured, its glow power left alone')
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
