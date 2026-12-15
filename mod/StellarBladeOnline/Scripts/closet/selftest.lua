-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo closet selftest (Schizo 8 Dec 2026: the stress test, CNS off): varied looks worn one after another (a body
-- outfit, a hair, a head piece, one of the suit's option toggles, a colour role and a shape value at once), each read
-- back from the engine once it settles, one line a check in UE4SS.log:
--   closet selftest: PASS|FAIL|SKIP <check> <case>:<body> <detail>
-- and one END line with the counts. One step a tick, never while paused or with no world. The player's own look,
-- colours, shape and the toggles it touched are put back at the end (stop too).
--   sbo closet selftest [<n>|all|<fit>] [seed <s>]   n random cases (8), every suit in turn, or one suit
--   sbo closet selftest all from <k>                 every suit from the k-th on (past one that crashed the game)
--   sbo closet selftest presets                       a preset saved, another look, the preset worn again
--   sbo closet selftest reload | check                what a reload must keep, written; read back after it
--   sbo closet selftest off                           stops it, the look put back
local U=require('core.unreal')
local Dress=require('closet.dress')
local Fits=require('closet.fits')
local Slots=require('closet.slots')
local Colour=require('closet.colour')
local Tints=require('closet.tints')

local Selftest={}
Selftest.SETTLE=1.0 -- s after a wear before its checks: the colour and shape layers paint at the next frames.
Selftest.STEADY=2.0 -- s with no apply after the checks (watchdog: nothing outside puts her look back).
Selftest.TIMEOUT=15 -- s a case may wait to settle.
Selftest.N=8
Selftest.FILE='sbo-closet-selftest.txt'
Selftest.USE='Use: sbo closet selftest [<n>|all|<fit>] [seed <s>] | all from <k> | presets | reload | check | off'
Selftest.BAD={'WorldGridMaterial','DefaultMaterial','DefaultDeferredDecalMaterial'} -- Untextured materials.
local SWATCHES={'crimson','azure','emerald','gold','violet','rose','teal','sand'} -- Never black: (0,0,0) reads as none.
local TINT='Base Color Tint'

local function path_of(o) return o and Dress.path_of(o) or nil end
local function mesh_of(c) local m; pcall(function() m=U.valid(c.SkeletalMesh) end); return path_of(m) end
-- A name a player reads: no raw string-table key (Item_..._Name), no fit id.
function Selftest.raw_name(name,id)
    if type(name)~='string' or name=='' then return 'empty' end
    if name:find('^Item_') or name:find('_Name$') then return 'raw key' end
    -- A name equal to the fit id is the pack's own DisplayName (selftest of 8 Dec 2026: Godfather, Kasumi, Sombra,
    -- each set so by its author): no fail.
    return nil
