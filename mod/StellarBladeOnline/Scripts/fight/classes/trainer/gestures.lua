-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.classes' copy of online/tour/voice/gestures.lua (Lily's), cut to what Lieutenant Aria needs.
-- fight/classes/trainer/gestures.lua: Aria's gestures while she speaks, SB's own clips of EVE's skeleton (hers). Her
-- mask hides her mouth. Her body runs SBO's realm AnimBP (zSBO_Realm_P, tools/realm/README.md): it stands her on the same
-- idle and its slot UpperSlot blends a clip over it from the spine up. body.lua puts it on her. Without that pak, or
-- with a clip that is not in, she stands as before. core/keep.lua loads the clips and holds them.
local Gestures={BLEND=0.25,SLOT='UpperSlot',DIR='/Game/Art/Character/PC/CH_P_EVE_01/Animation/',LONG=5,
    ANIM='/Game/Mods/SBORealm/SBO_Realm_AnimBP.SBO_Realm_AnimBP_C'}
-- Seen under her cape in game on 21 December 2026: Social_New's Affirm and Denial do not show, these do.
Gestures.CLIPS={talk='Social/Social_New/P_EVE_Talk_Serious_Loop',arms='P_EVE_Talk_Arms',hand='Social/P_EVE_Talk_Hand',
    sure='Social/Social_New/P_EVE_Talk_Determination',no='P_EVE_Talk_Denial',resolve='Social/P_EVE_Talk_Resolve',
    reach='P_EVE_Talk_Request',
    up='event/Common/Cine_Common_Walk_End_Lookup'} -- The arrival's movie shows her so: up to the sky.
Gestures.NEXT={arms='sure',sure='hand',hand='arms'} -- The turns of the lines without one of their own.
-- By a line's name in talk.lua's waves (<kind>_<set>_<line>) or by its kind alone. The others take turns.
Gestures.LINES={first_01_01='arms',first_01_03='resolve',first_online_01_04='hand',changed_to='sure',respec_ask='hand',
    respec_ask_solo='hand',respec_nothing='no'}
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
-- The gesture of the line wave (talk.lua's names) that shows for secs s: nil for EVE's lines. last: the one before.
function Gestures.pick(wave,secs,last)
    local line=(wave or ''):match('^SBO_Aria_(.+)_aria_VO$')
    if not line then return nil end
    local kind=line:gsub('_%d%d_%d%d$',''):gsub('^(changed_to)_%a+$','%1')
    local name=Gestures.LINES[line] or Gestures.LINES[kind]
    if name then return name end
    if secs>Gestures.LONG and last~='talk' then return 'talk' end
    return Gestures.NEXT[last] or 'arms'
end
-- o: anim() her AnimBP's instance while she stands on it, else nil; clip(path) the clip or nil; fname(text).
function Gestures.new(o)
    local self={}
    local playing,last=false,nil
    -- The gesture by its name, blended over the one before; nil: back to the idle. true, or false and why.
    function self.show(name)
        if not name and not playing then return true end
        playing=false
        local a=o.anim()
        if not a then return false,'Aria does not stand on the realm AnimBP' end
        if not name then
            a:StopSlotAnimation(Gestures.BLEND,o.fname(Gestures.SLOT))
            return true
        end
        local path=Gestures.path(name)
        local clip=path and o.clip(path)
        if not clip then return false,'no clip '..tostring(name) end
        a:PlaySlotAnimationAsDynamicMontage(clip,o.fname(Gestures.SLOT),Gestures.BLEND,Gestures.BLEND,1.0,1,-1.0,0.0)
        playing=true
        return true
    end
    -- The gesture of a line of the talk. EVE's line, or nil: a gesture plays to its end, the talk loop stops.
    function self.line(wave,secs)
        local name=Gestures.pick(wave,secs,last)
        if not name and last~='talk' then return true end
        last=name or last
        return self.show(name)
    end
    return self
end
return Gestures
