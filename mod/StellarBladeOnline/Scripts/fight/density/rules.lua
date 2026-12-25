-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Enemy density's rules without a game call: what each EventSpawnTable row is to it, which anchors get an extra on a
-- tier, the eight places around an anchor, the places it refuses and the keys of its create calls.
-- tests/lua/fight/density/rules_test.lua covers it with lua5.4 alone.
--
-- Game facts (build 26123051, read in Ghidra on 14 December 2026; the row struct is SBZoneEventSpawnTableProperty,
-- its property list at 0x145e044e0..0x145e04778; the CharacterTable struct's list at 0x145defa10..0x145df0090):
-- - EventSpawnTable row fields: Id int +0x10, SpawnPointName FName +0x14, CharacterAlias TArray<FName> +0x20,
--   SpawnType byte +0x30 (ESBZoneSpawnType, enumerators at 0x145e29d40: 0 EnterZone, 1 ZoneEvent, 2 QuestEvent),
--   SaveType byte +0x44 (ESBZoneObjectSaveType, enumerators at 0x145e27a40: 0 None, 1 Save, 2 ResetZone,
--   3 SaveWithTransform, 4 ResetZoneWithTransform), bResetZoneKeepObject (bool), TArray<FName> EventOnSpawning +0x60,
--   EventOnDead +0x70, EventOnBattle +0x80, EventFirstTimeOnBattle +0x90, ConditionsTrigger +0x138,
--   CheckAchievements +0x178, SpawnEffectList +0x1b8, TagName FName +0xd4. Lua reads them by these names.
-- - CharacterTable row fields: Id int +0x10, Rank FName +0x14, ActorType byte +0x41c (game/types.h: 2 NPC, 3 Monster,
--   4 BossMonster).
local R={}

R.SLOT=4 -- The key's low byte and the spawn index: stage 4b's extras use 1 to 3 (game/spawn_sync.h's kMaxPer).
R.BASE=0xE0000000 -- game/spawn_sync.h's kExtraBase: a key no EventSpawnTable row has, which same spawns shares.
R.MAX_N=0xFFFFE -- One under game/spawn_sync.h's kMaxOrigins (0xFFFFF): n stays under the summons' range (0xF0000000).
-- By difficulty tier, 1 Dawn to 6 Extinction (story.escalation). SHARE: the anchors in a thousand that get one extra.
-- NEAR: the extras this game made in this zone reset that may stand within NEAR_CM of EVE at once, solo and in a group.
-- TOTAL: the extras made in one zone reset at most (far ones keep a logic actor), solo and in a group (each one near
-- the players is a pair the shared enemies hold). Numbers of fight.density's own choosing, within facts_density.md's
-- section 4. GROUP: what each player past the first adds to the share, 30 % more enemies (MotherSphere, 25 December
-- 2026), and to the group's caps, never past the TOP caps.
R.SHARE={0,80,140,200,260,330}
R.NEAR={0,3,4,6,7,8}
R.NEAR_COOP={0,2,3,4,5,6}
R.TOTAL={0,9,12,18,21,24}
R.TOTAL_COOP={0,4,6,8,10,12}
R.GROUP={share=300,near=1,total=6}
R.NEAR_TOP,R.TOTAL_TOP=8,24
-- The share, the near cap and the total on tier t for n players.
function R.limits(t,n)
    if n<=1 then return R.SHARE[t],R.NEAR[t],R.TOTAL[t] end
    local more=n-1
    return math.min(R.SHARE[t]+R.GROUP.share*more,1000),math.min(R.NEAR_COOP[t]+R.GROUP.near*(more+1),R.NEAR_TOP),
        math.min(R.TOTAL_COOP[t]+R.GROUP.total*more,R.TOTAL_TOP)
end
R.NEAR_CM=12000
-- cm. An extra stands RING_MIN to RING_MAX from its anchor's spawn point. It is made while EVE stands EVE_MIN to
-- EVE_MAX from it (on the ground). SB makes the body of a pooled character once EVE comes within about 60 m
-- (facts_density.md, check 1), so the call itself costs a logic actor only.
R.RING_MIN,R.RING_MAX=2500,4000
R.EVE_MIN,R.EVE_MAX=6000,11000
-- cm. A place is refused within ANY of another row's spawn point, within SCRIPTED of a scripted, quest or NPC row's
-- point, within BOSS of a boss row's point or a raid spot, or RISE higher or lower than its anchor.
R.ANY,R.SCRIPTED,R.BOSS,R.RISE=2000,5000,10000,300
-- cm. An anchor counts as alive in this zone reset once a standing character stood this near its spawn point.
R.ALIVE=1500

-- Characters that stand at their own point (turrets, ambushers, plants): never an anchor. Name parts of CharacterTable
-- row names, from the 1.5.0 table export (facts_density.md, check 5). A wrong entry only removes anchors.
R.STATIONARY={'DroidTurret','TurretLaser','Ground','SunFlower','Statue','Barnacle'}
-- CharacterTable Rank names that are never an anchor (game/spawn_sync.h's kNoExtras names Boss and Elite).
local NO_RANK={Animal=true,Boss=true,Elite=true}

-- fight.density's copy of world/raids/zones/list.lua's 12 raid spots (cm), both maps: a place near one is refused.
R.RAIDS={{2889,-5080,2246},{6553,21306,192},{-33770,-12406,-2610},{-9714,-32850,1684},{27887,7072,389},
    {17142,37886,731},{24262,-16869,-19838},{68715,-37165,-20473},{-15424,-16985,-21441},{86472,-13988,-19205},
    {-5250,53966,-20479},{70524,58089,-16852}}

local function stationary(alias)
    for _,part in ipairs(R.STATIONARY) do
        if alias:find(part,1,true) then return true end
    end
    return false
end
-- What a row is to enemy density: 'anchor' (an extra may stand near its point), 'boss' (none within BOSS),
-- 'scripted' (none within SCRIPTED) or 'plain' (none within ANY). row: the plain values the game side read:
-- {spawn_type, save_type, keep (bResetZoneKeepObject), events (EventOnSpawning, EventOnDead, EventOnBattle,
-- EventFirstTimeOnBattle and ConditionsTrigger entries), achievements (CheckAchievements entries), tag (TagName is
-- not None), effects (the SpawnEffectList names), alias (the first CharacterAlias), chr (its CharacterTable Id),
-- type (its ActorType), rank (its Rank name)}. A row the game side could not read fully is scripted. A Monster of a
-- zone event, with a save of its own or with a spawn effect is plain. CheckAchievements ties a row to the state of the
-- story: density.lua makes an extra only once it saw the anchor alive, so such a row can be an anchor.
function R.kind(row)
    if not row or row.unread then return 'scripted' end
    if row.type==4 or row.rank=='Boss' then return 'boss' end
    if row.type~=3 or row.keep or (row.events or 0)>0 or row.tag or row.spawn_type>1 then return 'scripted' end
    if row.spawn_type~=0 or (row.save_type~=0 and row.save_type~=2) then return 'plain' end
    for _,e in ipairs(row.effects or {}) do if e~='LV_MetaAction' then return 'plain' end end
    if NO_RANK[row.rank] or not row.alias or stationary(row.alias) or not math.tointeger(row.chr) or row.chr<=0 then
        return 'plain'
    end
    return 'anchor'
end
-- Of two rows on one spawn point, the one that keeps extras farther away.
local RANK={plain=1,anchor=2,scripted=3,boss=4}
function R.stronger(a,b) return RANK[a]>=RANK[b] and a or b end

-- FNV-1a 32 over the four bytes of id and the byte salt: the same on every game and every Lua load.
function R.hash(id,salt)
    local h=2166136261
    for b=0,3 do h=((h~((id>>(8*b))&0xFF))*16777619)&0xFFFFFFFF end
    return ((h~salt)*16777619)&0xFFFFFFFF
end
-- Whether the anchor of row Id id gets an extra on tier t with n players (default 1). The same draw serves every tier
-- and group, so a higher share keeps the anchors of the lower ones and adds others.
function R.picked(id,t,n)
    local share=R.limits(t,n or 1)
    return share>0 and R.hash(id,1)%1000<share
end
-- The k-th place (0 to PLACES-1) around a spawn point at: an angle from the row's hash, then 45 degrees on each k, at a
-- distance from RING_MIN to RING_MAX by hash, at the point's height.
R.PLACES=8
function R.place(at,id,k)
    local a=math.rad(R.hash(id,2)%360+360/R.PLACES*k)
    local d=R.RING_MIN+R.hash(id,3)%(R.RING_MAX-R.RING_MIN+1)
    return {X=at.X+d*math.cos(a),Y=at.Y+d*math.sin(a),Z=at.Z}
end
local function ground(a,b) return math.sqrt((a.X-b.X)^2+(a.Y-b.Y)^2) end
R.ground=ground
-- Whether EVE stands EVE_MIN to EVE_MAX from at, on the ground.
function R.eve_band(at,eve) local d=ground(at,eve) return d>=R.EVE_MIN and d<=R.EVE_MAX end
local LIMIT={plain=R.ANY,anchor=R.ANY,scripted=R.SCRIPTED,boss=R.BOSS}
-- nil when at may hold anchor p's extra, else why not. points: the spawn points loaded near EVE, each {name, at,
-- kind}; p's own point is left out. made: the places of the extras made in this zone reset (none within ANY).
function R.refused(at,p,points,made)
    if math.abs(at.Z-p.at.Z)>R.RISE then return 'height' end
    for _,q in ipairs(points) do
        if q~=p and ground(at,q.at)<LIMIT[q.kind] then return q.kind end
    end
    for _,s in ipairs(R.RAIDS) do
        if ground(at,{X=s[1],Y=s[2]})<R.BOSS then return 'raid' end
    end
    for _,m in pairs(made) do
        if ground(at,m)<R.ANY then return 'extra' end
    end
    return nil
end
-- The key of the n-th extra this Lua load (1 to MAX_N): EventSpawnId and its spawn index.
function R.key(n)
    assert(math.tointeger(n) and n>=1 and n<=R.MAX_N,'extra number out of range')
    return R.BASE|n<<8|R.SLOT,R.SLOT
end
-- The first n of a Lua load, from the clock: a reload does not send the guest a key she made already (stage 4b's
-- guest keeps the keys she made for the session). It leaves room for 4096 extras before MAX_N.
function R.first(seconds) return 1+(math.tointeger(seconds)%0xF000)*16 end
return R
