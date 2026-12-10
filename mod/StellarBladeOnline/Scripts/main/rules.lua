-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The play rules in effect (core/link.lua's Link.ALL_RULES: the server's PLAY_RULES and the HOST_RULES it has no rule
-- for yet), put in the settings table at load and each 250 ms pass (main/pass.lua). Their source, first that holds
-- (her decisions of 2026-12-05):
-- 1. Online (online() true: main/base.lua's M.online): the SBO server's (online.entry's entry_rules: GET /v1/rules, its
--    last good answer), else the fixed defaults; a rule the answer lacks keeps its fixed default. sbo-settings.txt and
--    any host's line count for nothing there.
-- 2. On a guest of a Coop session: her host's rules, from his newest line on mode word rules. A rules line from any
--    other member is refused, logged once a sender. Until his first line comes (or when his line is too long to
--    send), her own lines hold, except Link.HOST_RULES: they keep their fixed defaults, never her own value.
-- 3. The player's own: sbo-settings.txt's lines, read again from the file each time they come back. The SBO menu
--    changes them in the settings table at once while they hold.
-- Each change of the source is logged with every value. In solo and Coop the host sends the rules he applies on mode
-- word rules ("<version> <name>=<value>;...", Link.play_rules' text, version 0 for his own file) while a member is
-- linked: at once, at each change and every EVERY s. A line over MAX bytes is not sent (logged once). Online sends
-- none.
local Link=require('core.link')
local Rules={WORD='rules',EVERY=5,MAX=480} -- MAX: the link's message holds 512 with its own words before the line.

-- The settings' play rules as values for Link.play_rules: fight_chars' list as its line (auto when empty).
local function values_of(s)
    local v={}
    for _,name in ipairs(Link.ALL_RULES) do
        local x=s[name]
        if type(x)=='table' then x=#x>0 and table.concat(x,' ') or 'auto' end
        v[name]=x
    end
    return v
end

-- o: settings (main.lua's, changed in place), online() -> true in Online, own() -> sbo-settings.txt's settings
-- (core/link.lua's settings(), the defaults for a file it cannot read) or nil, server() -> {values=, version=} or
-- nil, link (core/link.lua's: mode(), host(), others(), mode_line(word, text), take_mode(word)) or nil, clock() -> s,
-- log(line).
function Rules.new(o)
    local self={}
    local applied=nil -- The source in effect with its version and text (the file's: its name alone).
    local host=nil -- On a guest: {from=, version=, values=} from her host's newest good line.
    local told,told_at=nil,0 -- On the host: the last line sent and when.
    local refused,long={},nil -- Senders refused (logged once each); the line too long (logged once).
    local fixed=Link.play_rules({}).settings -- Every rule at its fixed default.
    local function hear(mode,h)
        for _,m in ipairs(o.link.take_mode(Rules.WORD) or {}) do
            local version,text=tostring(m.text):match('^(%d+) (.+)$')
            if mode=='guest' and h and m.from==h.id and version then
                host={from=m.from,version=math.tointeger(tonumber(version)),values=Link.read_play_rules(text)}
            elseif not refused[tostring(m.from)] then
                refused[tostring(m.from)]=true
                o.log('rules: a line from '..tostring(m.from)..' refused: '..(mode=='guest' and h and m.from==h.id
                    and 'not a rules line' or 'only the host of the Coop session sends the rules'))
            end
        end
    end
    -- Each pass: the lines in, the rules in effect put in the settings, the host's line out.
    function self.tick()
        local link=o.link
        local mode=link and link.mode()
        local h=link and link.host()
        if link then hear(mode,h) end
        if mode~='guest' or not (h and host and host.from==h.id) then host=nil end
        local online=o.online()==true
        local src,from=nil,'sbo-settings.txt (solo and Coop)'
        if online then
            src=o.server()
            from=src and 'Online: the SBO server' or 'Online: the fixed defaults (no answer from the SBO server yet)'
        elseif host then src,from=host,'Coop: the host of the Coop session'
        end
        if not (online or host) then
            -- A guest of a Coop session before her host's line: the host's rules the server has none for keep their
            -- fixed defaults, each pass, over her file and her menu.
            local waiting=mode=='guest' and h~=nil
            if waiting then from='sbo-settings.txt, '..table.concat(Link.HOST_RULES,' ')
                ..' at the fixed default (Coop: no line from the host yet)' end
            local fresh=applied~=from
            local own
            if fresh then -- Back to her own: the file's lines, which the menu may have changed meanwhile.
                applied=from
                own=o.own()
                if own then for _,name in ipairs(Link.ALL_RULES) do o.settings[name]=own[name] end end
            end
            if waiting then for _,name in ipairs(Link.HOST_RULES) do o.settings[name]=fixed[name] end end
            if fresh then
                local rules,notes=Link.play_rules(values_of(o.settings))
                o.log('rules: '..from..(own and '' or ', the file unread, the values held')..': '..rules.text)
                for _,note in ipairs(notes) do o.log(note) end
            end
        else
            local version=src and src.version or 0
            local rules,notes=Link.play_rules(src and src.values)
            -- Each pass, so no menu or console change holds against them.
            for name,value in pairs(rules.settings) do o.settings[name]=value end
            local now=from..' '..version..' '..rules.text
            if now~=applied then
                applied=now
                o.log('rules: '..from..', version '..version..': '..rules.text)
                for _,note in ipairs(notes) do o.log(note) end
            end
        end
        if online or not (mode=='host' and link.others()>0) then told=nil return end
        local line='0 '..Link.play_rules(values_of(o.settings)).text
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
