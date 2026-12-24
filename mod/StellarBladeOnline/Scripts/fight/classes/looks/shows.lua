-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/looks/shows.lua: the shows of the class skills (list.lua), built in memory on the game thread, and
-- their names in the live rows. No pak holds a show of these clips. Each is a copy that StaticConstructObject makes of
-- one of two shows of the game: MOVE plays one clip, GLOW colours EVE's body. It stands in the package of the show it
-- is made from and in the root set, so neither the collector nor a map change takes it. The game finds it as
-- "Test/T_Eve_Sword_Normal_TestBuff.SBO<name>", in memory before it reads a file. Its keys are copies of its own.
-- A Lua reload finds it there again.
-- * core/keep.lua holds what they are built from and the clips they play. Nothing is loaded here: a show whose parts
--   are not in memory yet waits. One show a pass is built, never at the press of a button.
-- * SkillActiveStepTable: ShowPath and NextStepAlias are FNames (+0x160, +0x34), Duration a float (+0x18) and
--   SelfMoveAliasArray an array of FNames (+0x138). The game reads all four in the live row each time the step runs
--   (FUN_141bf72d0 and FUN_141c51720 on build 26123051), so what is written counts from the next use. An alias None in
--   that array moves nothing (FUN_141b713e0), so a list is written in its place and filled with None. Its length stays.
-- * EffectTable: ActiveShowPath is an FString (+0x250). It takes a Lua string: an FName there writes over memory and
--   crashes the game. bKeepPlayedShowWhenDeactive (+0x24a) lets the glow end by itself when the effect is over first.
--   StartDelayTime is a float (+0x1a0): an effect waits as long before it does or shows anything (FUN_141bc5780).
-- The rows keep a show of the game until ours are made, when one cannot be made and after stop.
local U=require('core.unreal')
local Live=require('fight.classes.rows.live')
local Skills=require('fight.classes.burst.skills')
local List=require('fight.classes.looks.list')
local Shows={
    MOVE='Test/T_Eve_Sword_Normal_TestBuff',
    GLOW='CH_P_EVE_01/Basic/P_Eve_GunNikke_Potion',
}
local FOLDER='/Game/Art/Show/'
local PUBLIC,ROOT_SET=0x1,0x40000000 -- RF_Public; EInternalObjectFlags::RootSet: the game never collects it.
local KINDS={'move','after','glow'} -- In the order they are built.
local function whole(path) return path..'.'..path:match('[^/]+$') end
-- An object of name in outer, or nil: a look in that outer costs little. The full path when that form raises, which
-- raises itself for a package that is not in memory.
local function inside(class,outer,name)
    local ok,found=pcall(StaticFindObject,class,outer,name,false)
    if not ok then
        ok,found=pcall(StaticFindObject,U.text(outer:GetFullName()):match('^%S+ (.+)$')..'.'..name)
    end
    return ok and U.valid(found) or nil
end
-- A key of that show, its own one.
local function key(show,class,name)
    local k=inside(U.find('/Script/SB.'..class),show,name)
    assert(k and U.address(k:GetOuter())==U.address(show),'no '..name..' of its own')
    return k
end
local function number(o,field,value)
    o[field]=value
    local v=tonumber((U.value_of(o[field])))
    assert(v and math.abs(v-value)<1e-3,field..' reads '..tostring(v))
end
local function flag(o,field,value)
    o[field]=value
    assert(U.value_of(o[field])==value,field..' reads '..tostring(U.value_of(o[field])))
end
local function text(o,field,value)
    if U.text(o[field])~=value then o[field]=value end
    assert(U.text(o[field])==value,field..' reads '..tostring(U.text(o[field])))
