-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world.residents' copy of story/adam/body/gestures.lua, for any body with an idle clip.
-- world/residents/gestures.lua: a gesture now and then over the idle, SB's own clips. The idle and each gesture are
-- montages on the body's single node (game.lua's spawn starts the idle). It blends all montages of the slot
-- DefaultSlot. A new one fades the one before out in its own blend time (FAnimNode_SingleNode's Evaluate 0x143fe1330
-- and Montage_Play 0x143fa22a0, Ghidra on build 26123051, 21 December 2026). Under them is the reference pose, arms
-- out. So an idle must be on its way before a gesture ends. A montage must never start while two others still blend.
-- tick() keeps both rules.
local Gestures={BLEND=0.25,SLOT='DefaultSlot'}
Gestures.GAP=0.3 -- s between two montages: over one blend.
Gestures.EARLY=0.55 -- s before a gesture's end its idle starts: one blend and one 250 ms tick.
Gestures.LOOPS=1048576 -- An idle looped this often holds for hours (LoopCount 0 gives no montage).
-- The montage of a clip on the instance a, faded in.
function Gestures.play(a,clip,slot,loops)
    return a:PlaySlotAnimationAsDynamicMontage(clip,slot,Gestures.BLEND,Gestures.BLEND,1.0,loops,-1.0,0.0)
end
-- o: anim() the body's instance while its idle is a montage there, else nil; idle() its idle clip; clip(path) a
-- gesture's clip or nil; secs(clip) its length in s; slot() the engine's name of SLOT; now() in s.
function Gestures.new(o)
    local self={}
    local want=nil -- What starts next: a clip, or 'idle'.
    local from,ends=-1,nil -- When the last montage started, and when the idle is due, nil while the idle plays.
    function self.tick()
        local t=o.now()
        if ends and t>=ends then want=want or 'idle' end
        if not want or t-from<Gestures.GAP then return end
        local a,clip=o.anim(),want
        want,ends=nil,nil -- Before the engine's calls: one that raises is not tried again each tick.
        if not a then return end
        if clip=='idle' then Gestures.play(a,o.idle(),o.slot(),Gestures.LOOPS)
        else
            Gestures.play(a,clip,o.slot(),1)
            ends=t+o.secs(clip)-Gestures.EARLY
        end
        from=t
    end
    function self.busy() return ends~=nil or want~=nil end
    -- The clip once, then the idle again. A clip that is missing or a body with no montage changes nothing.
    function self.show(path)
        local clip=o.anim() and o.clip(path)
        if clip then want=clip end
    end
    return self
end
return Gestures
