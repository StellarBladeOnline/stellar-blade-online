-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/results/model.lua: what the results page (view.lua) shows of a finished mission, pure. The result is
-- story.escalation's result(). Only what it knows is shown: no class XP column with an answer sent again (dup) or
-- without the number, a word and a reason in place of 0 XP. A mission is named as the missions screen names it, so a
-- finale tells its ending only once it was done. Words: ui/text's adam.results and adam.screen.
local Pick=require('story.adam.missions.pick')
local Art=require('story.adam.ui.missions.art')
local Missions=require('story.adam.ui.missions.model')
local Model={}
-- About how wide a text is in the kit's Bold at a font size, in layout units: on the wide side, so what fits here fits
-- on screen. The engine draws a size at 4/3 of its units. A CJK letter is a full square, a Thai mark above or below its
-- letter takes no room.
local NARROW,WIDE={},{}
for _,c in utf8.codes('iIjltfr.,:;\'!()| ') do NARROW[c]=true end
for _,c in utf8.codes('mwMW%') do WIDE[c]=1.1 end
for _,c in utf8.codes('+0123456789') do WIDE[c]=0.78 end
function Model.width(s,size)
    local n=0
    for _,c in utf8.codes(s) do
        local mark=c>=0x0E31 and c<=0x0E4E and c~=0x0E32 and c~=0x0E33 and not (c>=0x0E40 and c<=0x0E46)
        n=n+(mark and 0 or c>=0x2E80 and 1.34 or NARROW[c] and 0.44 or WIDE[c] or c<0x80 and 0.67 or c<0x400 and 0.75 or 0.8)
    end
    return n*size
end
-- Columns side by side. widths: a list for each font size, the largest first, with each column's width. Gives the first
-- size at which they fit in room with least between two of them (the last one if none does), each column's x from 0 and
-- the width of all.
function Model.flow(widths,room,gap,least)
    for level,list in ipairs(widths) do
        local sum=0
        for _,x in ipairs(list) do sum=sum+x end
        local n=math.max(1,#list-1)
        if sum+least*(#list-1)<=room or level==#widths then
            local between=math.max(least,math.min(gap,(room-sum)/n))
            local xs,x={},0
            for i,one in ipairs(list) do xs[i]=x; x=x+one+between end
            return level,xs,x-between
        end
    end
end
-- The page of a first clear of mission i at Dawn, for sbo adam results: made up, for a look at the page.
function Model.made(i)
    local opened={}
    if i<Pick.FINALE-1 then opened={i+1}
    elseif i<Pick.FINALE then for n=Pick.FINALE,Pick.COUNT do opened[#opened+1]=n end end
    return {mission=i,tier=1,verdict='ok',first=true,xp=400,opened=opened,raised=i>=Pick.FINALE and 2 or nil,members={},
        clears=math.min(i,Pick.FINALE)}
end
-- The class XP column: {n= '+400', note=} or {word=, note=}, nil when nothing is known.
-- A first clear without a class gets 0 XP too: that is no limit reached.
local function xp(r,e,class)
    if r.verdict~='ok' or not r.xp then return nil end
    if r.xp>0 then return {n='+'..r.xp,note=r.first==true and e.first or r.first==false and e.again or ''} end
    if r.first==true then return {word=e.first,note=class and e.no_xp_limit or e.no_xp} end
    if r.first==false then return {word=e.again,note=e.no_xp_again} end
    return {word=e.no_xp,note=''}
end
-- r: the result (a made one also has clears). o: words(), open(i), done_at(i,t), name(i), class() her class or nil.
function Model.view(r,o)
    local w=o.words()
    local s,e,class=w.adam.screen,w.adam.results,o.class()
    local t,opened=r.tier,r.opened or {}
    -- What the result says is open is open, whatever the record read last says.
    local told={done_at=o.done_at,name=o.name,open=function(i)
        for _,n in ipairs(opened) do if n==i then return true end end
        return i==r.mission or o.open(i)
    end}
    local v={kicker=s.memory:format(r.mission),title=e.title,next=e.next,
        name=(Missions.told(w,r.mission,t,told)),picture=Art.picture(r.mission),portrait=Art.portrait(r.mission),
        tier={label=s.tier,name=w.difficulty[t],emblem=Art.EMBLEMS[t]},xp=xp(r,e,class),slots={}}
    if v.xp then v.xp.label=s.xp end
    if class then v.class={label=e.played,name=w.classes.names[class],emblem=class} end
    for i=1,math.min(#opened,r.raised and 1 or 2) do
        local name,boss=Missions.told(w,opened[i],t,told)
        v.slots[i]={label=i>1 and '' or #opened>1 and e.opened_many:format(#opened) or e.opened,
            n=('%02d'):format(opened[i]),name=name,icon=boss and Art.icon(opened[i]) or Art.frame('mission')}
    end
    if r.raised then
        v.slots[#v.slots+1]={label=e.raised,n='',name=w.difficulty[r.raised],emblem=Art.EMBLEMS[r.raised]}
    end
    local clears,finales=r.clears or Pick.clears(t,o),0
    for i=Pick.FINALE,Pick.COUNT do if o.done_at(i,t) then finales=finales+1 end end
    v.count=s.count:format(w.difficulty[t],clears,Pick.FINALE)
    -- The clear this mission added: none for a repeat, nor for a second finale (a tier counts one).
    v.clears,v.fresh=clears,r.first==true and (r.mission<Pick.FINALE or finales<=1) and clears or nil
    return v
end
return Model
