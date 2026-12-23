-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/ui/title/motion.lua: where each part of the title is t s after it came, no engine call. The music
-- beats twice a second. STELLAR slams in letter by letter, BLADE on the second beat. ONLINE comes out of other signs
-- on the third. At 2.0 a slash parts the line along its slant. At 2.5 it is whole again. From 3.6 on the letters fly
-- at the camera. The same t gives the same picture.
-- back(t) is its return on the black after the crash. It puts itself together: a thin line of light, then letter after
-- letter flickers in out of its place, faint and torn, and finds it, until BUILT, a beat of the music, when all
-- is whole. It stands with a twitch on two later beats. From AWAY on each letter flickers, shimmers and goes at its own
-- time, out of SIGNS for ONLINE.
-- From 0.75 to 3.6 the line is two pictures, over and under the slant, each three times: red, blue and white. Else it
-- is its letters. The pictures are tools/arrival_title.ps1's, and so are the numbers of LETTERS, W and H.
local Motion={LAST=4.05, -- s: how long the title shows.
    BACK=12.4, -- s: how long its return shows.
    BUILT=5.23, -- s of the return: it is whole.
    AWAY=9.23, -- s of the return: it starts to go.
    PICTURES={'S','T','E','L','A','R','B','D','upper','lower'}} -- The files beside each other, in the order they load.
local W,H=2574,323 -- The line's picture.
-- A letter, the width of its picture and its centre in the line, 12 px left of its place there, as in the film.
local LETTERS={{'S',208,92.0},{'T',205,300.4},{'E',188,498.4},{'L',185,686.4},{'L',185,873.4},{'A',242,1088.7},
    {'R',213,1318.1},{'B',202,1637.3},{'L',185,1832.6},{'A',242,2048.0},{'D',202,2271.6},{'E',188,2467.8}}
