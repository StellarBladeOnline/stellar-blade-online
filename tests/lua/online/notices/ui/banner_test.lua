-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/ui/banner.lua over a fake kit: one fixed full-screen group that never takes the mouse; SB's soft HUD
-- shade, a flat half-white bar, the level word in Bold 30 and the text in Bold 36 with a wrap, both centred with a
-- shadow; up() is the kit's view; put sets both texts and the head colour of the level (SB's notice orange for warn,
-- its toast red for urgent, the kit's text white for info and for a level it does not know); show and hide go to the
-- kit's show, the open tween with the clock given.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Banner=require('online.notices.ui.banner')
local THEME={text={R=0.84,G=0.84,B=0.84,A=1},white={R=1,G=1,B=1,A=1}}
local adds,shows,views,texts,images={},{},{},{},{}
local b={}
function b.text(x,y,s,style,color,align,o)
    local t={x=x,y=y,s=s,style=style,c=color,align=align,o=o}
    t.set,t.color,t.show=function(v) t.s=v end,function(c) t.c=c end,function(on) t.on=on end
    texts[#texts+1]=t
    return t
end
function b.image(x,y,w,h,tex,tint)
    images[#images+1]={x=x,y=y,w=w,h=h,tex=tex,tint=tint}
    return {}
end
local kit={add=function(name,place,build)
        adds[#adds+1]={name=name,place=place}
        views[name]=build(b)
    end,
    view=function(name) return views[name] end,
    show=function(name,on,now) shows[#shows+1]={name,on,now} end}

local banner=Banner.new({kit=kit,theme=THEME})
-- One group, full screen at scale 1, no hit: the mouse and the keys stay the game's.
assert(#adds==1 and adds[1].name=='notices_banner' and Banner.GROUP=='notices_banner')
local p=adds[1].place
assert(p.x==0 and p.y==0 and p.w==3840 and p.h==2160 and p.fixed==true and not p.hit and not p.shown)
-- SB's soft HUD shade first (under the rest), then the flat bar, both centred on x 1920.
assert(#images==2)
assert(images[1].tex=='more_shadow' and images[1].tint.A==0.4 and images[1].x+images[1].w/2==1920)
assert(images[2].tex==nil and images[2].h==6 and images[2].tint.R==1 and images[2].tint.A==0.5)
assert(images[2].x+images[2].w/2==1920 and images[2].y<texts[1].y and images[1].y<images[2].y)
-- Head over text, both centred on x 1920, in SB's Bold, with the same shadow.
assert(#texts==2)
local head,text=texts[1],texts[2]
assert(head.style=='hint' and text.style=='name' and head.x==1920 and text.x==1920 and head.y<text.y)
assert(head.align.X==0.5 and head.align.Y==0 and text.align.X==0.5 and text.align.Y==0)
assert(text.o.wrap==2400 and head.o.shadow and head.o.shadow==text.o.shadow and text.c==THEME.white)
assert(head.o.shadow[1]==2 and head.o.shadow[2]==2 and head.o.shadow[6]==0.8)
-- The text block ends above SB's quest notice text (its top at about 460): two lines of Bold 36 fit.
assert(text.y+2*48<=460 and images[1].y+images[1].h<=460)

-- up() is the kit's view, nil while the root is down.
assert(banner.up()==views.notices_banner)
views.notices_banner=nil
assert(banner.up()==nil)
banner.put('Urgent','Restart','urgent') -- No view: nothing, no error.
views.notices_banner={head=head,text=text}

-- The level colours: SB's own values as its widgets store them (linear).
banner.put('Urgent','Restart','urgent')
assert(head.s=='Urgent' and text.s=='Restart' and head.c==Banner.LEVELS.urgent)
local u=Banner.LEVELS.urgent
assert(u.R==0.693872 and u.G==0.08022 and u.B==0.056128 and u.A==1) -- D95043
banner.put('Warning','Soon','warn')
local w=Banner.LEVELS.warn
assert(head.c==w and w.R==0.723055 and w.G==0.258183 and w.B==0.038204 and w.A==1) -- DD8B37
banner.put('Announcement','Hello','info')
assert(head.s=='Announcement' and text.s=='Hello' and head.c==THEME.text)
banner.put('Notice','Hi','loud')
assert(head.c==THEME.text)

-- show and hide: the kit's show, the open tween at the clock given.
banner.show(1.5)
assert(#shows==1 and shows[1][1]=='notices_banner' and shows[1][2]==true and shows[1][3]==1.5)
banner.hide()
assert(#shows==2 and shows[2][1]=='notices_banner' and shows[2][2]==false and shows[2][3]==nil)
print('notices_banner_test ok')
