-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo character as players meet it: characters/commands.lua's answer, a notice on screen for it (the UE4SS console
-- only writes UE4SS.log), and a Stellar Closet look set aside (characters/aside.lua) instead of a refusal: before plan
-- C's pick, and on today's path in the call that puts the character on. A look set aside comes back at sbo character
-- off; a character that does not go on gives it back at once. On today's path a character whose files still load has
-- her notice once she is on or refused.
-- o.commands is Commands.new's, o.aside an Aside (nil without the Steam link), o.tell(key, ...) shows the words of
-- ui/text's characters table, key with the arguments in its %s.
-- Plan C's pick (on once o.native() answers true, the switch): a character goes on through SB's own equipment. On a
-- coop save the item SBOChar_<id> is given when SB says she does not hold it (core/items.lua's ItemBucketItemAdd),
-- then equipped (SB's suit equip request, characters/wiring.lua's). SB's own saves and Online refuse it with one line and one
-- notice: in Online the server gives every item (D8), so the pick goes on through today's path there. A character
-- whose DLC condition fails for her (SB's own test, characters/sb.lua) is refused, with its notice. An unknown answer
-- lets the pick go on with one line: SB's own gate then hides the item. A character with a mesh missing on this PC (no
-- zSBO_Characters_P) is refused before anything is given: the item would stay in the coop save. A Lily row picked while slot 5 holds one of
-- SB's suits gives and equips nothing: the row goes to o.row(id) (the per-slot store and the cut swap), then SB's equip
-- of that suit is asked again so SB may dress her anew (G-6 is unread). That equip waits in self.tick until the DLL's
-- count of its store reads (o.reads) passed the count at the pick by two: one read then began after the write, so the
-- swap holds the new row before SB's dress (review F3). sbo character off equips EVE's suit kept by self.seen (the last of
-- SB's suits seen in slot 5) when slot 5 holds an SBOChar_ item. It clears the Lily row. Over one of SB's suits with a
-- Lily row kept it asks SB's equip of that suit again once the DLL read the cleared row, so SB may dress her without the
-- cut (review F5). sbo off and the module off (self.stop, her H4 default) equip that suit at once over an SBOChar_ item.
-- Over one of SB's suits with a Lily row they ask SB's equip of it again at once: the wiring asks the swap off first.
-- They keep the Lily row for the next load.
-- o for it: native() the switch; where() 'coop', 'online' or 'save'; sb() characters/sb.lua's read (a table, or nil
-- and why); give(alias) and equip(alias), true once sent; row(id) the Lily row for the coop slot (nil: no store yet);
-- suit() (optional) the last of SB's suits the store keeps for the coop slot, before self.seen's; chosen() (optional)
-- the Lily row the store keeps for the coop slot, nil for none; reads() (optional)
-- the DLL's store reads modulo Front.READS, nil without them (no wait then); missing(row) (optional) which asset of
-- the row is not on this PC (characters/wear.lua's Wear.missing), nil for none; log(line).
local Roster=require('characters.roster')
local List=require('characters.rows.list')
local Front={}
Front.READS=63 -- The DLL's read count wraps there (native sbo_char_slots_read).
-- The DLC each condition group of the batch stands for, as the notices name it.
Front.DLC={CG_NikkeDLC_Item='NIKKE',CG_NierDLC_Item='NieR:Automata'}
-- The DLC a roster id needs, or nil.
function Front.dlc(id)
    local r=List.BY_ID[id]
    return r and r.group and Front.DLC[r.group] or nil
end
-- characters/wear.lua's and characters/commands.lua's answers -> the notice key and its %s, by their own words.
local SAID={
    {'^EVE plays as (.+)%. ','on'},
    {'^(.+) is off: EVE\'s own look is back%.$','off'},
    {'^No character is worn%.$','none'},
    {'^a sbo wear suit is on','wear_on'},
    {'^a cutscene plays','cutscene'},
    {'^no EVE in the world','no_eve'},
    {'^(.+) is missing on this PC$','missing'},
    {'^EVE could not play as (.-):','failed'},
    {'^sbo character needs','no_link'},
    {'^Use: sbo character','use'},
    {'^Stellar Closet has a look','closet_stuck'},
}
function Front.key(line)
    for _,s in ipairs(SAID) do
        local arg=tostring(line):match(s[1])
        if arg then return s[2],s[1]:find('(',1,true) and arg or nil end
    end
    return nil
end
function Front.new(o)
    local self={}
    -- The notice for an answer: its own words, else the answer itself (English, as the log has it).
    local function told(line)
        local key,arg=Front.key(line)
        if key then o.tell(key,arg) else o.tell('said',tostring(line)) end
    end
    -- A kept closet look back: said when it came back or could not; nothing when there was none or a newer one is on.
    local function give_back()
        local back,why=o.aside.give()
        if back==true then o.tell('closet_back')
        elseif back==false then o.tell('closet_lost') end
        return why
    end
    local log=o.log or function() end
    local kept_suit=nil -- The last of SB's suits seen in slot 5 (self.seen), for sbo character off.
    local dlc_known={} -- id -> false (fails) or true, once SB answered.
    local waiting -- {alias=, mark=, why=}: SB's equip of slot 5's suit, asked once the DLL read the store twice.
    local function native() return o.native~=nil and o.native()==true end
    local function own(alias) return type(alias)=='string' and alias:match('^SBOChar_')~=nil end
    -- SB's answer now, with the DLC answers kept for the creator and the list.
    local function read()
        local t,why=o.sb()
        if not t then log('SB items not read: '..tostring(why)); return nil end
        for id,it in pairs(t.items) do if it.pass~=nil then dlc_known[id]=it.pass end end
        return t
    end
    -- The DLC name that keeps id from her (SB's condition failed for her), or nil.
    function self.locked(id)
        local dlc=Front.dlc(id)
        if not dlc or not native() then return nil end
        if dlc_known[id]==nil and o.sb then read() end
        return dlc_known[id]==false and dlc or nil
    end
    -- Each characters tick with SB's slot 5 alias (or nil): the last of SB's own suits is kept for sbo character off.
    function self.seen(alias)
        if type(alias)=='string' and not own(alias) then kept_suit=alias end
    end
    -- SB's equip of alias asked again once the DLL read the new row (self.tick); at once with no read count.
    local function again(alias,why)
        local mark=o.reads and o.reads()
        if mark==nil then return o.equip(alias) and 'asked' or 'not asked' end
        waiting={alias=alias,mark=mark,why=why}
        return 'asked once the DLL read the row'
    end
    -- Each characters tick on the coop save: the waiting equip, once the read count passed its mark by two.
    function self.tick()
        if not waiting then return end
        local n=o.reads and o.reads()
        if n~=nil and (n-waiting.mark)%Front.READS<2 then return end
        local w=waiting
        waiting=nil
        local t=o.where()=='coop' and read()
        if not (t and t.slot5==w.alias) then
            return log(w.why..': slot 5 no longer holds '..w.alias..', SB\'s equip not asked')
        end
        log(w.why..': SB\'s equip of '..w.alias..' asked again ('..tostring(o.equip(w.alias))..'), G-6 unread')
    end
    local function refuse(key,line,...)
        log(line)
        o.tell(key,...)
        return false,line
    end
    -- row on her through SB's equipment, or false and why; nil when today's path takes it (Online). mix (EVE's suit
    -- materials kept) is today's wear, which sbo character off and sbo off take back in Online only: refused elsewhere.
    local function pick(row,mix)
        local where=o.where()
        if where=='online' then
            log('pick '..row.id..': Online, no give or equip (the server gives, D8): today\'s path')
            return nil
        end
        if where~='coop' then
            return refuse('own_save','pick '..row.id..' refused: characters play on the coop save only')
        end
        if mix then return refuse('mix','pick '..row.id..' mix refused: mix plays in Online only',row.name) end
        local t=read()
        local it=t and t.items[row.id]
        if it and it.pass==false then
            return refuse('dlc','pick '..row.id..' refused: no '..Front.dlc(row.id)..' DLC',row.name,Front.dlc(row.id))
        end
        if Front.dlc(row.id) and not (it and it.pass) then
            log('pick '..row.id..': the DLC answer is unknown, SB\'s own gate decides')
        end
        local gone=o.missing and o.missing(row)
        if gone then
            log('pick '..row.id..' refused: '..gone)
            told(gone)
            return false,gone
        end
        if t and t.slot5 then self.seen(t.slot5) end
        if row.of=='lily' and t and t.slot5 and not own(t.slot5) then
            local taken=o.row(row.id)
            local why='pick '..row.id..' over '..t.slot5
            log(why..': row '..(taken and 'kept, SB\'s equip '..again(t.slot5,why)
                or 'not kept (no store yet), the new row shows at the next dress'))
            o.tell('on',row.name)
            return true,'EVE plays as '..row.name..' in her suit.'
        end
        local alias=List.BY_ID[row.id].alias
        local gave=not (it and it.held) and o.give(alias)
        local equipped=o.equip(alias)
        log('pick '..row.id..': '..alias..(gave and ' given, ' or ' held, ')..(equipped and 'equipped' or 'not equipped'))
        if not equipped then return refuse('failed','EVE could not play as '..row.name..': no equip request',row.name) end
        o.tell('on',row.name)
        return true,'EVE plays as '..row.name..'. sbo character off gives her own look back.'
    end
    -- sbo character off through SB's equipment: the kept suit equipped over an SBOChar_ item; the Lily row cleared.
    local function off()
        local t=read()
        local lily=o.chosen and o.chosen()
        if o.row then o.row(nil) end
        if lily and t and type(t.slot5)=='string' and not own(t.slot5) then
            local why='off over '..t.slot5
            log(why..': the Lily row '..lily..' cleared, SB\'s equip '..again(t.slot5,why))
            o.tell('off',Roster.get(lily) and Roster.get(lily).name or lily)
            return true,'EVE\'s own look is back.'
        end
        if not (t and own(t.slot5)) then
            log('off: slot 5 holds no SBOChar_ item, nothing equipped')
            o.tell('none')
            return true,'No character is worn.'
        end
        local suit=o.suit and o.suit() or kept_suit
        if not suit then
            log('off: no suit of SB kept, nothing equipped')
            o.tell('none')
            return false,'No suit of EVE is kept.'
        end
        local equipped=o.equip(suit)
        log('off: '..suit..' equipped ('..tostring(equipped)..') over '..t.slot5)
        o.tell('off',Roster.get(t.slot5:sub(9)) and Roster.get(t.slot5:sub(9)).name or t.slot5)
        return true,'EVE\'s own suit is back.'
    end
    -- sbo off or the module off on a coop save with the switch on: the kept suit equipped at once over an SBOChar_ item
    -- (sent only while EVE is in the world). Nothing over one of SB's suits.
    function self.stop()
        waiting=nil
        if not (native() and o.where()=='coop') then return end
        local t=read()
        if t and type(t.slot5)=='string' and not own(t.slot5) and o.chosen and o.chosen() then
            return log('stop: SB\'s equip of '..t.slot5..' asked again ('..tostring(o.equip(t.slot5))
                ..') over the Lily row, G-6 unread')
        end
        if not (t and own(t.slot5)) then return end
        local suit=o.suit and o.suit() or kept_suit
        if not suit then return log('stop: no suit of SB kept, '..t.slot5..' stays on until her next pick') end
        log('stop: '..suit..' equipped ('..tostring(o.equip(suit))..') over '..t.slot5)
    end
    -- A put's end: her notice, then the closet look's (took: this put set it aside).
    local function landed(id,ok,line,took)
        if ok then o.tell('on',Roster.get(id).name) else told(line) end
        if took then
            if ok then o.tell('closet_aside') else give_back() end
        end
    end
    if o.wear then o.wear.landed,o.wear.set_aside=landed,o.aside and o.aside.take end
    function self.character(sub,extra)
        local row=(extra==nil or extra=='mix') and sub~=nil and Roster.get(sub)
        local plan=native() and (extra==nil or row~=nil)
        if plan and sub=='off' and o.where()=='coop' then
            local ok,line=off()
            if ok and o.aside and o.aside.kept() then give_back() end
            return ok,line
        end
        local took,why=nil,nil
        local coop=plan and row and o.where()=='coop'
        if coop and not List.BY_ID[row.id] then -- The test tries (Roster.tries) have no item to equip.
            local line=row.name..' can be tried in Online only.'
            return refuse('said','pick '..row.id..' refused: '..line,line)
        end
        if coop and o.aside and o.wear then took,why=o.aside.take() end
        if took==false then
            o.tell('closet_stuck')
            return false,'Stellar Closet look not set aside: '..tostring(why)
        end
        local ok,line
        if plan and row then ok,line=pick(row,extra=='mix') end -- nil: today's path (Online).
        local today=ok==nil
        if today then ok,line,took=o.commands.character(sub,extra) end
        if row then
            if today then
                if not (ok and o.wear and o.wear.loading()) then landed(sub,ok,line,took) end -- Else at her frame.
            elseif took then
                if ok then o.tell('closet_aside') else give_back() end
            end
        elseif sub=='off' and extra==nil then
            told(line)
            if ok and o.aside and o.aside.kept() then give_back() end
        elseif sub=='list' and extra==nil and ok then
            local names={}
            for i,id in ipairs(Roster.list) do names[i]=Roster.get(id).name end
            o.tell('list',table.concat(names,', '))
            for _,id in ipairs(Roster.list) do
                if self.locked(id) then o.tell('dlc',Roster.get(id).name,self.locked(id)) end
            end
        else told(line) end
        return ok,line
    end
    return self
end
return Front
