-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/grades.lua: grade points, the raid currency, one wallet per coop save. A raid kill pays rank x raid tier:
-- rank 1 to 3 by the body's home tier (zones/bodies.lua: 1-2, 3-4, 5-6; Scarlet 3), 4 on a god spot. SP's arena raids
-- have no body that SBO knows, so their tier counts as the home tier. A later kill of the same zone (or arena tier) on
-- the same day pays a third. A boss one tier below EVE's escalation tier pays half, two or more below a fifth. Each
-- pays 1 at least. No cap. Never bought with seeds, never turned into seeds.
-- The wallet is a text file a save (o.read, o.write): a head line 'v1 grades', then one line a step: 'paid <key> <n>'
-- for a kill under its ledger key, 'spent <key> <n>' for a spend. A key is paid once and spent once. A file with any
-- other line is damaged: it is read again at each ask and never written over. Pure apart from o.
local Grades={HEAD='v1 grades',
    UNREAD='the save slot is not read yet: try again in a moment',
    WRITE='the grade points file cannot be written: try again in a moment',
    DAMAGED='the grade points file is damaged: it is kept as it is',
    PAID='already paid',SPENT='already spent'}

-- The rank of a body by its home tier (nil: Scarlet), or 4 on a god spot.
function Grades.rank(home,god)
    if god then return 4 end
    if not home then return 3 end
    return (home+1)//2
end
-- The points of a kill of rank at raid tier. first: the zone's (or arena tier's) first kill that day. own: EVE's
-- escalation tier (0 counts as 1), nil while escalation is closed.
function Grades.reward(rank,tier,first,own)
    local n=rank*tier
    if not first then n=n//3 end
    local below=own and math.max(own,1)-tier
    if below==1 then n=n//2 elseif below and below>=2 then n=n//5 end
    return math.max(1,n)
end

-- The wallet of a file's text ('' or nil: none yet): {text, points, paid={key=n}, spent={key=n}}, or nil and why.
function Grades.parse(text)
    local w={text=Grades.HEAD..'\n',points=0,paid={},spent={}}
    if text==nil or text=='' then return w end
    local first=true
    for line in text:gmatch('[^\n]*') do
        line=line:gsub('\r$','')
        if first then
            if line~=Grades.HEAD then return nil,'bad head line' end
            first=false
        elseif line~='' then
            local kind,key,n=line:match('^(%a+) (%S+) (%d+)$')
            n=math.tointeger(tonumber(n))
            local book=(kind=='paid' or kind=='spent') and w[kind]
            if not book or not n or n<1 or book[key] then return nil,'bad line: '..line end
            book[key]=n
            w.points=w.points+(kind=='paid' and n or -n)
            if w.points<0 then return nil,'more spent than paid' end
        end
    end
    w.text=text:sub(-1)=='\n' and text or text..'\n'
    return w
end

-- o: save() the save's key, or nil and why while the wallet is off here (Grades.UNREAD while the status cannot be
-- read); read(key) the file's text, '' when there is none, nil when it cannot be read; write(key, text) true once on
-- disk; log(m).
function Grades.new(o)
    local self={}
    local key,wallet,bad=nil,nil,nil -- The save's key, its wallet and the why of a damaged file.
    local news={} -- ledger key -> {points, total} of a kill paid this Lua load, for its notice.
    local function load()
        local k,why=o.save()
        if not k then return nil,why end
        if k~=key or bad then
            local text=o.read(k)
            if text==nil then return nil,Grades.UNREAD end
            local w,e=Grades.parse(text)
            if e and e~=bad then o.log('grades: '..k..': '..e..': the file is kept as it is') end
            key,wallet,bad=k,w,e
        end
        if bad then return nil,Grades.DAMAGED end
        return wallet
    end
    local function add(kind,id,n)
        local w,why=load()
        if not w then return nil,why end
        if w[kind][id] then return nil,kind=='paid' and Grades.PAID or Grades.SPENT end
        if kind=='spent' and w.points<n then
            return nil,string.format('%d grade points: it costs %d',w.points,n)
        end
        local text=w.text..kind..' '..id..' '..n..'\n'
        if not o.write(key,text) then return nil,Grades.WRITE end
        wallet=Grades.parse(text)
        return wallet.points
    end
    local function valid(id,n)
        return type(id)=='string' and #id<=120 and id:match('^%S+$') and math.type(n)=='integer' and n>=1
    end

    -- The points of this save, or nil and why.
    function self.have()
        local w,why=load()
        if not w then return nil,why end
        return w.points
    end
    -- Spends n points under key: true the first time, or false and why (Grades.SPENT for a key spent before).
    function self.spend(id,n)
        if not valid(id,n) then return false,'a spend needs a key with no space and a whole number of 1 or more' end
        local total,why=add('spent',id,n)
        if not total then return false,why end
        o.log('grades: '..id..' spent '..n..', '..total..' left')
        return true
    end
    -- A raid kill's points under its ledger key. True once paid, paid before or not payable (logged once: a damaged
    -- file, no coop save); false and why while it waits (a write that failed, the save unread): the caller tries
    -- again with the same key.
    function self.kill(id,n)
        local total,why=add('paid',id,n)
        if total then
            news[id]={n,total}
            o.log('grades: '..id..' paid '..n..', '..total..' in all')
            return true
        end
        if why==Grades.WRITE or why==Grades.UNREAD then return false,why end
        if why~=Grades.PAID then o.log('grades: '..id..' not paid: '..tostring(why)) end
        return true
    end
    -- The points and the new total a kill of this Lua load paid under key, once; nothing for another key.
    function self.news(id)
        local n=news[id]
        news[id]=nil
        if n then return n[1],n[2] end
    end
    -- sbo raid grades: the wallet in one line.
    function self.status()
        local w,why=load()
        if not w then return 'grade points: '..tostring(why) end
        local paid,spent=0,0
        for _ in pairs(w.paid) do paid=paid+1 end
        for _ in pairs(w.spent) do spent=spent+1 end
        return string.format('grade points: %d (%d kills paid, %d spends)',w.points,paid,spent)
    end
    return self
end
return Grades
