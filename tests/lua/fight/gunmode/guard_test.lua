-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The sword beside the rifle, over fake.lua: a sword of any mesh name hidden by its socket while the rifle is out; the
-- sword shown and the rifle folded away while EVE guards or holds R1 with a face button, until the move ends; no shot and
-- no reload meanwhile; aiming keeps the rifle; a put-away press ends it. Triangle's skills (BetaSkill2, BurstSkill2)
-- keep their key, and Triangle with L1 or R1 held reloads nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Fake=dofile('tests/lua/fight/gunmode/fake.lua')
package.loaded['fight.gunmode.laser']=function() return function() end,function() end end
local GunMode=require('fight.gunmode.mode')
local IK=require('fight.gunmode.ik')
local clock=100
os.clock=function() return clock end
local function frames(gun,n) for _=1,n do clock=clock+1/60; gun.tick() end end
local TOP,L1,R1='Gamepad_FaceButton_Top','Gamepad_LeftShoulder','Gamepad_RightShoulder'

local function world()
    local w=Fake.new()
    for _,m in ipairs({{'BetaSkill2',TOP},{'BurstSkill2',TOP},{'AttackStrong',TOP},{'Guard',L1},{'Guard','E'}}) do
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
    local gun=GunMode.new({log=function(m) logs[#logs+1]=m end})
    clock=clock+1
    gun.toggle_now()
    frames(gun,90)
    assert(gun.state.on and not gun.state.morph,'the rifle is out: '..table.concat(logs,' | '))
    local rifle=w.rifles()[1]
    function rifle.K2_SetRelativeTransform(_,t) w.scale=t.Scale3D.X end
    function w.pawn.Mesh.GetAnimInstance()
        return {GetCurrentActiveMontage=function() return w.montage end,Montage_IsPlaying=function() return true end}
    end
    frames(gun,1)
    return w,gun,sword,other,logs
end
local function montage(text)
    return {IsValid=function() return true end,GetFName=function() return Fake.name(text) end}
end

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
    w.down[L1]=nil; w.montage=montage('P_Eve_Sword_Normal_Guard1_E')
    frames(gun,30)
    assert(sword.bOwnerNoSee==false and w.scale==0,"the guard's end plays with the sword")
    w.montage=nil
    frames(gun,40)
    assert(sword.bOwnerNoSee==true and w.scale==1 and IK.fade==1 and w.pawn.Mesh.pp.AimExactAlpha==1,'the rifle is back')
    assert(gun.state.stow==nil)
end

-- 3. A montage that never ends brings the rifle back all the same. The keyboard's guard key and R1 with a face button
--    swap too; R1 alone and a guard key while she aims do not.
do
    local w,gun,sword=world()
    w.down.E=true; frames(gun,20); assert(sword.bOwnerNoSee==false,'E guards')
    w.down.E=nil; w.montage=montage('Idle'); frames(gun,60*6)
    assert(sword.bOwnerNoSee==true and w.scale==1,'the wait has an end')
    w.montage=nil
    w.down[R1]=true; frames(gun,20); assert(sword.bOwnerNoSee==true,'R1 alone')
    w.down[TOP]=true; frames(gun,20); assert(sword.bOwnerNoSee==false,'a burst skill')
    w.down[R1],w.down[TOP]=nil,nil; frames(gun,40); assert(sword.bOwnerNoSee==true)
    w.down.Gamepad_LeftTrigger,w.down[L1]=true,true; w.pawn.bTPSMode=true
    frames(gun,20); assert(sword.bOwnerNoSee==true,'aiming keeps the rifle')
end

-- 4. Triangle: its skills keep the key, its attacks do not. A press reloads, with L1 or R1 held it does not (nor when
--    the shoulder goes up first).
do
    local w,gun=world()
    local keys=w.keys()
    assert(keys:find('BetaSkill2='..TOP,1,true) and keys:find('BurstSkill2='..TOP,1,true),keys)
    assert(keys:find('AttackStrong=None',1,true) and not keys:find('AttackStrong='..TOP,1,true),keys)
    local ammo=gun.state.ammo or gun.ammo
    local function presses(fn) local n=0; local real=ammo.manual; ammo.manual=function(...) n=n+1; return real(...) end
        fn(); ammo.manual=real; return n end
    for _,k in ipairs({L1,R1}) do
        assert(presses(function()
            w.down[k]=true; frames(gun,10); w.down[TOP]=true; frames(gun,10); w.down[k]=nil; frames(gun,60)
            w.down[TOP]=nil; frames(gun,10)
        end)==0,k..' with Triangle is a skill, no reload')
    end
    assert(presses(function() w.down[TOP]=true; frames(gun,5); w.down[TOP]=nil; frames(gun,5) end)==1,'Triangle reloads')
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
print('guard_test ok')
