-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/online/record.lua: the class record of the played character on the Online save. The SBO server keeps
-- it (SBO-Server docs/api.md, "Class record"): the class picked, Aria's first talk heard (met), the day's XP and each
-- class's earned and spendable XP, respec count and steps. The calls go through online.entry's API client (its
-- entry_api export, one call at a time), in the shape of online/modes/sp/economy/online.lua (not required from it):
--   GET  /v1/me/class?character=<id>                       Class
--   POST /v1/me/class/pick   {character, class}            Class          (waits for the answer)
--   POST /v1/me/class/met    {character}                   Class
--   POST /v1/me/class/use    {character, idem, uses}       Class          (pending file first)
--   POST /v1/me/class/steps  {character, idem, class, cost, steps}  Class (pending file first)
--   POST /v1/me/class/respec {character, idem, class, steps}         Class + price (waits for the answer)
-- Class: {character, class|null, met, day, got, used, trees:[{class, earned, xp, resets, steps}]}. steps is the part
-- of progress/store.lua's class line after its resets: kept=<ids> and each open skill's steps.
-- The record gives choice.lua and progress/store.lua their file texts (choice_text, store_text) and takes their writes
-- (write_choice, write_store): skill use and step buys go to the pending file sbo-class-online-<character>.txt
-- (<idem> use <uses> or <idem> steps <class> <cost> <steps>) and to the server one a call; a pick and a respec are
-- asked at once and answered by a notice. rev() grows with each change, so choice.lua and store.lua read again.
-- A 404 not_found (an SBO server without these routes) marks the record absent for this Lua load: classes stay off
-- in Online. No answer or a 5xx: the state stays, pending lines go again.
local Choice=require('fight.classes.choice')
local Store=require('fight.classes.progress.store')
local Classes=require('fight.classes.classes')
local Record={EVERY=2,REFRESH=60,POST=30,TOOL=2,USES=100}
local function int(v) return math.tointeger(v) end
local function word(v) return type(v)=='table' and type(v.error)=='string' and v.error or nil end

-- A Class answer as {class, met, day, got, used, trees={[class]={earned, xp, resets, steps}}}, or nil.
function Record.take(v)
    if type(v)~='table' or type(v.trees)~='table' or not int(v.got) or not int(v.used) then return nil end
    local day=type(v.day)=='string' and v.day:match('^%d%d%d%d%-%d%d%-%d%d$') or '1970-01-01'
    local s={class=Classes.BY[v.class] and v.class or nil,met=v.met==true,day=day,got=int(v.got),used=int(v.used),
        trees={}}
    for _,t in ipairs(v.trees) do
        if type(t)=='table' and Classes.BY[t.class] and int(t.earned) and int(t.xp) then
            s.trees[t.class]={earned=int(t.earned),xp=int(t.xp),resets=int(t.resets) or 0,
                steps=type(t.steps)=='string' and t.steps or ''}
        end
    end
    return s
end
-- The steps part of a class of Store.parse (p: {skills, kept, resets}), as Store.text writes it after the resets.
function Record.steps(class,p)
    local line=Store.text({day='1970-01-01',got=0,used=0,missions={1,0},last='-',
        classes={[class]={earned=1,xp=0,skills=p.skills,resets=0,kept=p.kept}}})
    return line:match('\n%a+ earned=1 xp=0 ?([^\n]*)\n$') or ''
end
-- A state as progress/store.lua's file text. Its missions and last never move: the server decides mission XP and the
-- ledger counts nothing in Online.
function Record.store_text(s)
    local out={('v2 day=%s got=%d used=%d missions=1.0 last=-\n'):format(s.day,s.got,s.used)}
    for _,c in ipairs(Classes.LIST) do
        local t=s.trees[c.id]
        if t then
            out[#out+1]=('%s earned=%d xp=%d%s%s\n'):format(c.id,t.earned,t.xp,
                t.resets>0 and (' resets=%d'):format(t.resets) or '',t.steps~='' and ' '..t.steps or '')
        end
    end
    return table.concat(out)
end

