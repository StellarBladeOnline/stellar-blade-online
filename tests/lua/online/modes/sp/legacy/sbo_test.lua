-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/sbo.lua finds SBO's folder from SP's folder in both layouts: Mods\RoguelikeMode next to
-- Mods\StellarBladeOnline, and Mods\StellarBladeOnline\SurvivalProtocol inside it. installed() reads mods.txt in the
-- Mods folder in both. sbonet.lua gets a known SBO folder from it, as coopmenu.lua hands it over.
local DIR='mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/'
local SBO=dofile(DIR..'sbo.lua')
local SN=dofile(DIR..'sbonet.lua')

-- A file table: files[path]=text; io.read and io.exists look there only.
local function fake(files)
    return { read=function(p) return files[p] end, exists=function(p) return files[p]~=nil end,
        write=function(p,t) files[p]=t; return true end, remove=function(p) files[p]=nil end,
        rename=function(a,b) files[b]=files[a]; files[a]=nil end }
end

local MODS='C:\\G\\Mods'
local SBO_DIR=MODS..'\\StellarBladeOnline'
for _,case in ipairs({
    {MODS..'\\StellarBladeOnline\\SurvivalProtocol','inside'},
    {MODS..'\\StellarBladeOnline\\SurvivalProtocol\\','inside with a trailing backslash'},
    {MODS..'\\RoguelikeMode','sibling'},
}) do
    local dir,what=case[1],case[2]
    local files={[SBO_DIR..'\\StellarBladeOnline.dll']='x',[MODS..'\\mods.txt']='StellarBladeOnline : 1\r\n'}
    SBO.init({dir=dir,io=fake(files)})
    assert(SBO.sbo_dir()==SBO_DIR,what..': sbo_dir '..tostring(SBO.sbo_dir()))
    assert(SBO.installed()==true,what..': not installed with StellarBladeOnline : 1 in Mods\\mods.txt')
    files[MODS..'\\mods.txt']='\239\187\191StellarBladeOnline : 0\r\n'
    files[SBO_DIR..'\\enabled.txt']='x'
    assert(SBO.installed()==false,what..': installed with StellarBladeOnline : 0 in Mods\\mods.txt')
    files[MODS..'\\mods.txt']=nil
    assert(SBO.installed()==true,what..': not installed with enabled.txt and no mods.txt')
    -- coopmenu.lua: SN.new({ dir = modDir, sbo_dir = RL_SBO.sbo_dir(), log = log })
    local net=SN.new({dir=dir,sbo_dir=SBO.sbo_dir(),io=fake(files)})
    assert(net.why==nil,what..': sbonet: '..tostring(net.why))
end

-- Any other folder gives no SBO folder.
for _,dir in ipairs({MODS..'\\SurvivalProtocol',MODS..'\\Other\\SurvivalProtocol',MODS..'\\StellarBladeOnline'}) do
    SBO.init({dir=dir,io=fake({})})
    assert(SBO.sbo_dir()==nil,dir..': sbo_dir '..tostring(SBO.sbo_dir()))
    assert(SBO.installed()==false,dir..': installed')
end
-- sbonet.lua: with no partner linked the link file is read at most once in SN.IDLE_S seconds; once linked, at each tick.
do
    local t,reads=0,0
    local files={}
    local fs=fake(files)
    local read=fs.read
    fs.read=function(p) reads=reads+1 return read(p) end
    local net=SN.new({dir=MODS..'\\RoguelikeMode',sbo_dir=SBO_DIR,io=fs,clock=function() return t end})
    local r0=reads
    for _=1,4 do t=t+0.25 net.tick() end -- 1 s of coop.lua's 250 ms ticks with no link file: two opens a read
    local idle=reads-r0
    assert(idle>=2 and idle<=4,'link file opens in 1 s unlinked: '..idle)
    files[SBO_DIR..'\\'..SN.IN]='link=up role=host\n'
    t=t+SN.IDLE_S
    assert(net.tick().linked==true,'the link was not seen after SN.IDLE_S')
    r0=reads
    for _=1,4 do t=t+0.25 net.tick() end
    assert(reads-r0==4,'linked: link file opens in 4 ticks: '..(reads-r0))
end

-- (SBO Online) a request with online=1 arms the run with the SBO server's open, never progress.txt (unlocked); a
-- request without it reads unlocked as before. M.online reads the server's state SBO writes, nil without the file.
do
    local files={[SBO_DIR..'\\StellarBladeOnline.dll']='x',[MODS..'\\mods.txt']='StellarBladeOnline : 1\r\n'}
    SBO.init({dir=MODS..'\\StellarBladeOnline\\SurvivalProtocol',io=fake(files)})
    local REQ='version=1\nrun=sp-4\nsteamid=7656\nslot=0\ntier=2\nrole=%s\n'
    files[SBO_DIR..'\\sbo-sp-request.txt']=REQ:format('guest')..'online=1\nopen=0\n'
    local req=assert(SBO.request())
    assert(req.online==true and req.open==false)
    local a=assert(SBO.arm(req,nil,function() return true end))
    assert(a.open==false and a.online==true,'Online: open came from progress.txt')
    files[SBO_DIR..'\\sbo-sp-request.txt']=REQ:format('solo')..'online=1\nopen=1\n'
    a=assert(SBO.arm(assert(SBO.request()),nil,function() return false end))
    assert(a.open==true,'Online: a tier the server opened was refused by progress.txt')
    -- A Coop guest's request names the host's run too (party): main.lua's shared picks use it.
    assert(a.party==nil)
    files[SBO_DIR..'\\sbo-sp-request.txt']=REQ:format('guest')..'party=host-run-7\n'
    a=assert(SBO.arm(assert(SBO.request()),nil,function() return true end))
    assert(a.party=='host-run-7' and a.run~=a.party,'the host run id is lost')
    for _,bad in ipairs({'','a b',('x'):rep(41)}) do
        files[SBO_DIR..'\\sbo-sp-request.txt']=REQ:format('guest')..'party='..bad..'\n'
        local none,said=SBO.request()
        assert(none==nil and said=='missing or bad party',said)
    end
    files[SBO_DIR..'\\sbo-sp-request.txt']=REQ:format('solo')
    local r2,why,word=SBO.arm(assert(SBO.request()),nil,function() return false end)
    assert(r2==nil and word=='locked' and SBO.request().online==nil,'Coop: progress.txt no longer decides')
    assert(SBO.online()==nil)
    files[SBO_DIR..'\\sbo-sp-online.txt']='version=1\ntier=1|1|2|1|20\ntier=2|0|0|0|9\nowned=d1_c1\n'
    local on=assert(SBO.online())
    assert(on.tiers[1].open and on.tiers[1].clears==2 and on.tiers[2].best==9 and not on.tiers[2].open)
    assert(on.owned.d1_c1 and not on.owned.d1_c2)
end
print('online/modes/sp/legacy/sbo_test ok')
