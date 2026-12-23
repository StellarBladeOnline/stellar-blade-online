-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/ui/title/motion.lua: the title by the second. The order of its letters, the beats, the slash, whole
-- again, the letters that fly at the camera, the same picture for the same second, places as they were filmed.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Motion=require('online.arrival.ui.title.motion')
local function near(a,b,what) assert(math.abs(a-b)<0.01,(what or '')..': '..a..', not '..b) end
-- The parts seen at t: halves, letters and signs by their count, bars, lines, the slash.
local function seen(t)
    local p,n=Motion.at(t),{halves=0,letters='',signs=0,bars=0,lines=0,slash=0}
    for i,r in ipairs(p.back) do
        if r.a>0 and i<=6 then n.halves=n.halves+1 end
        if r.a>0 and i>6 then n.letters=n.letters..r.picture:sub(1,1) end
    end
    for _,r in ipairs(p.online) do if r.a>0 then n.signs=n.signs+1 end end
    for i,r in ipairs(p.front) do
        local k=i<=8 and 'bars' or i<=10 and 'lines' or 'slash'
        if r.a>0 then n[k]=n[k]+1 end
    end
    return n,p
end
local function word(p) local s='' for _,r in ipairs(p.online) do s=s..r.sign end return s end
-- each picture is one of the files, each file is drawn
local files={}
for _,name in ipairs(Motion.PICTURES) do files[name]=0 end
for _,r in ipairs(Motion.parts().back) do files[r.picture]=files[r.picture]+1 end
for name,n in pairs(files) do assert(n>0,name) end
-- STELLAR, then BLADE half a second later, then ONLINE at 1 s
local n=seen(0); assert(n.letters=='' and n.halves==0 and n.signs==0)
assert(seen(0.05).letters=='ST'); assert(seen(0.49).letters=='STELLAR'); assert(seen(0.74).letters=='STELLARBLADE')
n=seen(0.76); assert(n.letters=='' and n.halves==6 and n.signs==0,'one line from here on')
assert(seen(0.99).signs==0 and seen(1.01).signs==1 and seen(1.3).signs==6)
local _,p=seen(1.75); assert(word(p)=='ONLINE','it is right after 0.45 s'); _,p=seen(1.2); assert(word(p)~='ONLINE')
-- a letter comes from the front to its place, the two halves stand where the letters were
local far,close=Motion.at(0.02).back[7],Motion.at(0.45).back[7]
assert(far.w>4*close.w and far.a<close.a and close.a==1); assert(math.abs(close.x+close.w/2-1920-(120.5-1379.5)*1.009)<3)
local white=Motion.at(1.9).back
near(white[5].x+white[5].w/2,1920); near(white[5].y,white[6].y,'whole'); near(white[5].x,white[6].x,'whole')
-- the slash: from the left over the line, then the halves lie apart along it, at 2.5 whole again
n,p=seen(1.93); assert(n.slash==0)
n,p=seen(1.985); assert(n.slash==2); near(p.front[11].w,2300); near(p.front[11].x,-380); near(p.front[11].turn,-math.deg(math.atan(0.46*232,2759)),'along the cut')
n,p=seen(2.3)
local dx,dy=p.back[5].x-p.back[6].x,p.back[5].y-p.back[6].y
assert(dx>180 and dy<-50 and n.slash==2,'the upper one to the right and up')
n,p=seen(2.75); near(p.back[5].x,p.back[6].x); assert(n.slash==0)
-- a glitch at 1.5, 2.5 and 3.0 for 0.12 s: bars, the halves torn; nothing of it between the beats
for _,t in ipairs({1.5,2.5,3}) do
    n,p=seen(t+0.02); assert(n.bars>0 and p.back[5].x~=p.back[6].x,t); assert(seen(t+0.2).bars==0,t)
