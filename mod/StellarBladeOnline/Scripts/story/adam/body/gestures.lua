-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/body/gestures.lua: Adam's gestures while he speaks, SB's own clips of him. No AnimBP of his has a slot, so
-- his idle and each gesture are montages on his body's single node (game.lua's stand starts the idle). It blends all
-- montages of the slot DefaultSlot. A new one fades the one before out in its own blend time (FAnimNode_SingleNode's
-- Evaluate 0x143fe1330 and Montage_Play 0x143fa22a0, Ghidra on build 26123051, 21 December 2026). Under them is the
-- reference pose, arms out. So an idle must be on its way before a gesture ends. A montage must never start while two
-- others still blend. tick() keeps both rules. core/keep.lua loads the clips and holds them.
local Gestures={BLEND=0.25,SLOT='DefaultSlot',DIR='/Game/Art/Character/NPC/CH_NPC_Adam_01/Animation/Social/'}
Gestures.GAP=0.3 -- s between two montages: over one blend.
Gestures.EARLY=0.55 -- s before a gesture's end its idle starts: one blend and one 250 ms tick.
Gestures.LOOPS=1048576 -- An idle looped this often holds for hours (LoopCount 0 gives no montage).
Gestures.IDLE='N_Adam_Idle'
-- The clip's file, its length in s and, where it does not start at its beginning, the second it starts at.
-- talk: N_Adam_Talk_01 hardly moves (seen in game on 21 December 2026). guide points over his shoulder, to the pod.
Gestures.CLIPS={talk={'N_Adam_Talk_03',9.4},
    notice={'Social_New/N_Adam_Talk_Notice',4.37},guide={'Social_New/N_Adam_Talk_Guide',3.07},
    nod={'N_Adam_Stand_Affirm2',1.5},no={'Social_New/N_Adam_Talk_Denial',3.33},
    bow={'Social_New/N_Adam_Talk_Bow',4.67},
    raise={'Social_New/N_Adam_Talk_Notice',4.37,0.75}} -- In the arrival's movie: his head goes up at once.
-- talk.lua's lines, <set>_<number>. A line without one goes by its length.
Gestures.LINES={first_01='notice',first_02='guide',none_01='no'}
local function path(file) return Gestures.DIR..file..'.'..file:match('[^/]+$') end
Gestures.IDLE_PATH=path(Gestures.IDLE)
function Gestures.path(name) return Gestures.CLIPS[name] and path(Gestures.CLIPS[name][1]) or nil end
function Gestures.paths()
    local out={Gestures.IDLE_PATH}
    for name in pairs(Gestures.CLIPS) do out[#out+1]=Gestures.path(name) end
    table.sort(out)
    return out
end
-- The gesture of the line key that shows for secs s.
function Gestures.pick(key,secs)
    return Gestures.LINES[key] or secs<2.5 and 'nod' or 'talk'
end
-- The montage of a clip on the instance a, faded in, from the second from of the clip on.
function Gestures.play(a,clip,slot,loops,from)
    return a:PlaySlotAnimationAsDynamicMontage(clip,slot,Gestures.BLEND,Gestures.BLEND,1.0,loops,-1.0,from or 0.0)
end
-- o: anim() his body's instance while his idle is a montage there, else nil; clip(path) the clip or nil; fname(text);
-- now() in s.
function Gestures.new(o)
    local self={}
    local want=nil -- What starts next: a gesture's name, or 'idle'.
    local from,ends=-1,nil -- When the last montage started, and when the idle is due, nil while the idle plays.
    -- Every 250 ms and at each line.
    function self.tick()
        local t=o.now()
        if ends and t>=ends then want=want or 'idle' end
        if not want or t-from<Gestures.GAP then return end
        local a,name=o.anim(),want
        want,ends=nil,nil -- Before the engine's calls: one that raises is not tried again each tick.
        if not a then return end -- He is gone or stands on his blend space.
        local c=Gestures.CLIPS[name]
        local clip=o.clip(c and Gestures.path(name) or Gestures.IDLE_PATH)
        if not clip then return end
        Gestures.play(a,clip,o.fname(Gestures.SLOT),c and 1 or Gestures.LOOPS,c and c[3])
        from=t
        ends=c and t+c[2]-(c[3] or 0)-Gestures.EARLY or nil
    end
    -- The gesture by its name, nil: back to the idle. true, or false and why.
    function self.show(name)
        if not name and not ends then want=nil return true end
        if name and not Gestures.CLIPS[name] then return false,'no clip '..tostring(name) end
        if not o.anim() then return false,'Adam does not stand on his idle montage' end
        if name and not o.clip(Gestures.path(name)) then return false,'no clip '..name end
        want=name or 'idle'
        self.tick()
        return true
    end
    -- The gesture of a line of his talk (its key, the s it shows); nil: back to the idle.
    function self.line(key,secs) return self.show(key and Gestures.pick(key,secs)) end
    return self
end
return Gestures