-- o: api() online.entry's entry_api ({call, busy, ready, character}) or nil while that module is off; steamid() this
-- player's SteamID or nil; read(name) and write(name, text) a file of the mod folder; tell(build) a notice; log(m);
-- clock() in seconds; now() os.time by default; salt a word of this Lua load, 8 random hex digits by default.
-- An idem key is <SteamID>-<now()>-<salt>-<count>: the salt keeps a reload within the same second from making a key
-- again that the server already took (its idem_used refusal).
function Record.new(o)
    local self={}
    local state=nil -- The server's last Class, with our pending changes put in.
    local of=nil -- The character state is of.
    local at=nil -- The clock of the last read, nil: read at the next work.
    local absent=false -- The server has no class routes: for this Lua load.
    local calling,last,rev=false,nil,0
    local due=0 -- When a pending line may go again.
    local said={}
    local counter=0
    local now=o.now or os.time
    local salt=o.salt or ('%08x'):format(math.random(0,0x7fffffff))
    local function once(m) if not said[m] then said[m]=true o.log(m) end end
    local function api() return o.api and o.api() end
    local function character()
        local a=api()
        local c=a and a.character()
        return type(c)=='string' and c:match('^[0-9a-f]+$') and c or nil
    end
    local function changed() rev=rev+1 end
    local function set(s) state=s changed() end
    -- Our calls through the shared client: true, or false and why.
    local function call(verb,url,body,done)
        local a=api()
        if not a then return false,'no entry api' end
        -- Tried again at the next tick: a poller in step on the shared client (SP's, every 2 s too) would starve us.
        if calling or a.busy() or not a.ready() then last=nil return false,'a call runs' end
        local ok,why=a.call(verb,url,body,function(status,v)
            calling=false
            if status==404 and word(v)=='not_found' then
                absent=true
                once('the SBO server has no class record: classes stay off in Online')
                return
            end
            done(status,v)
        end)
        if ok then calling=true end
        return ok,why
    end
    -- The pending file.
    local function file(c) return 'sbo-class-online-'..c..'.txt' end
    local function pending(c)
        local list={}
        for line in ((o.read(file(c))) or ''):gmatch('[^\r\n]+') do
            local idem,kind,rest=line:match('^(%S+) (%a+) ?(.*)$')
            if kind=='use' and int(tonumber(rest)) then
                list[#list+1]={idem=idem,kind=kind,uses=int(tonumber(rest))}
            elseif kind=='steps' then
                local class,cost,steps=rest:match('^(%a+) (%d+) ?(.*)$')
                if class then list[#list+1]={idem=idem,kind=kind,class=class,cost=int(tonumber(cost)),steps=steps} end
            end
        end
        return list
    end
    local function put(c,list)
        local t={}
        for _,e in ipairs(list) do
            t[#t+1]=e.kind=='use' and ('%s use %d\n'):format(e.idem,e.uses)
                or ('%s steps %s %d %s\n'):format(e.idem,e.class,e.cost,e.steps)
        end
        return o.write(file(c),table.concat(t))==true
    end
    local function idem()
        counter=counter+1
        return ('%s-%d-%s-%d'):format(o.steamid() or '0',now(),salt,counter)
    end
    local function drop(c,e)
        local list,keep=pending(c),{}
        for _,x in ipairs(list) do if x.idem~=e.idem then keep[#keep+1]=x end end
        put(c,keep)
    end
    -- A Class answer: the steps bought since still wait in the pending file, so they count over it.
    local function answered(s)
        for _,e in ipairs(pending(of)) do
            local t=e.kind=='steps' and s.trees[e.class]
            if t then t.steps,t.xp=e.steps,math.max(0,t.xp-e.cost) end
        end
        set(s)
    end
    -- A pick or a respec asked: its notice, which the answer's follows (a page line would stay after the answer).
    local function asked() o.tell(function(t) return t.classes.why_asked end) end
    -- The refusal words of the server, by its word: ui/text's classes.server.words.
    local function refused(status,v,what)
        local w=status==0 and 'no_answer' or word(v) or ('http '..status)
        o.log(what..': the SBO server refused it ('..w..')')
        o.tell(function(t)
            local s=t.classes.server
            return s.refused:format(s.words[w] or w)
        end)
    end
    -- One pending line posted: true when a call went.
    local function post(c)
        if o.clock()<due then return false end
        local e=pending(c)[1]
        if not e then return false end
        local url,body='/v1/me/class/use',{character=c,idem=e.idem,uses=e.uses}
        if e.kind=='steps' then
            url,body='/v1/me/class/steps',{character=c,idem=e.idem,class=e.class,cost=e.cost,steps=e.steps}
        end
        return call('POST',url,body,function(status,v)
            local s=status==200 and Record.take(v)
            if s then
                drop(c,e)
                if c==of then answered(s) end
            elseif status>=400 and status<500 and status~=429 and status~=401 then
                drop(c,e) -- A retry cannot change it.
                refused(status,v,e.kind..' '..e.idem)
                at=nil -- Read again: our change is not there.
            else
                due=o.clock()+Record.POST
                once('class '..e.kind..' waits for the SBO server: sent again every '..Record.POST..' s')
            end
        end)==true
    end
    local function refresh(c)
        return call('GET','/v1/me/class?character='..c,nil,function(status,v)
            at=o.clock()
            local s=status==200 and Record.take(v)
            if s and c==of then answered(s)
            elseif not s then
                once('the SBO server\'s class record: '..(status==0 and 'no answer' or 'http '..status))
            end
        end)
    end
    -- Every 250 ms in Online: the work at most every EVERY seconds, one call.
    function self.tick()
        local t=o.clock()
        if absent or last and t-last<Record.EVERY then return end
        last=t
        local c=character()
        if not c then return end
        if c~=of then of,state,at=c,nil,nil changed() end
        if post(c) then return end
        if #pending(c)==0 and (not at or t-at>=Record.REFRESH) then refresh(c) end
    end
    -- open (the record is read), unread (not yet) or absent (no record on this server, or no entry).
    function self.state()
        if absent or not api() then return 'absent' end
        if state and of==character() then return 'open' end
        return 'unread'
    end
    -- This character's key for choice.lua and store.lua, or nil and why: online (no record here) or server (not
    -- read yet).
    function self.key()
        local st=self.state()
        if st=='absent' then return nil,'online' end
        local id=o.steamid()
        if st~='open' or not id then return nil,'server' end
        return id..'-online-'..of
    end
    function self.rev() return rev end
    function self.choice_text() return state and Choice.text(state.class) or nil end
    function self.store_text() return state and Record.store_text(state) or nil end
    -- Whether Aria's first talk was heard, nil while not read.
    function self.met() return state and state.met end
    function self.meet()
        if not state or state.met then return end
        state.met=true
        local c=of
        call('POST','/v1/me/class/met',{character=c},function(status,v)
            local s=status==200 and Record.take(v)
            if s and c==of then answered(s) else at=nil end
        end)
    end
    -- The XP spent in the active class's tree (the recommended level, Q114), nil without one.
    function self.spent()
        local t=state and state.class and state.trees[state.class]
        if state and state.class then return t and t.earned-t.xp or 0 end
    end
    -- choice.lua's write: the pick asked of the server. false and asked once it went (a notice tells its answer), or
    -- false and why.
    function self.write_choice(text)
        local want=Choice.parse(text)
        if not (state and want) then return false,'server' end
        local c=of
        local ok=call('POST','/v1/me/class/pick',{character=c,class=want},function(status,v)
            local s=status==200 and Record.take(v)
            if s then
                if c==of then answered(s) end
                o.log('class '..want..' picked on the SBO server')
                o.tell(function(w) return w.classes.server.picked:format(w.classes.names[want] or want) end)
            else refused(status,v,'pick '..want) end
        end)
        if not ok then return false,'calling' end
        asked()
        return false,'asked'
    end
    -- store.lua's write: skill use and step buys into the pending file and into the state; a respec asked of the
    -- server (false and asked). true, or false and why.
    function self.write_store(text)
        local new=Store.parse(text)
        local old=state and Store.parse(Record.store_text(state))
        if not (new and old) then return false,'server' end
        local c,list=of,pending(of)
        for class,q in pairs(new.classes) do
            local p=old.classes[class] or {earned=0,xp=0,skills={},resets=0,kept={}}
            local steps=Record.steps(class,q)
            if (q.resets or 0)>(p.resets or 0) then
                local ok=call('POST','/v1/me/class/respec',{character=c,idem=idem(),class=class,steps=steps},
                    function(status,v)
                        local s=status==200 and Record.take(v)
                        if s then
                            if c==of then answered(s) end
                            local price=int(type(v)=='table' and v.price) or 0
                            o.log(class..' respec on the SBO server for '..price..' Beta Seeds')
                            o.tell(function(w) return w.classes.server.respec end)
                        else refused(status,v,'respec '..class) end
                    end)
                if ok then asked() end
                return false,ok and 'asked' or 'calling'
            end
            if steps~=Record.steps(class,p) then
                local cost=p.xp-q.xp
                -- shortcut: the server takes a step buy with a cost of 1 or more only, so a variant's on or off is
                -- not kept there; upgrade once SBO-Server takes a cost of 0.
                if cost<1 then return false,'variants' end
                list[#list+1]={idem=idem(),kind='steps',class=class,cost=cost,steps=steps}
            end
        end
        local used=new.day~=old.day and new.used or new.used-old.used
        while used>0 do
            local n=math.min(Record.USES,(used+Record.TOOL-1)//Record.TOOL)
            list[#list+1]={idem=idem(),kind='use',uses=n}
            used=used-n*Record.TOOL
        end
        if not put(c,list) then return false,'write' end
        -- Our changes count at once; the server's answer replaces them, but for the steps that still wait (answered).
        local s={class=state.class,met=state.met,day=new.day,got=new.got,used=new.used,trees={}}
        for class,q in pairs(new.classes) do
            s.trees[class]={earned=q.earned,xp=q.xp,resets=q.resets or 0,steps=Record.steps(class,q)}
        end
        set(s)
        return true
    end
    return self
end
return Record