end
-- The ids the test picks from: suits, hairs and head pieces (sorted, so a seed picks the same again).
function Selftest.lists(packs)
    local suits,hairs,heads={},{},{}
    for id,f in pairs(packs or {}) do
        if not f.Unlisted and (f.CharacterID==nil or f.CharacterID=='EVE') then -- Comrades' outfits: their own lists.
            if f.Slot==nil or f.Slot=='FullOutfit' then suits[#suits+1]=id
            elseif f.Slot=='Hair' then hairs[#hairs+1]=id
            elseif Slots.group(f.Slot)=='head' and f.Slot~='Ponytail' and f.Slot~='Face' then heads[#heads+1]=id end
        end
    end
    table.sort(suits) table.sort(hairs) table.sort(heads)
    return suits,hairs,heads
end
-- A suit's toggles one may set ({index, default}): its MaterialToggles that follow no other.
function Selftest.toggles(fit)
    local out={}
    for _,t in ipairs(fit and fit.Controls and fit.Controls.MaterialToggles or {}) do
        local i=type(t.MaterialIndex)=='number' and math.tointeger(t.MaterialIndex)
        if i and i>=0 and t.ControlledBy==nil then out[#out+1]=i end
    end
    return out
end

function Selftest.new(o)
    local log,dress,options,colour,shape=o.log,o.dress,o.options,o.colour,o.shape
    local clock=o.clock or os.clock
    local self={}
    local run=nil -- The run: {cases, i, step, n={PASS,FAIL,SKIP}, ...}
    local function say(kind,check,detail)
        run.n[kind]=(run.n[kind] or 0)+1
        local c=run.case
        log(('closet selftest: %s %s %d:%s %s'):format(kind,check,run.i or 0,c and c.body or '-',detail or ''))
    end
    -- f -> true[,detail] | false,why | 'skip',why; a raise is a FAIL.
    local function check(name,f)
        local ok,r,why=pcall(f)
        if not ok then return say('FAIL',name,'raised '..U.why(r)) end
        say(r==true and 'PASS' or r=='skip' and 'SKIP' or 'FAIL',name,why)
    end
    -- Review of PR 65: a generator of its own (an LCG), seeded per run. math.randomseed reseeded the one every module
    -- shares (online/modes/sp/legacy/host.lua keeps it for the same reason). The same seed gives the same cases.
    local state=0
    local function random(m,n)
        state=(state*1103515245+12345)%2147483648
        local x=state/2147483648
        if not m then return x end
        if not n then m,n=1,m end
        return m+math.floor(x*(n-m+1))
    end
    local function pick(list) return #list>0 and list[random(#list)] or nil end
    -- Cases: n random mixes, each suit in turn (all), or one suit.
    local function cases(word,n)
        local suits,hairs,heads=Selftest.lists(Fits.PACKS)
        local out={}
        local function case(body)
            local c={body=body,hair=random()<0.6 and pick(hairs) or nil,
                head=random()<0.4 and pick(heads) or nil,role=Colour.ROLES[random(3)],
                swatch=SWATCHES[random(#SWATCHES)]}
            local t=Selftest.toggles(Fits.PACKS[body])
            if #t>0 and random()<0.7 then c.toggle=t[random(#t)] end
            return c
        end
        if word=='all' then for _,id in ipairs(suits) do out[#out+1]=case(id) end
        elseif word and Fits.PACKS[word] then out[1]=case(word)
        else for _=1,math.min(n or Selftest.N,#suits) do out[#out+1]=case(pick(suits)) end end
        return out
    end
    -- What the run changes, kept to put back.
    local function snapshot()
        return {choices=dress.choices(),colour=colour.words(),shape=shape.words(),toggles={}}
    end
    local function give_back(r)
        local s=r.saved
        for _,t in ipairs(s.toggles) do pcall(options.set,t.fit,t.v,t.key,t.value) end
        pcall(colour.take,s.colour)
        pcall(shape.take,s.shape)
        local ok,why
        if s.choices and #s.choices>0 then ok,why=pcall(dress.wear,s.choices) else ok,why=pcall(dress.off) end
        log('closet selftest: your look back: '..tostring(why))
    end
    -- The engine checks of the look worn now (c: the case, or nil: what is worn).
    local function checks(c)
        local plan=dress.plan() or {}
        local parts=dress.parts() or {}
        local fit=c and Fits.get(c.body)
        if c then
            check('name',function()
                local bad=Selftest.raw_name(fit and fit.Outfit,c.body)
                if bad then return false,bad..': '..tostring(fit and fit.Outfit) end
                return true,fit.Outfit
            end)
        end
        check('mesh',function()
            if #parts==0 then return false,'no part' end
            local bad={}
            for _,p in ipairs(parts) do
                local now=p.c and mesh_of(p.c)
                if not p.c then bad[#bad+1]=tostring(p.fit)..' gone'
                elseif now~=p.mesh then bad[#bad+1]=('%s shows %s, not %s'):format(tostring(p.fit),tostring(now),
                    tostring(p.mesh))
                elseif not p.c:IsVisible() then bad[#bad+1]=tostring(p.fit)..' hidden' end
            end
            if #bad>0 then return false,table.concat(bad,'; ') end
            return true,#parts..' parts'
        end)
        if c and plan.body and fit and fit.Mesh then
            check('body',function()
                if plan.body.fit~=c.body then return false,'plan body '..tostring(plan.body.fit) end
                local now=parts[1] and parts[1].c and mesh_of(parts[1].c)
                if plan.body.whole and now~=fit.Mesh then return false,'shows '..tostring(now)..', not '..fit.Mesh end
                return true
            end)
        end
        check('sections',function()
            local bad,n=0,0
            local function walk(a,p)
                if not (a and p and p.c and a.show) then return end
                -- Selftest of 8 Dec 2026: a pack's own Lua mod (YurikoXXTBNun) hides the skin slots under its
                -- garments each tick, the slots its sidecar lists in Hide. Such a slot hidden on a whole wear passes.
                local covered={}
                for _,h in ipairs(type(a.whole)=='table' and a.whole.Hide or {}) do covered[h]=true end
                for i=0,Tints.slot_count(p.c)-1 do
                    n=n+1
                    local shown=p.c:IsMaterialSectionShown(i,0)==true
                    if shown~=(a.show[i]==true) and not (covered[i] and not shown) then bad=bad+1 end
                end
            end
            walk(plan.body,parts[1])
            for i,a in ipairs(plan.added or {}) do walk(a,parts[1+i]) end
            if bad>0 then return false,bad..' of '..n..' sections not as planned' end
            return true,n..' sections'
        end)
        check('material',function()
            local bad,none,where={},0,{}
            for _,p in ipairs(parts) do
                if p.c then
                    for i=0,Tints.slot_count(p.c)-1 do
                        if p.c:IsMaterialSectionShown(i,0) then
                            local m=U.valid(p.c:GetMaterial(i))
                            -- Selftest of 8 Dec 2026: 60 slots, SB's own Skin Suit's too, are empty in the mesh asset
                            -- itself (drawn so by SB and CNS alike). A fail is a slot the asset fills and the wear lost.
                            local mesh=U.valid(p.c.SkeletalMesh)
                            local own=nil
                            pcall(function() own=U.valid(mesh.Materials[i+1].MaterialInterface) end)
                            if not m then
                                if own then
                                    none=none+1
                                    where[#where+1]=('%s slot %d of %s'):format(tostring(p.fit),i,tostring(mesh and path_of(mesh)))
                                end
                            else
                                local _,_,chain=Tints.params(m)
                                local names={path_of(m) or ''}
                                for _,x in ipairs(chain or {}) do names[#names+1]=tostring(x) end
                                local all=table.concat(names,' ')
                                for _,b in ipairs(Selftest.BAD) do
                                    if all:find(b,1,true) then bad[#bad+1]=('%s slot %d %s'):format(tostring(p.fit),i,b) end
                                end
                            end
                        end
                    end
                end
            end
            if #bad>0 then return false,table.concat(bad,'; ') end
            if none>0 then return false,none..' shown slot(s) with no material: '..table.concat(where,'; ') end
            return true
        end)
        if c and c.toggle and plan.body and plan.body.whole then
            check('toggle',function()
                local p=parts[1]
                if c.toggle>=Tints.slot_count(p.c) then return 'skip','past the slots' end
                local shown=p.c:IsMaterialSectionShown(c.toggle,0)==true
                if c.blocked then return 'skip',c.blocked end
                if shown~=c.toggle_value then
                    return false,('slot %d shown %s, toggle %s'):format(c.toggle,tostring(shown),tostring(c.toggle_value))
                end
                return true,('slot %d %s'):format(c.toggle,c.toggle_value and 'on' or 'off')
            end)
        end
        if c and c.role then
            check('colour',function()
                local _,want=colour.get(c.role)
                local tried,seen=0,nil
                for _,p in ipairs(parts) do
                    for i,slot in pairs(p.c and p.slots or {}) do
                        if Colour.role(slot)==c.role and not options.owns(p.c,i) then
                            local m=U.valid(p.c:GetMaterial(i))
                            local names=m and Tints.params(m) or {}
                            if names['vec:'..TINT] then
                                tried=tried+1
                                local v=U.value_of(m:K2_GetVectorParameterValue(FName(TINT)))
                                local d=math.max(math.abs(v.R-want.R),math.abs(v.G-want.G),math.abs(v.B-want.B))
                                if d>0.01 then
                                    return false,('%s slot %d (%s) reads %.3f %.3f %.3f, not %.3f %.3f %.3f'):format(
                                        tostring(p.fit),i,slot,v.R,v.G,v.B,want.R,want.G,want.B)
                                end
                                seen=slot
                            end
                        end
                    end
                end
                if tried==0 then return 'skip','no '..c.role..' slot with '..TINT end
                return true,tried..' slot(s) '..c.swatch..' ('..tostring(seen)..')'
            end)
        end
        if c and c.morph then
            check('shape',function()
                local p=parts[1]
                local w=p and p.c and p.c:GetMorphTarget(FName(c.morph))
                if type(w)~='number' then return false,'no weight read' end
                if math.abs(w-c.value/100)>0.001 then return false,('%s reads %.3f, not %.2f'):format(c.morph,w,c.value/100) end
                return true,c.morph..' '..c.value..'%'
            end)
        end
        if c and (c.hair or c.head) then
            check('head',function()
                local worn=o.head and o.head.worn() or {}
                local miss={}
                for _,id in ipairs({c.hair or false,c.head or false}) do
                    if id and not worn[id] then miss[#miss+1]=id end
                end
                if #miss>0 then return false,'not worn: '..table.concat(miss,', ') end
                return true
            end)
        end
    end
    -- One step a tick: the state names.
    local STEP={}
    function STEP.next(r)
        r.i=(r.i or 0)+1
        r.case=r.cases[r.i]
        if not r.case then return r.after or 'finish' end
        return 'warm'
    end
    function STEP.warm(r)
        local c=r.case
        r.warm=r.warm or {c.body,c.hair or false,c.head or false}
        local id=table.remove(r.warm,1)
        if id==nil then r.warm=nil; return 'prep' end
        if id and not dress.installed(id) then
            say('SKIP','installed',tostring(id)..' does not load')
            if id==c.body then r.warm=nil; return 'next' end
            if id==c.hair then c.hair=nil else c.head=nil end
        end
        return 'warm'
    end
    function STEP.prep(r)
        local c=r.case
        if c.toggle then
            local v=options.variant(c.body)
            local key='toggle:'..c.toggle
            local was=options.get(c.body,v,key)
            if type(was)=='boolean' then
                r.saved.toggles[#r.saved.toggles+1]={fit=c.body,v=v,key=key,value=was}
                c.toggle_value=not was
                local ok,line=options.set(c.body,v,key,c.toggle_value)
                if not ok then c.toggle=nil elseif line and (line:find('follows',1,true) or line:find('shares',1,true)
                    or line:find('cannot',1,true)) then c.blocked=line end
            else c.toggle=nil end
        end
        colour.set(c.role,c.swatch)
        return 'wear'
    end
    function STEP.wear(r)
        local c=r.case
        local choices={{fit=c.body}}
        if c.hair then choices[#choices+1]={fit=c.hair} end
        if c.head then choices[#choices+1]={fit=c.head} end
        local t=clock()
        local ok,line=dress.wear(choices)
        -- A pack whose own dependency is not installed (selftest of 8 Dec 2026: ACC_EAR_Christmas_02_AnimBP_C) is
        -- refused and told to the player: the pack's gap, no closet fail.
        if not ok and tostring(line):find('is missing on this PC',1,true) then say('SKIP','wear',tostring(line)); return 'next' end
        if not ok then say('FAIL','wear',tostring(line)); return 'next' end
        say('PASS','wear',('%s (%.0f ms)'):format(tostring(line),(clock()-t)*1000))
        r.at=clock()
        return 'settle'
    end
    function STEP.settle(r)
        local c=r.case
        if clock()-r.at<Selftest.SETTLE or dress.held() then
            if clock()-r.at>Selftest.TIMEOUT then say('FAIL','settle','still held'); return 'next' end
            return 'settle'
        end
        -- The shape's rows fill after a paint: one value set once there are rows, then settle again.
        if not c.morph and not c.shaped then
            c.shaped=true
            local rows=shape.rows() or {}
            if #rows>0 then
                c.morph=rows[random(#rows)]
                c.value=10*random(3,9)
                shape.set(c.morph,c.value)
                r.at=clock()
                return 'settle'
            end
        end
        return 'check'
    end
    function STEP.check(r)
        checks(r.case)
        r.applied,r.at=dress.applied(),clock()
        return 'steady'
    end
    function STEP.steady(r)
        if clock()-r.at<Selftest.STEADY then return 'steady' end
        check('steady',function()
            local st=dress.status() or ''
            if st:find('stopped',1,true) or st:find('paused',1,true) then return false,st end
            if dress.applied()~=r.applied then return false,'put again '..(dress.applied()-r.applied)..' time(s)' end
            return true
        end)
        if r.case.morph then shape.set(r.case.morph,0) end
        return 'next'
    end
    -- Presets: case A saved, case B worn, the preset worn again and read back.
    function STEP.preset_save(r)
        local n,line=o.presets.save('selftest')
        if not n then say('FAIL','preset save',tostring(line)); return 'finish' end
        r.preset=n
        local worn=o.presets.worn() or {}
        say(worn[n] and 'PASS' or 'FAIL','preset worn after save','preset '..n)
        r.preset_choices=Dress.words(dress.choices())
        r.cases={r.case_b}; r.i=0; r.after='preset_back'
        return 'next'
    end
    function STEP.preset_back(r)
        local worn=o.presets.worn() or {}
        say(not worn[r.preset] and 'PASS' or 'FAIL','preset left','another look worn')
        local ok,why=o.presets.wear(r.preset)
        if not ok then say('FAIL','preset wear',tostring(why)); return 'finish' end
        r.at=clock()
        return 'preset_check'
    end
    function STEP.preset_check(r)
        if clock()-r.at<Selftest.SETTLE or dress.held() then return 'preset_check' end
        -- Game check of 0a4e36571: the preset also keeps her SB head (hair, earring, ponytail) as closet choices.
        local now=Dress.words(dress.choices())
        local have={}
        for w in now:gmatch('%S+') do have[w]=true end
        local miss={}
        for w in r.preset_choices:gmatch('%S+') do if not have[w] then miss[#miss+1]=w end end
        say(#miss==0 and 'PASS' or 'FAIL','preset look',now..(#miss==0 and '' or ' lacks '..table.concat(miss,' ')))
        local worn=o.presets.worn() or {}
        say(worn[r.preset] and 'PASS' or 'FAIL','preset marked','preset '..r.preset)
        checks(nil)
        if not r.keep_preset then o.presets.delete(r.preset) end
        return 'finish'
    end
    function STEP.finish(r)
        if not r.keep_look then give_back(r) end
        log(('closet selftest: END %d pass, %d fail, %d skip, %d case(s), seed %d, %.0f s'):format(r.n.PASS or 0,
            r.n.FAIL or 0,r.n.SKIP or 0,#(r.all or r.cases),r.seed,clock()-r.started))
        return nil
    end
    -- Reload: what must come back, written; check reads it after the reload.
    local function reload()
        local text=table.concat({Dress.words(dress.choices()),colour.words(),shape.words()},'\t')
        if not (o.store and o.store.save) then return false,'closet: no store' end
        o.store.save(text)
        log('closet selftest: reload now: '..text)
        return true,'closet selftest: written; reload (Ctrl+R or a restart), then sbo closet selftest check'
    end
    local function after_reload()
        local text=o.store and o.store.load and o.store.load()
        if not text or text=='' then return false,'closet: nothing written (sbo closet selftest reload)' end
        local look,col,shp=text:match('^([^\t]*)\t([^\t]*)\t(.*)$')
        run={n={},seed=0,started=clock(),cases={},saved=snapshot(),keep_look=true}
        local now=Dress.words(dress.choices())
        say(now==look and 'PASS' or 'FAIL','reload look',now..(now==look and '' or ' not '..tostring(look)))
        say(colour.words()==col and 'PASS' or 'FAIL','reload colour',colour.words())
        say(shape.words()==shp and 'PASS' or 'FAIL','reload shape',shape.words())
        if look~='' then checks(nil) end -- No closet look (SB's own suit on): no parts of ours to read.
        local r=run
        run=nil
        pcall(o.store.clear)
        return true,('closet selftest: reload %d pass, %d fail'):format(r.n.PASS or 0,r.n.FAIL or 0)
    end
    function self.run(word,a,b)
        if word=='off' then return self.stop() end
        if run then return false,'closet selftest: already running (sbo closet selftest off)' end
        if word=='reload' then return reload() end
        if word=='check' then return after_reload() end
        local seed=os.time()
        if word=='seed' then seed,word=tonumber(a) or seed,nil end
        if a=='seed' then seed=tonumber(b) or seed end
        state=(math.tointeger(seed) or 0)%2147483648
        run={n={},seed=seed,started=clock(),saved=snapshot()}
        if word=='presets' then
            local two=cases(nil,2)
            if #two<2 then run=nil; return false,'closet selftest: needs two installed suits' end
            run.cases,run.case_b,run.after,run.all={two[1]},two[2],'preset_save',two
        else
            run.cases=cases(word,tonumber(word))
            local from=a=='from' and math.tointeger(tonumber(b))
            if from and from>1 then for _=1,math.min(from-1,#run.cases) do table.remove(run.cases,1) end end
        end
        if #run.cases==0 then run=nil; return false,'closet selftest: no suit installed' end
        run.step='next'
        log(('closet selftest: start: %d case(s), seed %d'):format(#run.cases,seed))
        return true,('closet selftest: %d case(s), seed %d (UE4SS.log)'):format(#run.cases,seed)
    end
    function self.tick()
        if not run or not run.step or not o.world() or o.paused() then return end
        local fine,e=pcall(STEP[run.step],run)
        if not fine then
            log('closet selftest: step '..run.step..' raised: '..U.why(e))
            if run.step=='finish' then e=nil elseif run.step=='next' then e='finish' else e='next' end
        end
        run.step=e
        if not e then run=nil end
    end
    function self.running() return run~=nil end
    function self.stop()
        if not run then return true,'closet selftest: not running' end
        local r=run
        run=nil
        pcall(give_back,r)
        if r.preset and not r.keep_preset then pcall(o.presets.delete,r.preset) end
        return true,'closet selftest: stopped'
    end
    return self
end

return Selftest
