-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/voice/gestures.lua: Lily's gestures while she speaks to EVE's face, SB's own clips of EVE's skeleton
-- (hers). Her body runs SBO's realm AnimBP (zSBO_Realm_P, tools/realm/README.md): it stands her on the same idle and
-- its slot UpperSlot blends a clip over it from the spine up, so her feet stay. body.lua puts it on her. Without that
-- pak, or with a clip that is not in, she stands as before. core/keep.lua loads the clips and holds them.
local Gestures={BLEND=0.25,SLOT='UpperSlot',DIR='/Game/Art/Character/PC/CH_P_EVE_01/Animation/',
    ANIM='/Game/Mods/SBORealm/SBO_Realm_AnimBP.SBO_Realm_AnimBP_C'}
Gestures.CLIPS={joy='P_EVE_Talk_Joy',determined='Social/Social_New/P_EVE_Talk_Determination',
    explain='Social/Social_New/P_EVE_Talk_explanation',relaxed='Social/Social_New/P_EVE_Talk_Relaxed_Loop',
    hand='Social/P_EVE_Talk_Hand',smile='P_EVE_Talk_Smile',
    nod='Social/Social_New/P_EVE_Talk_Affirm02',ask='Social/P_EVE_Talk_question',
    up='event/Common/Cine_Common_Walk_End_Lookup', -- In the arrival's movie: she lifts her head to the sky
    sky='event/Common/Cine_Common_Idle_Lookup'} -- and keeps it up.
Gestures.FROM={up=1.2} -- s into a clip that it starts at: before it her head goes down first.
-- A line's key (voice.lua's keys) to its gesture. Her radio lines have none.
Gestures.LINES={intro_01='joy',intro_02='relaxed',intro_03='hand',intro_04='explain',intro_05='smile',intro_06='ask',
    answer_tour='determined',answer_later='smile'}
function Gestures.path(name)
    local c=Gestures.CLIPS[name]
    return c and Gestures.DIR..c..'.'..c:match('[^/]+$') or nil
end
-- What core/keep.lua holds: every clip and the AnimBP's class.
function Gestures.paths()
    local out={Gestures.ANIM}
    for name in pairs(Gestures.CLIPS) do out[#out+1]=Gestures.path(name) end
    table.sort(out)
    return out
end
-- o: anim() her AnimBP's instance while she stands on it, else nil; clip(path) the clip or nil; fname(text).
function Gestures.new(o)
    local self={}
    local playing=false
    local due=nil -- The line's gesture while she does not stand yet: at an arrival her body comes some seconds late.
    -- The gesture by its name, blended over the one before; nil: back to the idle. true, or false and why.
    function self.show(name)
        due=nil
        if not name and not playing then return true end
        playing=false
        local a=o.anim()
        if not a then return false,'Lily does not stand on the realm AnimBP' end
        if not name then
            a:StopSlotAnimation(Gestures.BLEND,o.fname(Gestures.SLOT))
            return true
        end
        local path=Gestures.path(name)
        local clip=path and o.clip(path)
        if not clip then return false,'no clip '..tostring(name) end
        a:PlaySlotAnimationAsDynamicMontage(clip,o.fname(Gestures.SLOT),Gestures.BLEND,Gestures.BLEND,1.0,1,-1.0,
            Gestures.FROM[name] or 0.0)
        playing=true
        return true
    end
    -- The gesture of the line key; a line without one, or nil: back to the idle.
    function self.line(key)
        local name=Gestures.LINES[key or '']
        local ok,why=self.show(name)
        if not ok then due=name end
        return ok,why
    end
    -- Each 250 ms: the gesture of a line that began before she stood.
    function self.tick()
        local name=due
        if name and not self.show(name) then due=name end
    end
    return self
end
return Gestures