end
-- the end: letters again, larger and fainter in each frame, all gone at LAST
n=seen(3.61); assert(n.letters=='STELLARBLADE' and n.halves==0 and n.signs==6)
local a,b=Motion.at(3.7),Motion.at(3.9)
for i=7,18 do assert(b.back[i].w>a.back[i].w and b.back[i].a<a.back[i].a) end
n=seen(Motion.LAST-0.01); assert(n.letters=='' and n.halves+n.signs+n.bars+n.lines+n.slash==0,'nothing is cut off')
-- the same second gives the same picture, in new parts and in used ones; every opacity is one
local used=Motion.parts()
for i=0,404 do
    local t=i/100
    local one=Motion.at(t); Motion.at(t,used)
    for _,list in ipairs({'back','online','front'}) do
        for j,r in ipairs(one[list]) do
            assert(r.a>=0 and r.a<=1 and used[list][j].a==r.a,t)
            if r.a>0 then for k,v in pairs(r) do if k~='colour' then assert(used[list][j][k]==v,k..' at '..t) end end end
        end
    end
end
-- as filmed: the prototype's motion at 2.3 s and 3.8 s, with the letters' sizes of 23 December 2026
local function filmed(r,x,y,w,h,turn) near(r.x,x) near(r.y,y) near(r.w,w) near(r.h,h) near(r.turn,turn) end
local at=Motion.at(2.3).back
filmed(at[1],552.21,833.77,2885.91,242.67,0); filmed(at[5],572.21,835.77,2885.91,242.67,0)
at=Motion.at(3.8)
filmed(at.back[7],-1163.67,659.07,603.09,580.57,-4.66); filmed(at.back[18],4123.38,604.11,989.53,721.92,-5.18)
near(at.back[7].a,0.524); near(at.online[6].x,3035.96); near(at.online[6].y,1328.38); near(at.online[6].a,0.238)

-- its return: it builds up out of the dark letter by letter, whole at BUILT and until AWAY, then less and less of it
local function bright(t) -- The white halves and letters, by opacity and width: 1 is all of the halves or all letters.
    local q,sum=Motion.back(t),0
    for i,r in ipairs(q.back) do if i>=5 then sum=sum+r.a*(i<=6 and r.w/2/2759 or r.w/(7*241+5*318)) end end
    return sum
end
local function mean(from,to) local sum=0 for k=0,59 do sum=sum+bright(from+(to-from)*k/60)/60 end return sum end
local quarter,was=Motion.BUILT/4,-1
for i=0,3 do local m=mean(i*quarter,(i+1)*quarter) assert(m>=was and m<0.75,i..': '..m) was=m end
assert(bright(0)==0 and mean(0,quarter)<0.02 and was>0.25,'slowly: '..was)
-- never bright in one frame and dark in the next as a whole: no more than three flashes of half of it in one second
for s=0,Motion.BUILT,0.5 do
    local n,on=0,bright(s)>0.5
    for k=1,60 do local now=bright(s+k/60)>0.5 if now and not on then n=n+1 end on=now end
    assert(n<=3,n..' flashes from '..s)
end
for t=Motion.BUILT+0.01,Motion.AWAY-0.01,0.05 do assert(bright(t)>0.9,t) end
local third=(Motion.BACK-Motion.AWAY)/3
local sums={mean(Motion.AWAY,Motion.AWAY+third),mean(Motion.AWAY+third,Motion.BACK-third),mean(Motion.BACK-third,Motion.BACK)}
assert(sums[1]>sums[2] and sums[2]>sums[3] and sums[1]>0.5 and sums[3]<0.25,table.concat(sums,' '))
for _,list in pairs(Motion.back(Motion.BACK)) do for _,r in ipairs(list) do assert(r.a<=0.001) end end
assert(word(Motion.back(Motion.BUILT+0.5))=='ONLINE' and word(Motion.back(2))~='ONLINE')
used=Motion.parts()
for i=0,1240 do
    local one=Motion.back(i/100) Motion.at(i/200,used) Motion.back(i/100,used)
    for name,list in pairs(one) do for k,r in ipairs(list) do
        assert(r.a>=0 and r.a<=1,i) assert(r.a==used[name][k].a and (r.a==0 or r.x==used[name][k].x),i)
    end end
end
print('arrival title motion_test ok')
