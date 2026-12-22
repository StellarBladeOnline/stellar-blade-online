-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/burst/hud_icons.lua over fake slots: the class skill's drawn icon on its button's slot (slots 3 and 4
-- crossed), put again after SB's rebuild, SB's texture back for a button of EVE's own and at sbo off, the look over
-- every object at most once a RETRY s, a slot named by its Construct.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local HudIcons=require('fight.classes.burst.hud_icons')

assert(HudIcons.number('WB_MainHUD_Skill_BurstSlot_C /Engine/Transient.GameEngine.WB_MainHUD_Skill_C_1.WidgetTree.WB_Burst_Slot3')==3)
assert(HudIcons.number('WB_MainHUD_Skill_BurstSlot_C /Game/X.Default__WB_MainHUD_Skill_BurstSlot_C')==nil)
assert(HudIcons.number(nil)==nil)

local function object(name) return {name=name,GetAddress=function() return name end} end
local function img(tex)
    local i={Brush={ResourceObject=tex},puts=0}
    function i:SetBrushFromTexture(t,match) assert(match==false); self.Brush.ResourceObject=t; self.puts=self.puts+1 end
    return i
end
local sb={object('sb1'),object('sb2'),object('sb3'),object('sb4')}
local function slot(n)
    return {Image_Slot=img(sb[n]),Image_Slot_dim=img(sb[n]),
        GetFullName=function() return 'WB_MainHUD_Skill_BurstSlot_C /Engine/Transient.X.WidgetTree.WB_Burst_Slot'..n end}
end
local widgets={slot(1),slot(2),slot(3),slot(4)}
local ids,clock,finds,hooks,logs={},0,0,{},{}
local served=false
local keep={want=function() end,serves=function() return served end}
local icons=HudIcons.new({id=function(i) return ids[i] end,
    picture=function(id) if id~='nopic' then return object('tex_'..id) end end,keep=keep,
    hook=function(path,cb) hooks[#hooks+1]={path,cb} end,
    find=function() finds=finds+1; return widgets end,valid=function(x) return x end,
    now=function() return clock end,log=function(m) logs[#logs+1]=m end})

-- no class skill: no look, nothing changed
icons.tick(); assert(finds==0 and widgets[1].Image_Slot.puts==0)
-- buttons 1 and 3 hold class skills: slots 1 and 4 (button 3) get the icons, a look found them
ids={'heal_pulse',nil,'surge'}
icons.tick()
assert(finds==1)
assert(widgets[1].Image_Slot.Brush.ResourceObject.name=='tex_heal_pulse' and widgets[1].Image_Slot_dim.Brush.ResourceObject.name=='tex_heal_pulse')
assert(widgets[4].Image_Slot.Brush.ResourceObject.name=='tex_surge' and widgets[3].Image_Slot.puts==0)
-- the next tick changes nothing and looks no more
icons.tick(); assert(finds==1 and widgets[1].Image_Slot.puts==1)
-- SB's rebuild puts its own back: ours again
widgets[1].Image_Slot.Brush.ResourceObject=sb[1]
icons.tick(); assert(widgets[1].Image_Slot.Brush.ResourceObject.name=='tex_heal_pulse' and widgets[1].Image_Slot.puts==2)
-- button 1 back to EVE's own: SB's texture back
ids[1]=nil
icons.tick(); assert(widgets[1].Image_Slot.Brush.ResourceObject==sb[1] and widgets[1].Image_Slot_dim.Brush.ResourceObject==sb[1])
-- a skill without a picture yet leaves the slot alone
ids[2]='nopic'; icons.tick(); assert(widgets[2].Image_Slot.puts==0)
-- sbo off: every slot SB's again
icons.stop(); assert(widgets[4].Image_Slot.Brush.ResourceObject==sb[4])
-- SB's texture went meanwhile (nothing held it while ours showed), or another object took its address: neither goes into
-- the slot, which keeps ours until SB draws it again
for _,how in ipairs({'freed','other'}) do
    local gone={IsValid=function(x) return x.name~=nil end}
    local tex=setmetatable({name='sb_path',GetAddress=function() return 'a' end,
        GetFullName=function(x) return 'Texture2D '..x.name end},{__index=gone})
    local w={Image_Slot=img(tex),Image_Slot_dim=img(tex),GetFullName=slot(1).GetFullName}
    local skill='heal_pulse'
    local icons3=HudIcons.new({id=function(i) return i==1 and skill or nil end,picture=function() return object('ours') end,
        keep=keep,hook=function() end,find=function() return {w} end,
        valid=function(x) if x==nil or x.IsValid and not x:IsValid() then return nil end return x end,
        now=function() return 0 end,log=function() end})
    icons3.tick(); assert(w.Image_Slot.puts==1)
    if how=='freed' then tex.name=nil else tex.name='another_widget' end
    skill=nil; icons3.tick()
    assert(w.Image_Slot.puts==1 and w.Image_Slot_dim.puts==1,how)
end
-- a missing slot is looked for at most once a RETRY s
widgets={}; ids={'heal_pulse'}
local icons2=HudIcons.new({id=function(i) return ids[i] end,picture=function(id) return object('tex_'..id) end,keep=keep,
    hook=function(path,cb) hooks[#hooks+1]={path,cb} end,find=function() finds=finds+1; return widgets end,
    valid=function(x) return x end,now=function() return clock end,log=function(m) logs[#logs+1]=m end})
finds=0
icons2.tick(); icons2.tick(); assert(finds==1)
clock=clock+HudIcons.RETRY; icons2.tick(); assert(finds==2)
-- once the keep holds the class: one Construct hook; a slot it names gets the icon without a look
served=true; icons2.tick()
assert(#hooks==1 and hooks[1][1]==HudIcons.SLOT and logs[#logs]:find('hook on',1,true))
local s1=slot(1)
hooks[1][2]({get=function() return s1 end})
icons2.tick(); assert(finds==2 and s1.Image_Slot.Brush.ResourceObject.name=='tex_heal_pulse')
icons2.tick(); assert(#hooks==1)
print('classes hud_icons_test ok')
