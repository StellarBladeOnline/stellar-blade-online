-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The sword beside the rifle, over fake.lua: a sword of any mesh name hidden by its socket while the rifle is out; the
-- sword shown and the rifle folded away while EVE guards, drinks or holds R1 with a face button, until the move ends; no shot and
-- no reload meanwhile; aiming keeps the rifle; a put-away press ends it. Triangle's skills (BetaSkill2, BurstSkill2)
-- keep their key. Triangle with L1 or R1 held reloads nothing. AttackStrong keeps its keys too: her plain strong
-- attacks are refused through their rows, a takedown plays with the sword and its press reloads nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Fake=dofile('tests/lua/fight/gunmode/fake.lua')
package.loaded['fight.gunmode.laser']=function() return function() end,function() end end
local GunMode=require('fight.gunmode.mode')
local IK=require('fight.gunmode.ik')
local clock=100
os.clock=function() return clock end
local function frames(gun,n) for _=1,n do clock=clock+1/60; gun.tick() end end
local TOP,L1,R1='Gamepad_FaceButton_Top','Gamepad_LeftShoulder','Gamepad_RightShoulder'

-- What the native part says of the clips SB plays on her (native/src/fight/gunmode/clip.h's Stream): w.clip, given whole
-- once and then 1 until it changes. w nil: a DLL without the export.
local now_playing
local real_loadlib=package.loadlib
package.loadlib=function(path,name)
    if path~='X\\StellarBladeOnline.dll' then return real_loadlib(path,name) end
    assert(name=='sbo_gun_clip',name)
    local w=now_playing
    if not w then return nil,'not exported' end
    local last,rest
    return function(...)
        assert(select('#',...)==129)
        local n=1
        if rest then
            if rest~='' then n=1+rest:byte(); rest=rest:sub(2) else rest=nil end
        elseif w.clip~=last then last=w.clip; n=1+last:byte(); rest=last:sub(2) end
        return table.unpack({...},1,n)
    end
end

-- old: the native part has no clips to tell (an older DLL, or after its fault).
local function world(old)
    local w=Fake.new()
    w.clip='-'
    now_playing=not old and w or nil
    for _,m in ipairs({{'BetaSkill2',TOP},{'BurstSkill2',TOP},{'AttackStrong',TOP},{'Guard',L1},{'Guard','E'},
            {'BurstSkill4','Gamepad_FaceButton_Right'},{'BurstSkill4','F4'},{'BetaSkill1','One'}}) do
        w.mappings[#w.mappings+1]={ActionName=Fake.name(m[1]),Key={KeyName=Fake.name(m[2])}}
    end
    w.install()
    -- a sword whose mesh name says nothing (a pick of the Weapons tab), on the body's drawn-sword socket
    local function part(path,socket)
        local c=w.component(w.pawn)
        c.SkeletalMesh=w.find(Fake.BODY)
        c.SkeletalMesh=setmetatable({GetFullName=function() return 'SkeletalMesh '..path end},{__index=w.rifle})
        function c.GetAttachParent() return w.pawn.Mesh end
        function c.GetAttachSocketName() return Fake.name(socket) end
        return c
    end
    local sword,other=part('/Game/Test/Pick.Pick','weapon'),part('/Game/Test/Pouch.Pouch','Pouch')
    local logs={}
    local gun=GunMode.new({log=function(m) logs[#logs+1]=m end,folder='X',read_all=function() end})
    clock=clock+1
    gun.toggle_now()
    frames(gun,90)
    assert(gun.state.on and not gun.state.morph,'the rifle is out: '..table.concat(logs,' | '))
    local rifle=w.rifles()[1]
    function rifle.K2_SetRelativeTransform(_,t) w.scale=t.Scale3D.X end
    frames(gun,1)
    return w,gun,sword,other,logs
end
-- Her move as SB plays it: a skill runs and its clip sits in her animation slot. nil: it ended.
local function plays(w,clip) w.pawn.skill,w.clip=clip~=nil,clip or '-' end
local LINK,DODGE='P_Eve_Sword_Normal_LinkAttack1_Brute','Proto_Lockon_Sword_Just_Evade1_Forward_3'
local BURST,GUARD_END='P_Eve_Sword_Burst_SpinAttack1','Proto_Guard_End'

-- 1. The sword of any name is hidden by its socket; a part on another socket is not. Both as they were at the end.
do
    local w,gun,sword,other=world()
    assert(sword.bOwnerNoSee==true,'the sword is hidden beside the rifle')
    assert(other.bOwnerNoSee==false,'a part on another socket stays')
    gun.toggle_now(); frames(gun,60)
    assert(not gun.state.on and sword.bOwnerNoSee==false,'the sword is back')
end

-- 2. Guarding: the sword shown, the rifle and the layer's hold folded away; back once the key is up and the move ended.
do
    local w,gun,sword=world()
    assert(w.scale==1 and IK.fade==1)
    w.down[L1]=true
    frames(gun,30)
    assert(sword.bOwnerNoSee==false and w.scale==0 and IK.fade==0 and w.pawn.Mesh.pp.AimExactAlpha==0,'the sword guards')
    frames(gun,120)
    assert(sword.bOwnerNoSee==false and w.scale==0,'the hide pass leaves the sword while she guards')
    w.down[L1]=nil; plays(w,GUARD_END)
    frames(gun,30)
    assert(sword.bOwnerNoSee==false and w.scale==0,"the guard's end plays with the sword")
    plays(w)
    frames(gun,40)
    assert(sword.bOwnerNoSee==true and w.scale==1 and IK.fade==1 and w.pawn.Mesh.pp.AimExactAlpha==1,'the rifle is back')
    assert(gun.state.stow==nil)
end

-- 3. A guard's end that never ends brings the rifle back all the same. The keyboard's guard key and R1 with a face button
--    swap too; R1 alone and a guard key while she aims do not.
do
    local w,gun,sword=world()
    w.down.E=true; frames(gun,20); assert(sword.bOwnerNoSee==false,'E guards')
    w.down.E=nil; plays(w,GUARD_END); frames(gun,60*6)
    assert(sword.bOwnerNoSee==true and w.scale==1,'the wait has an end')
    plays(w)
    w.down[R1]=true; frames(gun,20); assert(sword.bOwnerNoSee==true,'R1 alone')
    w.down[TOP]=true; frames(gun,20); assert(sword.bOwnerNoSee==false,'a burst skill')
    w.down[R1],w.down[TOP]=nil,nil; frames(gun,40); assert(sword.bOwnerNoSee==true)
    w.down.Gamepad_LeftTrigger,w.down[L1]=true,true; w.pawn.bTPSMode=true
    frames(gun,20); assert(sword.bOwnerNoSee==true,'aiming keeps the rifle')
end

local function presses(gun,fn)
    local ammo=gun.ammo
    local n,real=0,ammo.manual
    ammo.manual=function(...) n=n+1; return real(...) end
    fn(); ammo.manual=real
    return n
end

-- 4. Triangle: its skills and AttackStrong keep the key, other actions do not. A press reloads, with L1 or R1 held it
--    does not (nor when the shoulder goes up first).
do
    local w,gun=world()
    local keys=w.keys()
    assert(keys:find('BetaSkill2='..TOP,1,true) and keys:find('BurstSkill2='..TOP,1,true),keys)
    assert(keys:find('AttackStrong='..TOP,1,true) and keys:find('AttackStrong=RightMouseButton',1,true),keys)
    assert(not keys:find('AttackStrong=None',1,true) and keys:find('UI_FaceButton_Top=None',1,true),
        keys)
    for _,k in ipairs({L1,R1}) do
        assert(presses(gun,function()
            w.down[k]=true; frames(gun,10); w.down[TOP]=true; frames(gun,10); w.down[k]=nil; frames(gun,60)
            w.down[TOP]=nil; frames(gun,10)
        end)==0,k..' with Triangle is a skill, no reload')
    end
    assert(presses(gun,function() w.down[TOP]=true; frames(gun,5); w.down[TOP]=nil; frames(gun,20) end)==1,
        'Triangle reloads')
    w.pawn.bTPSMode=true; frames(gun,5)
    assert(presses(gun,function() w.down[TOP]=true; frames(gun,1) end)==1,'while she aims it reloads at once')
end

-- 5. The gun mode key while she guards puts the rifle away at once, all as it was. A new controller too.
do
    local w,gun,sword=world()
    w.down[L1]=true; frames(gun,20)
    gun.toggle_now(); frames(gun,1)
    assert(not gun.state.on and gun.state.stow==nil and sword.bOwnerNoSee==false and IK.fade==1)
    w,gun,sword=world()
    w.down[L1]=true; frames(gun,20)
    gun.new_controller(w.pc); frames(gun,300) -- (the reset waits 4 s)
    assert(gun.state.stow==nil and IK.fade==1)
end
-- 6. The rows behind AttackStrong: every plain strong attack refused while its key is bound, the takedowns as shipped.
--    All back in a pause, with EVE down, with the rifle away, at a new controller and at sbo off.
do
    local w,gun,_,_,logs=world()
    local sk,block=w.tables.SkillTable,w.tables.SkillCommandTable.P_Eve_BlockSword_Normal_StrongAttack1_1
    local function alias(n) return sk[n].AcquisitionSkillAlias:ToString() end
    local function held(want,why)
        for _,n in ipairs({'P_Eve_Sword_Normal_StrongAttack1_1','P_Eve_Sword_Normal_DashAttack1_1',
                'P_Eve_Sword_Normal_DashAttack9_1','P_Eve_Tachy_Normal_StrongAttack1_1',
                'P_Eve_Sword_JustEvade_DashAttack1_1'}) do
            assert((alias(n):find('^SBO_GunMode')~=nil)==want,why..': '..n..' '..alias(n))
        end
        assert((block.SkillAlias:ToString()=='P_Eve_Sword_Normal_StrongAttack1_1')==want,why..': block sword')
        assert(alias('P_Eve_Sword_Normal_BackStab1_1')=='BackStab1' and alias('P_Eve_Sword_Normal_LinkAttack1_1')=='None'
            and alias('P_Eve_Sword_Normal_DashAttack2_1')=='DashAttack2'
            and alias('P_Eve_BlockSword_Normal_Attack1_1')=='None',why..': the takedowns and the block attack stay')
    end
    held(true,'rifle out')
    w.paused=true; frames(gun,2); held(false,'paused')
    w.paused=false; frames(gun,2); held(true,'after the pause')
    gun.toggle_now(); frames(gun,60); held(false,'rifle away')
    gun.tick(); clock=clock+4; frames(gun,2)
    assert(#w.changed()==0,table.concat(w.changed(),'; '))
    w,gun=world(); sk,block=w.tables.SkillTable,w.tables.SkillCommandTable.P_Eve_BlockSword_Normal_StrongAttack1_1
    gun.new_controller(w.pc); held(false,'a new controller')
    w,gun=world(); sk,block=w.tables.SkillTable,w.tables.SkillCommandTable.P_Eve_BlockSword_Normal_StrongAttack1_1
    gun.stop(); held(false,'sbo off')
    assert(#w.changed()==0,table.concat(w.changed(),'; '))
end
-- 6b. A Lua reload (Ctrl+R) with the rifle out: the old state is gone with no unload, its locks stay in the rows. The
--     new state's rifle takes each shipped value back from its lock, so the rifle away gives the rows as shipped. The
--     block row's redirect holds no shipped value: it stays until a restart, with one line.
do
    local w=world()
    local sk=w.tables.SkillTable
    local function alias(n) return sk[n].AcquisitionSkillAlias:ToString() end
    assert(alias('P_Eve_Sword_Normal_DashAttack1_1')=='SBO_GunMode:DashAttack1'
        and alias('P_Eve_Sword_Normal_StrongAttack1_1')=='SBO_GunMode')
    local logs={}
    local gun=GunMode.new({log=function(m) logs[#logs+1]=m end,folder='X',read_all=function() end})
    clock=clock+1
    gun.toggle_now(); frames(gun,90)
    assert(gun.state.on,'the rifle is out again')
    assert(alias('P_Eve_Sword_Normal_DashAttack1_1')=='SBO_GunMode:DashAttack1','locked once, not twice')
    gun.toggle_now(); frames(gun,60)
    for n,v in pairs({P_Eve_Sword_Normal_StrongAttack1_1='None',P_Eve_Sword_Normal_DashAttack1_1='DashAttack1',
            P_Eve_Sword_Normal_DashAttack9_1='Test_Dash',P_Eve_Tachy_Normal_StrongAttack1_1='Test_Tachy'}) do
        assert(alias(n)==v,'as shipped after the reload: '..n..' '..alias(n))
    end
    assert(sk.P_Eve_GunNikke_ShootSlug1_1.AcquisitionSkillAlias:ToString()=='None','the shot as shipped')
    local said=0
    for _,m in ipairs(logs) do if m:find('from before a Lua reload',1,true) then said=said+1 end end
    assert(said==1,'one line for the block row: '..table.concat(logs,' | '))
end

-- 7. The rows refuse the change: AttackStrong is masked, nothing stays written, Triangle reloads at once.
do
    local real=Fake.new
    Fake.new=function()
        local w=real()
        w.tables.SkillTable.P_Eve_Sword_Normal_DashAttack1_1=setmetatable({},{
            __index={AcquisitionSkillAlias=Fake.name('DashAttack1')},__newindex=function() error('refused') end})
        return w
    end
    local w,gun=world()
    Fake.new=real
    assert(gun.state.on and not w.keys():find('AttackStrong='..TOP,1,true),w.keys())
    assert(w.tables.SkillTable.P_Eve_Sword_Normal_StrongAttack1_1.AcquisitionSkillAlias:ToString()=='None')
    assert(presses(gun,function() w.down[TOP]=true; frames(gun,1) end)==1)
end

-- 8. A takedown (Triangle or RMB): the sword until it ends, longer than stow_max and with the aim key held; no reload.
--    A dodge, the rifle's shot and the game's aim are no takedown. The same without her clips, by IsRunningSkill alone.
for _,old in ipairs({false,true}) do
    for _,k in ipairs({TOP,'RightMouseButton'}) do
        local w,gun,sword=world(old)
        assert(presses(gun,function()
            w.down[k]=true; frames(gun,4); plays(w,LINK); frames(gun,60*5)
            assert(sword.bOwnerNoSee==false and w.scale==0,k..': the sword plays the takedown')
            w.down[k]=nil; frames(gun,5); w.down[TOP]=true; frames(gun,5); w.down[TOP]=nil
            plays(w); frames(gun,40)
        end)==0,k..': no reload')
        assert(sword.bOwnerNoSee==true and w.scale==1 and gun.state.strong==nil,k..': the rifle is back')
    end
    local w,gun,sword=world(old)
    plays(w,DODGE); frames(gun,10)
    assert(presses(gun,function() w.down[TOP]=true; frames(gun,40) end)==1 and sword.bOwnerNoSee==true,'a dodge')
    w,gun,sword=world(old)
    w.down.LeftMouseButton=true; frames(gun,10)
    w.down[TOP]=true; frames(gun,2); w.pawn.skill=true; frames(gun,30)
    assert(sword.bOwnerNoSee==true,"the rifle's own shot")
    w,gun,sword=world(old)
    w.down.RightMouseButton=true; frames(gun,2); w.pawn.bTPSMode=true; frames(gun,2); w.pawn.skill=true
    frames(gun,30); assert(sword.bOwnerNoSee==true,'RMB aims')
    w,gun,sword=world(old)
    w.down[TOP]=true; frames(gun,3); plays(w,LINK); frames(gun,10); gun.toggle_now(); frames(gun,1)
    assert(not gun.state.on and gun.state.strong==nil and sword.bOwnerNoSee==false,'put away in a takedown')
end

-- 9. A takedown out of a running skill, which SB ends and replaces in one go: IsRunningSkill never reads false, only her
--    clip changes. From a dodge, from a guard that was let go or is still held (longer than stow_max) and from the
--    takedown before it. At any time after the press, and with no press gun mode saw.
do
    local function runs(gun,sword,w,why)
        for _=1,8 do
            frames(gun,60)
            assert(sword.bOwnerNoSee==false and w.scale==0,why..': the sword plays the takedown')
        end
        plays(w); frames(gun,40)
        assert(sword.bOwnerNoSee==true and w.scale==1 and gun.state.strong==nil,why..': the rifle is back')
    end
    for _,late in ipairs({3,20,60}) do
        local w,gun,sword=world()
        plays(w,DODGE); frames(gun,10)
        w.down[TOP]=true; frames(gun,3); w.down[TOP]=nil; frames(gun,late); plays(w,LINK); frames(gun,10)
        runs(gun,sword,w,'a dodge, '..late..' frames late')
    end
    local w,gun,sword=world()
    plays(w,DODGE); frames(gun,10); plays(w,LINK); frames(gun,10); runs(gun,sword,w,'no press seen')
    w,gun,sword=world()
    assert(presses(gun,function()
        w.down[L1]=true; plays(w,'Proto_Guard_Parry'); frames(gun,20)
        w.down[TOP]=true; frames(gun,3); w.down[TOP]=nil; plays(w,LINK); frames(gun,20); w.down[L1]=nil
        runs(gun,sword,w,'a guard still held')
    end)==0,'a guard still held: no reload')
    w,gun,sword=world()
    assert(presses(gun,function()
        w.down[L1]=true; plays(w,'Proto_Guard_Fast'); frames(gun,20); w.down[L1]=nil; frames(gun,10)
        w.down[TOP]=true; frames(gun,3); w.down[TOP]=nil; plays(w,LINK); frames(gun,10)
        runs(gun,sword,w,'a guard')
        w.down[TOP]=true; frames(gun,3); w.down[TOP]=nil; plays(w,LINK); frames(gun,60)
        plays(w); frames(gun,3)
        assert(gun.state.stow~=nil,'the rifle still unfolds')
        w.down[TOP]=true; frames(gun,3); w.down[TOP]=nil; plays(w,LINK); frames(gun,10)
        runs(gun,sword,w,'a takedown before it')
    end)==0,'a guard: no reload')
    -- A press while the rifle unfolds after a guard, with no takedown: still no reload.
    w,gun,sword=world()
    assert(presses(gun,function()
        w.down[L1]=true; frames(gun,20); w.down[L1]=nil; frames(gun,10); assert(gun.state.stow)
        w.down[TOP]=true; frames(gun,40)
    end)==0 and gun.state.stow==nil,'the rifle unfolds')
    -- The trigger let go just before the press: the skill of the last round is no takedown, Triangle reloads.
    for _,old in ipairs({false,true}) do
        w,gun,sword=world(old)
        frames(gun,10)
        assert(presses(gun,function()
            gun.state.kick_at=clock; w.pawn.skill=true
            w.down[TOP]=true; frames(gun,5); assert(sword.bOwnerNoSee==true)
            w.pawn.skill=false; frames(gun,30)
        end)==1 and sword.bOwnerNoSee==true,'the last round')
    end
    -- A clip SB holds at its end after the skill is over, and one that never ends with the skill: the rifle comes back.
    w,gun,sword=world()
    plays(w,LINK); frames(gun,60); w.pawn.skill=false; frames(gun,40)
    assert(sword.bOwnerNoSee==true and w.scale==1,'a held clip')
    -- Fired meanwhile: each round is a skill of its own, the held clip no new move.
    for _,aims in ipairs({false,true}) do
        w,gun,sword=world()
        plays(w,LINK); frames(gun,60); w.pawn.skill=false; frames(gun,40)
        if aims then w.pawn.bTPSMode=true; w.down.Gamepad_LeftTrigger=true; frames(gun,10) end
        w.down[aims and 'Gamepad_RightTrigger' or 'LeftMouseButton']=true
        for i=1,300 do
            frames(gun,1); w.pawn.skill=i%12<6
            assert(sword.bOwnerNoSee==true and w.scale==1,'a round over a held clip')
        end
    end
    w,gun,sword=world()
    plays(w,LINK); frames(gun,60*19); assert(sword.bOwnerNoSee==false)
    frames(gun,60*3); assert(sword.bOwnerNoSee==true and w.scale==1,'strong_max')
    plays(w); frames(gun,3); plays(w,LINK); frames(gun,20); assert(sword.bOwnerNoSee==false,'played again: a move again')
    plays(w,LINK..'_2'); frames(gun,20); assert(sword.bOwnerNoSee==false,'the next clip is a move again')
end

-- 10. A pause counts toward neither strong_max nor stow_max.
do
    local w,gun,sword=world()
    w.down[TOP]=true; frames(gun,3); w.down[TOP]=nil; plays(w,LINK); frames(gun,30)
    w.paused=true; frames(gun,60*25); w.paused=false; frames(gun,30)
    assert(sword.bOwnerNoSee==false and w.scale==0,'the takedown goes on after the pause')
    w,gun,sword=world()
    w.down[L1]=true; frames(gun,20); w.down[L1]=nil; plays(w,GUARD_END); frames(gun,10)
    w.paused=true; frames(gun,60*5); w.paused=false; frames(gun,30)
    assert(sword.bOwnerNoSee==false and w.scale==0,"the guard's end goes on after the pause")
    frames(gun,60); w.paused=true; frames(gun,2); w.paused=false; frames(gun,100)
    assert(sword.bOwnerNoSee==true and w.scale==1,'the time between two pauses counts')
end
-- 11. A potion: SB plays it as a blend space override. The sword state until it ends, the aim key or not;
--     no shot meanwhile. The rifle back once it ends.
do
    local w,gun,sword=world()
    w.pawn.drinks=true; frames(gun,20)
    assert(sword.bOwnerNoSee==false and w.scale==0 and IK.fade==0 and w.pawn.Mesh.pp.AimExactAlpha==0,'she drinks')
    w.down.Gamepad_LeftTrigger=true; frames(gun,20)
    assert(sword.bOwnerNoSee==false and w.scale==0,'the aim key waits for the drink')
    w.down.LeftMouseButton=true; local left=gun.ammo.left; frames(gun,20)
    assert(gun.ammo.left==left,'no shot while she drinks')
    w.down.Gamepad_LeftTrigger,w.down.LeftMouseButton=nil,nil
    w.pawn.drinks=false; frames(gun,40)
    assert(sword.bOwnerNoSee==true and w.scale==1 and IK.fade==1 and w.pawn.Mesh.pp.AimExactAlpha==1,'the rifle is back')
    assert(gun.state.stow==nil)
end
-- 12. A burst or beta skill, with and without her clips: the sword until the skill ends, longer than stow_max
--     (P_Eve_Sword_Burst_MassiveAttack1_1 plays 5.43 s of steps in SkillActiveStepTable), with the aim key held too (the game's aim off, as after a jump
--     or a dodge), on the pad and on the keyboard's own skill keys. It can start late while the keys are held. Keys
--     with no skill behind them keep the rifle in the aim.
do
    local R='Gamepad_FaceButton_Right'
    for i=0,7 do
        local c,old=({{R1,R},{L1,R},{'F4'},{'One'}})[i%4+1],i>3
        for _,aim in ipairs({false,true}) do
            local w,gun,sword=world(old)
            local why=table.concat(c,' + ')..(aim and ', aiming' or '')
            if aim then
                w.down.Gamepad_LeftTrigger,w.pawn.bTPSMode=true,true; frames(gun,10)
                w.pawn.bTPSMode=false; frames(gun,2)
            end
            for _,k in ipairs(c) do w.down[k]=true end
            frames(gun,30)
            if aim then assert(sword.bOwnerNoSee==true,why..': no skill, the rifle stays') end
            plays(w,BURST); frames(gun,5)
            for _,k in ipairs(c) do w.down[k]=nil end
            for _=1,11 do
                frames(gun,30)
                assert(sword.bOwnerNoSee==false and w.scale==0,why..': the sword plays the skill')
            end
            plays(w); frames(gun,40)
            assert(sword.bOwnerNoSee==true and w.scale==1 and gun.state.strong==nil,why..': the rifle is back')
        end
    end
end
-- 13. Those keys while she fires: the rifle's own shots are no skill of hers (no burst energy, SB refuses it), her
--     burst clip is one.
do
    local w,gun,sword=world()
    w.down.Gamepad_LeftTrigger,w.down.Gamepad_RightTrigger,w.pawn.bTPSMode=true,true,true; frames(gun,10)
    w.pawn.bTPSMode=false; frames(gun,2)
    w.down[R1],w.down.Gamepad_FaceButton_Right=true,true
    for i=1,60 do w.pawn.skill=i%5>0; frames(gun,1); assert(sword.bOwnerNoSee==true,'the rifle fires on') end
    plays(w,BURST); frames(gun,30)
    assert(sword.bOwnerNoSee==false and w.scale==0,'the burst plays with the sword')
end
-- 14. In the game's aim L1 or R1 with Circle is a dodge: its stance has no beta or burst command. The rifle stays
--     through the dodge, which drops the aim, also when the press lands on the frame a shot drops it. The next press
--     out of the aim counts again.
do
    local R='Gamepad_FaceButton_Right'
    for i=0,3 do
        local k,old=({L1,R1})[i%2+1],i>1
        for _,drop in ipairs({false,true}) do
            local w,gun,sword=world(old)
            w.down.Gamepad_LeftTrigger,w.pawn.bTPSMode=true,true; frames(gun,10)
            w.down[k]=true; frames(gun,5)
            w.pawn.bTPSMode=not drop; w.down[R]=true; frames(gun,1)
            w.pawn.bTPSMode=true; frames(gun,2)
            plays(w,DODGE); frames(gun,2)
            w.pawn.bTPSMode=false
            for _=1,100 do frames(gun,1); assert(sword.bOwnerNoSee==true,k..': a dodge out of the aim keeps the rifle') end
            w.down[R]=nil; plays(w); frames(gun,10)
            w.down[R]=true; frames(gun,2); plays(w,BURST); frames(gun,20)
            assert(sword.bOwnerNoSee==false,k..': the next press is a skill')
        end
    end
end
-- 15. A short tap in a dodge: SB keeps the command. Its skill takes the dodge's place later, here up to 30 frames
--     after the keys are up. The sword for all of it. config.lua's skill_wait is no bound on how long SB keeps a
--     command.
do
    for _,c in ipairs({{R1,'Gamepad_FaceButton_Right'},{'F4'}}) do
        for _,late in ipairs({3,18,24,30}) do
            local w,gun,sword=world()
            plays(w,DODGE); frames(gun,10)
            for _,k in ipairs(c) do w.down[k]=true end
            frames(gun,5)
            for _,k in ipairs(c) do w.down[k]=nil end
            frames(gun,late); plays(w,BURST); frames(gun,20)
            for _=1,300 do frames(gun,1); assert(sword.bOwnerNoSee==false,table.concat(c,' + ')..', '..late..' frames late') end
            plays(w); frames(gun,40)
            assert(sword.bOwnerNoSee==true and gun.state.strong==nil,'the rifle is back')
        end
    end
end
-- 16. A skill key tapped while the rifle arrives: the sword once the arrival is over.
do
    local w,gun,sword=world()
    gun.toggle_now(); frames(gun,60); assert(not gun.state.on)
    gun.toggle_now(); frames(gun,3); assert(gun.state.morph)
    w.down.F4=true; frames(gun,5); w.down.F4=nil; plays(w,BURST); frames(gun,60)
    assert(not gun.state.morph and sword.bOwnerNoSee==false,'the sword plays the skill')
end
-- 17. The follow-ups of a perfect dodge or parry. Their rows stay as shipped with the rifle out. Square held plays the
--     light one, Triangle held the strong one, 0.25 s after the press: the sword for both and no reload. A tap after a
--     dodge reloads. With the key down before the dodge (RMB held to aim) the strong one is refused until the key is up.
do
    local FOLLOW='P_Eve_Sword_JustEvade_StrongAttack1_1'
    local function row(w) return w.tables.SkillTable[FOLLOW].AcquisitionSkillAlias:ToString() end
    for _,c in ipairs({{DODGE,'P_Eve_Sword_JustEvade_'},{'Proto_Guard_Parry','P_Eve_Sword_JustParry_'}}) do
        for _,k in ipairs({{'Gamepad_FaceButton_Left','LightAttack1'},{TOP,'StrongAttack1'},{'RightMouseButton','StrongAttack1'}}) do
            local w,gun,sword=world()
            local why=c[2]..k[2]..' by '..k[1]
            assert(presses(gun,function()
                plays(w,c[1]); frames(gun,10); w.down[k[1]]=true; frames(gun,17)
                assert(row(w)=='JustEvadeStrongAttack1',why..': '..row(w))
                plays(w,c[2]..k[2]); frames(gun,90)
                assert(sword.bOwnerNoSee==false and w.scale==0,why..': the sword plays it')
                w.down[k[1]]=nil; frames(gun,5); plays(w); frames(gun,40)
                assert(sword.bOwnerNoSee==true and w.scale==1,why..': the rifle is back')
            end)==0,why..': no reload')
        end
    end
    local w,gun,sword=world()
    plays(w,DODGE); frames(gun,10)
    assert(presses(gun,function() w.down[TOP]=true; frames(gun,5); w.down[TOP]=nil; frames(gun,30) end)==1,'a tap reloads')
    w,gun,sword=world()
    plays(w,DODGE); frames(gun,10)
    assert(presses(gun,function() w.down[TOP]=true; frames(gun,40) end)==1,'a hold with no follow-up reloads')
    w,gun,sword=world()
    w.down.RightMouseButton=true; frames(gun,10); assert(row(w)=='JustEvadeStrongAttack1')
    plays(w,DODGE); frames(gun,10); assert(row(w)=='SBO_GunMode:JustEvadeStrongAttack1','aimed through the dodge')
    w.paused=true; frames(gun,2); assert(row(w)=='JustEvadeStrongAttack1','paused')
    w.paused=false; frames(gun,2); assert(row(w)=='SBO_GunMode:JustEvadeStrongAttack1','after the pause')
    w.down.RightMouseButton=nil; frames(gun,2); assert(row(w)=='JustEvadeStrongAttack1','the key is up')
    w.down.RightMouseButton=true; plays(w); frames(gun,2); plays(w,DODGE); frames(gun,2); assert(row(w)=='SBO_GunMode:JustEvadeStrongAttack1')
    gun.toggle_now(); frames(gun,60); assert(row(w)=='JustEvadeStrongAttack1','rifle away')
    -- Without her clips no clip tells a dodge. The strong follow-ups stay refused with the plain strong attacks.
    w,gun,sword=world(true)
    assert(row(w)=='SBO_GunMode:JustEvadeStrongAttack1','refused without her clips: '..row(w))
    w.paused=true; frames(gun,2); assert(row(w)=='JustEvadeStrongAttack1','paused without her clips')
    w.paused=false; frames(gun,2); assert(row(w)=='SBO_GunMode:JustEvadeStrongAttack1','after the pause without her clips')
    gun.toggle_now(); frames(gun,60); assert(row(w)=='JustEvadeStrongAttack1','rifle away without her clips')
end
-- 18. Without her clips a press counts a skill of the frame before it, whenever that skill started: a dodge is no
--     takedown and the press reloads. A takedown that starts on the frame of the press is one.
for n=1,12 do
    local w,gun,sword=world(true)
    frames(gun,n); plays(w,DODGE); frames(gun,1)
    assert(presses(gun,function()
        w.down[TOP]=true
        for _=1,40 do frames(gun,1); assert(sword.bOwnerNoSee==true,'a dodge one frame before the press, '..n) end
    end)==1,'the press reloads')
    w,gun,sword=world(true)
    frames(gun,n)
    assert(presses(gun,function()
        w.down[TOP]=true; plays(w,LINK); frames(gun,20)
        assert(sword.bOwnerNoSee==false,'a takedown on the frame of the press, '..n)
    end)==0,'no reload')
end
print('guard_test ok')
