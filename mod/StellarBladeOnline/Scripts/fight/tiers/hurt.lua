-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Copies Survival Protocol's hurt events (SurvivalProtocol, here online/modes/sp/legacy/main.lua: runZoneEvent of
-- RL_HZ_E_Hurt05 and RL_HZ_E_Hurt10, kind 2). Schizo decided the port (2026-12-10); it falls under the SBO License.
-- fight/tiers/hurt.lua: the tier traits' rows (rows.lua, the native part's traits batch) and the one zone event that
-- fires them. The rows are asked at the title on the coop save files while Survival Protocol is installed (world
-- tiers never run without it; core/enemy.lua's title_batch, from main/pass.lua) and read back; they stay for the game
-- run. fire(word) puts the stomp's (5 % of EVE's HP) or the
-- quake's (10 %) effect on EVE through SBBlueprintLibrary's CreateSBZoneEvent of kind 2 (ZoneEvent_AttachActorEffect:
-- RunEvent 0x141ca5a10's case 2, 0x141c9e690, finds the EventActorEffectTable row by the name and puts its effect on
-- its target, here the player; build 26123051, see traits_rows.h). Never called here: a zone event of another kind or
-- row, a table row added from Lua, RemoveRow.
local Enemy=require('core.enemy')
local U=require('core.unreal')
local R=require('fight.tiers.rows')
local Hurt={}
Hurt.ROWS=Enemy.rows(R.ROWS)
Hurt.WORDS={stomp=R.STOMP,quake=R.QUAKE}
-- rows/rows.h's refusals of a gate that stayed shut (busy, net, unread): the title asks again, so nothing is decided.
local SHUT={busy=true,net=true,unread=true}
local function find_name(text) return FName(text,EFindName.FNAME_Find) end -- None (index 0) when not a name yet.
-- The only zone events this file may fire: the two rows, kind 2.
function Hurt.allowed(kind,name) return kind==2 and (name==R.STOMP or name==R.QUAKE) end
local function zone_event(kind,name)
    assert(Hurt.allowed(kind,name),'zone event refused')
    U.find('/Script/SB.Default__SBBlueprintLibrary'):CreateSBZoneEvent(kind,find_name(name))
end

-- o: log, status() the native status text, ask(line) its request (ok, message), installed() true while Survival
-- Protocol is installed.
function Hurt.new(o)
    local log,status=o.log,o.status
    local e=Enemy.new({log=log,ask=o.ask,status=status},
        {word='traits',name='tier traits',command='sbo tiers trait',tag='[WT]',rows=Hurt.ROWS,ids={}})
    local verdict=nil -- true: the rows in; false: refused or faulted; nil: undecided.
    local asking=false
    local function from_line()
        local s=Enemy.parse(status(),'traits')
        if not s then return end
        if s.state=='rows' then verdict=true
        elseif s.state=='fault' or s.state=='refused' and not SHUT[s.why] then
            if verdict~=false then log('tier traits: rows refused ('..s.line..'): no stomp and no quake') end
            verdict=false
        end
    end
    local title,title_stop=e.title_batch(function()
        if not o.installed() then return nil end
        asking=true
        return 'the coop save files and Survival Protocol installed'
    end,'the next visit of the title',function(fine)
        asking=false
        if fine then verdict=true return end
        local s=Enemy.parse(status(),'traits')
        if s and s.state=='rows' then
            verdict=false
            log('tier traits: rows read back other than written: no stomp and no quake')
        else from_line() end
    end)
    local self={}
    -- title(at_title, coop): at each 250 ms pass while the title shows (main/pass.lua).
    self.title=title
    -- Each 250 ms pass, also after sbo off (off true: the title's wait ends once, rows already in stay for the game
    -- run): the title's wait and read-back.
    local stopped=false
    function self.tick(off)
        if off then
            if not stopped then self.stop() end
            stopped=true
            return
        end
        stopped=false
        e.tick()
        if verdict==nil and not asking then from_line() end
    end
    -- Whether the rows are in this game run (an earlier Lua load's included).
    function self.ready() return verdict==true end
    -- The stomp's or the quake's effect on EVE: true when fired, else false and why.
    function self.fire(word)
        local name=Hurt.WORDS[word]
        if not name then return false,'no such hurt' end
        if verdict~=true then return false,'the tier traits rows are not in' end
        if U.value_of(find_name(name)):GetComparisonIndex()==0 then return false,name..' is not a name yet' end
        local ok,why=pcall(zone_event,2,name)
        if not ok then return false,tostring(why) end
        return true
    end
    -- The title's wait ended (rows already in stay for the game run).
    function self.stop()
        title_stop()
        e.stop()
        asking=false
    end
    return self
end
return Hurt
