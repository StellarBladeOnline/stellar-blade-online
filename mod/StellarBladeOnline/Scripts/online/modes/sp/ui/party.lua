-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The group of a Survival Protocol run: one seat for each other player of our run, from her vitals and her spstate word
-- (coop.lua). ui/notice.lua draws lines(). run/run.lua puts members() on the end page. No engine call.
-- A seat opens with a member's word for our run or with vitals that carry its party id. A lost link keeps it Party.STAY
-- s. The word no closes it.
local Party={STAY=60, -- Seconds a member with a lost link stays on screen: as long as she may come back.
    END=5, -- Seconds a member who is gone keeps her last state on the end page. A run's end sends no too.
    NAME=20} -- Letters of a name on screen.
-- spstate's word to a line's key in the words (w.sp.party).
local KEY={coming='way',wait='way',hold='wait',play='fight',away='away'}
local DOWN={[3]=true,[4]=true,[5]=true} -- The vitals' life states of a dying or dead player (core/link.lua).

function Party.short(name)
    local cut=utf8.len(name) and utf8.offset(name,Party.NAME+1)
    return cut and name:sub(1,cut-1) or name
end
-- A line's text: name, health while she stands, state. w: the words.
function Party.text(line,w)
    local t={Party.short(line.name~='' and line.name or w.partner.partner)}
    if line.hp then t[#t+1]=line.hp..' %' end
    t[#t+1]=line.key=='down' and w.partner.down or w.sp.party[line.key]
    return table.concat(t,' \u{B7} ')
end
-- o: clock(), run() (the shared run id while we are in one, else nil), party() (its party id, 0 for none), members()
-- (core/link.lua's), vitals(m) (a member's, or nil), word(id, run) (her last spstate word for that run, or nil).
function Party.new(o)
    local self={}
    local run,seats,order=nil,{},{}
    local on=false
    function self.tick()
        local now,id=o.clock(),o.run()
        on=id~=nil
        if not id then return end -- The seats stay for the end page.
        if id~=run then run,seats,order=id,{},{} end
        local here,ours={},o.party()
        for _,m in ipairs(o.members() or {}) do
            if m.linked and not m.lost then
                here[m.id]=true
                local word,v,seat=o.word(m.id,id),o.vitals(m),seats[m.id]
                local with=v~=nil and ours~=0 and v.party==ours
                if word=='no' then
                    if seat then seat.out=seat.out or now end
                elseif seat or word or with then
                    if not seat then seat={}; seats[m.id]=seat; order[#order+1]=seat end
                    seat.name,seat.out,seat.gone=m.name or '',nil,nil
                    seat.key=KEY[word] or 'fight'
                    seat.hp=nil
                    if with and (v.max_hp or 0)>0 then
                        if DOWN[v.life] or v.hp<=0 then seat.key='down'
                        else seat.hp=math.max(1,math.min(100,math.floor(v.hp/v.max_hp*100+0.5))) end
                    end
                end
            end
        end
        for who,seat in pairs(seats) do
            if not here[who] and not seat.out then
                seat.gone=seat.gone or now
                if now-seat.gone>=Party.STAY then seat.out=seat.gone end
            end
        end
    end
    -- The lines on screen now: {name, hp (whole %, nil when down or gone), key}. Empty out of a run.
    function self.lines()
        local t={}
        for _,s in ipairs(on and order or {}) do
            if s.gone and not s.out then t[#t+1]={name=s.name,key='back'}
            elseif not s.out then t[#t+1]={name=s.name,hp=s.hp,key=s.key} end
        end
        return t
    end
    -- Everyone who was in the run, for its end page: {name, key} (key out for one who left before the end).
    function self.members()
        local t={}
        for i,s in ipairs(order) do
            local left=s.out or s.gone
            t[i]={name=Party.short(s.name),key=left and o.clock()-left>Party.END and 'out' or s.key}
        end
        return t
    end
    return self
end
return Party