local STELLAR=7 -- Its letters, the first of LETTERS.
local ONLINE={90,94,73,42,94,78} -- The widths of its signs.
local SIGNS='SBLADERXON0174#/<>=+' -- What they are before they are right, and in a glitch.
local LINE_Y,ONLINE_Y=985,1275 -- The middle of each line on a screen of 3840 by 2160.
local SLANT=-math.deg(math.atan(0.46*H,W)) -- The cut through the two pictures.
local WHITE,GOLD={R=1,G=1,B=1},{R=0.73,G=0.49,B=0.16}
local SIDES={{-1,{R=1,G=0.02,B=0.12}},{1,{R=0,G=0.85,B=1}},{0,WHITE}} -- The line's three: left, right, on its place.
local BARS={{WHITE,0.85},{{R=1,G=0.02,B=0.15},0.7},{{R=0,G=0.9,B=1},0.7}} -- A glitch bar: its colour and opacity.
Motion.ONLINE={R=0.95,G=0.7,B=0.3}
local SIGN_X,HALF={},0 -- The centre of each of ONLINE's signs from the middle, and half its width.
do
    local x=0
    for i,w in ipairs(ONLINE) do
        w=w*1.083
        SIGN_X[i]=x+w/2
        x=x+w+(i<#ONLINE and 105 or 0)
    end
    HALF=x/2
    for i in ipairs(ONLINE) do SIGN_X[i]=SIGN_X[i]-HALF end
end
local function rnd(a,b,c)
    local v=math.sin(a*127.1+b*311.7+(c or 0)*74.7)*43758.5453
    return v-math.floor(v)
end
local function out(p) return 1-(1-math.max(0,math.min(1,p)))^4 end
-- A part's middle, size, opacity and turn.
local function put(r,x,y,w,h,a,turn) r.x,r.y,r.w,r.h,r.a,r.turn=x-w/2,y-h/2,w,h,a,turn or 0 end
-- The parts, all unseen. back: the images under ONLINE. online: its six signs. front: the images over it. An image:
-- picture its file or nil for flat colour, colour, x and y its top left corner, w, h, a its opacity, turn in degrees.
-- A sign: sign, x and y its middle, a.
function Motion.parts()
    local p={back={},online={},front={}}
    local function image(list,picture,colour)
        list[#list+1]={picture=picture,colour=colour,x=0,y=0,w=10,h=10,a=0,turn=0}
    end
    for _,side in ipairs(SIDES) do
        image(p.back,'upper',side[2])
        image(p.back,'lower',side[2])
    end
    for _,l in ipairs(LETTERS) do image(p.back,l[1],WHITE) end
    for i in ipairs(ONLINE) do p.online[i]={sign='',x=0,y=0,a=0} end
    for _=1,8 do image(p.front,nil,WHITE) end
    for _=1,2 do image(p.front,nil,GOLD) end
    image(p.front,nil,WHITE)
    image(p.front,nil,{R=0.3,G=0.8,B=1})
    return p
end
-- The parts t s after the title came, 0 to LAST. p: parts() to write them to, made if nil.
function Motion.at(t,p)
    p=p or Motion.parts()
    local beat,frame=math.floor(t*2),math.floor(t*30)
    local since=t-beat/2
    local hit=beat<=1 and math.exp(-since*7) or beat==4 and math.exp(-since*6)
        or beat%2==0 and math.exp(-since*16)*0.7 or 0
    local glitch=(beat==3 or beat==5 or beat==6) and since<0.12
    local bye=math.max(0,(t-3.6)/0.42)
    local far=bye*bye
    local dx,dy=(rnd(frame,1)-0.5)*60*hit,(rnd(frame,2)-0.5)*40*hit
    local grow=1+0.02*t
    local whole=t>=0.75 and bye==0
    -- The two halves: apart along the cut from 2.0 to 2.5. The colours go apart with a hit, a glitch and the slash.
    local apart=t>=2 and t<2.5 and 1-math.max(0,(t-2.38)/0.12)^2 or 0
    local slide=apart*(0.35+0.65*out((t-2)/0.3))
    local fringe=math.max(hit*55,glitch and 46 or 0,slide*16)+4
    for s,side in ipairs(SIDES) do
        local a=not whole and 0 or side[1]==0 and 1 or (hit>0.05 or glitch or apart>0) and 0.8 or 0.35
        for n=1,2 do
            local to=n==1 and 1 or -1
            put(p.back[s*2-2+n],1920+dx+side[1]*fringe+to*slide*95+(glitch and (rnd(n,frame,4)-0.5)*120 or 0),
                LINE_Y+dy-to*slide*26+side[1]*fringe*0.1,W*grow,H*grow,a)
        end
    end
    for i,l in ipairs(LETTERS) do
        local r,from=p.back[#SIDES*2+i],l[3]-W/2
        local since_start=(t-(i<=STELLAR and (i-1)*0.03 or 0.5+(i-STELLAR-1)*0.03))/0.2
        if whole then r.a=0
        elseif bye>0 then
            local size=grow+far*(5+4*rnd(i,3))
            put(r,1920+from*(grow+far*5),1080+(LINE_Y-1080)*(1+far*4)+(rnd(i,8)-0.5)*900*far,l[2]*size,H*size,
                math.max(0,1-bye),(rnd(i,5)-0.5)*70*far)
        else
            local size=(1+(1-out(since_start))*6)*grow
            put(r,1920+from*grow+dx,LINE_Y+dy,l[2]*size,H*size,math.max(0,math.min(1,since_start*2.5)))
        end
    end
    for i,r in ipairs(p.online) do
        local start=1+(i-1)*0.05
        r.sign=('ONLINE'):sub(i,i)
        if t<start+0.45 or glitch and rnd(i,frame)<0.3 then
            local sign=math.floor(rnd(i,frame,3)*#SIGNS)+1
            r.sign=SIGNS:sub(sign,sign)
        end
        r.x,r.y=1920+SIGN_X[i]*(grow+0.04*t+far*4)+dx,ONLINE_Y+dy+far*500
        r.a=t>=start and math.max(0,1-bye*1.6) or 0
    end
    for i=1,8 do -- Bars over a hit and a glitch.
        local r,look=p.front[i],BARS[1+(i+frame)%3]
        local on=(glitch or hit>0.4) and bye==0 and rnd(i,frame,7)<0.75
        local w,h=200+rnd(i,frame,8)*1900,3+rnd(i,frame,9)*26
        r.colour=look[1]
        put(r,rnd(i,frame,10)*3840,LINE_Y-230+rnd(i,frame,11)*560+h/2,w,h,on and look[2] or 0)
    end
    -- A line on each side of ONLINE.
    local long=700*out((t-1.05)/0.5)*(1-math.min(1,bye*2))
    local edge=HALF*(grow+0.04*t)+60+long/2
    put(p.front[9],1920-edge,ONLINE_Y+0.5,long,5,long>0 and 1 or 0)
    put(p.front[10],1920+edge,ONLINE_Y+0.5,long,5,long>0 and 1 or 0)
    -- The slash: from left to right over 0.09 s, then it goes out.
    local run=(t-1.94)/0.09
    local a=run<0 and 0 or run<1 and 1 or math.exp(-(t-2.03)*9)
    if a<0.02 then a=0 end
    local across,thick=4600*math.max(0,math.min(1,run)),run<1 and 14 or 14*a+1
    put(p.front[11],across/2-380,LINE_Y,across,thick,a,SLANT)
    put(p.front[12],across/2-380,LINE_Y,across,thick*7,a*0.35,SLANT)
    return p
end
-- The parts t s after the title's return came, 0 to BACK. p as in at().
function Motion.back(t,p)
    p=p or Motion.parts()
    for _,list in ipairs({p.back,p.online,p.front}) do for _,r in ipairs(list) do r.a=0 end end
    local frame=math.floor(t*30)
    local go=math.max(0,math.min(1,(t-Motion.AWAY)/(Motion.BACK-Motion.AWAY)))
    -- Whole from BUILT on: a hit, then a twitch 2 and 4 s later (the last one begins the end).
    local since=t-Motion.BUILT
    local whole=since>=0 and go==0
    local pulse=whole and math.exp(-since*5) or 0
    local glitch=whole and (since<0.1 or since>=2 and since<2.12) or go>0 and rnd(frame,22)<0.55-go*0.25
    local grow=1.04+0.006*t
    local fringe=math.max(pulse*70,glitch and 14+rnd(frame,23)*46 or 5)
    local dx=glitch and (rnd(frame,24)-0.5)*50 or 0
    -- How far a part is that comes at its own time (key 0 to 1), 0 to 1, and its opacity: it shows and fails a few times
    -- a second, each part at its own ones, and more surely the nearer it is.
    local function come(key,i)
        if since>=0 then return 1,0 end
        local start=0.5+key*0.6*Motion.BUILT
        local own=(t-start)/(Motion.BUILT-start)
        if own<=0 then return 0,0 end
        local on=rnd(i,math.floor(t*6+key*7),42)<0.3+own
        return own,on and 0.12+0.8*own^1.5 or 0
    end
    if whole then
        for s,side in ipairs(SIDES) do
            local a=side[1]==0 and 1 or (glitch or pulse>0.05) and 0.8 or 0.35
            for n=1,2 do
                put(p.back[s*2-2+n],1920+dx+side[1]*fringe+(glitch and (rnd(n,frame,4)-0.5)*150 or 0),
                    LINE_Y+side[1]*fringe*0.1,W*grow,H*grow,a)
            end
        end
    elseif since<0 then
        for i,l in ipairs(LETTERS) do
            local own,a=come(rnd(i,41),i)
            if a>0 then
                local off,beat=(1-own)^2,math.floor(t*6)
                put(p.back[#SIDES*2+i],1920+(l[3]-W/2)*grow+(rnd(i,beat,43)-0.5)*620*off,
                    LINE_Y+(rnd(i,beat,44)-0.5)*190*off,l[2]*grow,H*grow*(1-0.75*off*rnd(i,beat,45)),a)
            end
        end
    end
    -- What is left of a part that goes at its own time (key 0 to 1): a wave of light runs over it, then it drops out.
    local function left(key,i)
        if go==0 then return 0 end
        local own=math.max(0,math.min(1,(go-key*0.55)/0.45))
        if own>=1 or own>0 and rnd(i,frame,25)<own*0.8 then return 0 end
        return (1-own)*(1-go*0.5*(0.5+0.5*math.sin(t*22-i*1.3))),own
    end
    for i,l in ipairs(LETTERS) do
        local a,own=left(rnd(i,26),i)
        if a>0 then
            local jump=own>0 and rnd(i,frame,27)<0.4 and (rnd(i,frame,28)-0.5)*170*own or 0
            put(p.back[#SIDES*2+i],1920+(l[3]-W/2)*grow+dx+jump,LINE_Y-own*own*40,l[2]*grow,
                H*grow*(1-own*0.25*rnd(i,frame,29)),a)
        end
    end
    for i,r in ipairs(p.online) do
        r.sign=('ONLINE'):sub(i,i)
        r.x,r.y=1920+SIGN_X[i]*(grow+0.04)+dx,ONLINE_Y
        if whole then r.a=1
        elseif since<0 then
            local own
            own,r.a=come(0.35+0.65*rnd(i,46),i+12)
            r.x=r.x+(rnd(i,math.floor(t*6),47)-0.5)*300*(1-own)^2
            if own<0.85 then
                local sign=math.floor(rnd(i,math.floor(t*9),3)*#SIGNS)+1
                r.sign=SIGNS:sub(sign,sign)
            end
        else
            local own
            r.a,own=left(rnd(i,30),i+12)
            if r.a>0 and own>0 or glitch and rnd(i,frame)<0.3 then
                local sign=math.floor(rnd(i,frame,3)*#SIGNS)+1
                r.sign=SIGNS:sub(sign,sign)
            end
        end
    end
    for i=1,8 do -- Thin lines of light that gather as it comes, torn ones in a twitch, thin ones that drift off.
        local r,look=p.front[i],BARS[1+(i+frame)%3]
        r.colour=look[1]
        if whole then
            put(r,rnd(i,frame,10)*3840,LINE_Y-200+rnd(i,frame,11)*500,200+rnd(i,frame,8)*1500,3+rnd(i,frame,9)*16,
                glitch and rnd(i,frame,7)<0.5 and look[2] or 0)
        elseif since<0 then
            local turn=math.floor(t*1.3+rnd(i,51)) -- Each run at another height.
            local run=(t*1.3+rnd(i,51))%1
            local far=1-t/Motion.BUILT
            put(r,1920+(rnd(i,turn,52)-0.5)*W*(0.4+far)*(1-0.5*run),LINE_Y-150+rnd(i,turn,53)*420,
                (200+rnd(i,turn,54)*1100)*(0.3+0.7*run),2+rnd(i,turn,55)*4,math.sin(run*math.pi)*0.7*math.min(1,t))
        else
            local run=(go*2.2+rnd(i,31))%1
            put(r,1920+(rnd(i,32)-0.5)*W*0.9+(run-0.5)*900,LINE_Y-170+rnd(i,33)*430,(260+rnd(i,34)*700)*(1-run*0.6),
                2+rnd(i,35)*4,math.sin(run*math.pi)*(1-go)*0.8)
        end
    end
    local long=700*(since<0 and math.max(0,1+since/2.5)^2 or 1-go)
    for i,to in ipairs({-1,1}) do
        put(p.front[8+i],1920+to*(HALF*(grow+0.04)+60+long/2)+dx,ONLINE_Y+0.5,long,5,long>0 and (1-go)^2 or 0)
    end
    return p
end
return Motion
