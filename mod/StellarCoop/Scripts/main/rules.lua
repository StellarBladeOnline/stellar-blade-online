-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The play rules in effect (core/link.lua's Link.PLAY_RULES), put in the settings table each 250 ms pass
-- (main/pass.lua): no player sets them. Their source, first that holds:
-- 1. The SBO server's (online.entry's entry_rules: GET /v1/rules, its last good answer).
-- 2. On a guest of an online session with no server answer: her host's rules, from his newest line on mode word rules.
--    A rules line from any other member is refused, logged once a sender. A host line that differs from her own
--    server answer is not applied: nothing proves it holds the server's rules. Logged once a line.
-- 3. The fixed defaults (core/link.lua's), while no server answered.
-- The host sends the rules he applies on mode word rules ("<version> <name>=<value>;...", Link.play_rules' text) while
-- a member is linked: at once, at each change and every EVERY s. A line over MAX bytes is not sent (logged once).
-- Each change of the rules in effect is logged with its source, version and every value.
local Link=require('core.link')
local Rules={WORD='rules',EVERY=5,MAX=480} -- MAX: the link's message holds 512 with its own words before the line.

-- o: settings (main.lua's, changed in place), server() -> {values=, version=} or nil, link (core/link.lua's: mode(),
-- host(), others(), mode_line(word, text), take_mode(word)) or nil, clock() -> s, log(line).
function Rules.new(o)
    local self={}
    local applied=nil -- The text of the rules in effect, with its source and version.
    local host=nil -- On a guest: {from=, version=, values=} from her host's newest good line.
    local told,told_at=nil,0 -- On the host: the last line sent and when.
    local refused,long={},nil -- Senders refused (logged once each); the line too long (logged once).
    local differs=nil -- On a guest: the last host line that differed from her server answer (logged once).
    local function hear(mode,h)
        for _,m in ipairs(o.link.take_mode(Rules.WORD) or {}) do
            local version,text=tostring(m.text):match('^(%d+) (.+)$')
            if mode=='guest' and h and m.from==h.id and version then
                host={from=m.from,version=math.tointeger(tonumber(version)),values=Link.read_play_rules(text)}
            elseif not refused[tostring(m.from)] then
                refused[tostring(m.from)]=true
                o.log('rules: a line from '..tostring(m.from)..' refused: '..(mode=='guest' and h and m.from==h.id
                    and 'not a rules line' or 'only the host of the online session sends the rules'))
            end
        end
    end
    -- Each pass: the lines in, the rules in effect put in the settings at a change, the host's line out.
    function self.tick()
        local link=o.link
        local mode=link and link.mode()
        local h=link and link.host()
        if link then hear(mode,h) end
        if mode~='guest' or not (h and host and host.from==h.id) then host=nil end
        local src,from=o.server(),'the SBO server'
        if src and host then
            local theirs=Link.play_rules(host.values).text
            if theirs~=Link.play_rules(src.values).text and differs~=theirs then
                differs=theirs
                o.log('rules: the line of the host of the online session differs from the SBO server\'s rules, '
                    ..'not applied: version '..tostring(host.version)..': '..theirs)
            end
        elseif host then src,from=host,'the host of the online session (no answer from the SBO server)' end
        if not src then from='the fixed defaults (no answer from the SBO server yet)' end
        local version=src and src.version or 0
        local rules,notes=Link.play_rules(src and src.values)
        local now=from..' '..version..' '..rules.text
        if now~=applied then
            applied=now
            for name,value in pairs(rules.settings) do o.settings[name]=value end
            o.log('rules: '..from..', version '..version..': '..rules.text)
            for _,note in ipairs(notes) do o.log(note) end
        end
        if not (mode=='host' and link.others()>0) then told=nil return end
        local line=version..' '..rules.text
        if #line>Rules.MAX then
            if long~=line then long=line o.log('rules: not sent: '..#line..' bytes, '..Rules.MAX..' at most') end
            return
        end
        local t=o.clock()
        if line==told and t-told_at<Rules.EVERY then return end
        if link.mode_line(Rules.WORD,line)==true then told,told_at=line,t end
    end
    return self
end
return Rules