end
local function names(row,field,list)
    local array=U.value_of(row[field])
    local n=array:GetArrayNum()
    assert(#list<=n,field..' has room for '..n)
    for i=1,n do
        local want=list[i] or 'None'
        if U.text(array[i]):lower()~=want:lower() then array[i]=FName(want,1) end
        assert(U.text(array[i]):lower()==want:lower(),field..' reads '..tostring(U.text(array[i])))
    end
end
-- How each field of a row is written.
local WRITE={ShowPath=Live.name,NextStepAlias=Live.name,Duration=Live.number,StartDelayTime=Live.number,
    SelfMoveAliasArray=names,
    ActiveShowPath=text,bKeepPlayedShowWhenDeactive=flag}
local make={}
function make.move(show,p)
    local k,seconds=key(show,'SBShowAnimKey','SBShowAnimKey_0'),p.seconds/(p.rate or 1)
    text(k,'AnimResourcePath',p.clip)
    flag(k,'bAbsoluteResourcePath',true)
    flag(k,'bUseCharacterCustomAnim',false)
    number(k,'PlayStartTime',p.start or 0)
    number(k,'PlayEndTime',(p.start or 0)+p.seconds)
    number(k,'Duration',seconds)
    if p.rate then number(k,'PlayRate',p.rate) end
    number(show,'EndTime',seconds)
    flag(show,'bUseStep',false) -- The game's own has steps, which end no show that is kept.
end
make.after=make.move
-- material: that of the class, nil for the Vitalist, whose show also keeps its green sparks.
function make.glow(show,p,material)
    local seconds=p.seconds or List.GLOW
    local d,sparks=key(show,'SBShowDecalKey','SBShowDecalKey_0'),key(show,'SBShowParticleKey','SBShowParticleKey_2')
    if material then
        d.DecalMaterial=material
        assert(U.address(U.value_of(d.DecalMaterial))==U.address(material),'its material did not take')
    end
    number(d,'StartTime',p.at)
    number(d,'LifeTime',seconds)
    number(d,'Duration',seconds)
    number(sparks,'StartTime',p.at)
    flag(sparks,'bEnable',material==nil)
    flag(key(show,'SBShowSoundKey','SBShowSoundKey_1'),'bEnable',false)
    flag(key(show,'SBShowVibrationKey','SBShowVibrationKey_1'),'bEnable',false)
    number(show,'EndTime',p.at+seconds)
end
-- o: ready() whether our rows are in; get(path) an asset the keep holds, nil until it is in memory (core/keep.lua's);
-- written() called when the rows of a skill are about to get our shows; log(text).
function Shows.new(o)
    local self={}
    local built={} -- By skill and kind: the show's name as a row takes it.
    local done={}  -- By skill: true once its rows have our shows, false once that failed: not tried again.
    local stopped=false -- Whether every row has the game's shows since the last stop.
    local said={}  -- By skill: why its rows could not be put back, logged once.
    -- The parts of a show: the show it is copied from and its material. Nil while one is not in memory.
    local function parts(class,look,kind)
        local p,material=look[kind],nil
        local from=o.get(whole(FOLDER..(kind=='glow' and Shows.GLOW or Shows.MOVE)))
        if not from or p.clip and not o.get(whole(p.clip)) then return nil end
        local path=kind=='glow' and (p.material or List.GLOWS[class])
        if path then
            material=o.get(path)
            if not material then return nil end
        end
        return from,material
    end
    -- Finds or makes one show and sets it. Returns its name as a row takes it.
    local function build(id,kind,p,from,material)
        local name='SBO'..id..(kind=='move' and '' or '_'..kind)
        local class,package=from:GetClass(),from:GetOuter()
        local show=inside(class,package,name)
            or assert(U.valid(StaticConstructObject(class,package,FName(name,1),PUBLIC,ROOT_SET,false,false,from)),
                'not made')
        make[kind](show,p,material)
        return (kind=='glow' and Shows.GLOW or Shows.MOVE)..'.'..name
    end
    -- The rows of a skill with our shows, or with those of the game again. Every field is tried. Returns the first one
    -- that did not take it.
    local function write(id,ours)
        local failed=nil
        for row,r in pairs(List.LOOKS[id].rows) do
            for field,v in pairs(r.fields) do
                local value=v[1]
                if ours then
                    value=v[2]
                    if value==nil then value=built[id..r.show] end
                end
                local ok,why=pcall(function() WRITE[field](Live.ours(row),field,value) end)
                if not ok then failed=failed or row..': '..tostring(why) end
            end
        end
        return failed
    end
    local function back(id)
        local why=write(id,false)
        if why and why~=said[id] then o.log('looks: the rows of '..id..' not put back: '..why) end
        said[id]=why
        return why==nil
    end
    -- Each 250 ms pass: at most one show of that class built. The rows of a skill are written once it has all of its
    -- own. class: nil without one.
    function self.tick(class)
        if not class or not o.ready() then return end
        for _,id in ipairs(Skills.ALL[class]) do
            local look=List.LOOKS[id]
            if look and look.rows and done[id]==nil then
                local missing=false
                for _,kind in ipairs(KINDS) do
                    if look[kind] and not built[id..kind] then
                        local from,material=parts(class,look,kind)
                        if from then
                            local ok,name=pcall(build,id,kind,look[kind],from,material)
                            if ok then built[id..kind]=name
                            else
                                done[id]=false
                                o.log(('looks: %s of %s not built, the show of the game stays: %s'):format(kind,id,
                                    tostring(name)))
                            end
                            return
                        end
                        missing=true
                    end
                end
                if not missing then
                    stopped=false
                    o.written()
                    local why=write(id,true)
                    done[id]=why==nil
                    if why then
                        o.log('looks: the rows of '..id..' not written, the shows of the game stay: '..why)
                        back(id)
                    else o.log('looks: '..id..' has its shows') end
                    return
                end
            end
        end
    end
    -- After sbo off or with the module off, each pass: the shows of the game back in every row, also in those an
    -- earlier Lua load wrote. Ours stay in memory. The next tick writes them again.
    function self.stop()
        if stopped or not o.ready() then return end
        stopped=true
        for id,look in pairs(List.LOOKS) do
            if look.rows then
                stopped=back(id) and stopped
                if done[id] then done[id]=nil end
            end
        end
    end
    return self
end
return Shows
