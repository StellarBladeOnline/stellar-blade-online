-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/presence/presence.lua and sbo presence: the state by mode (solo, Coop host and guest, a Coop mode, a private
-- session, a match, Online with its region), the settings, the file's text, the writes on change and every 5 s, the
-- elapsed clock's restart and the console line.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Presence=require('online.presence.presence')
local T=require('ui.text')
local Place=require('online.presence.place')
local Regions=require('core.regions')

local w=T.en
local function say(path) return Presence.say(path,w) end
local function fake()
    local f={mode='none',match=nil,host=nil,crowd=0,lobby='0',group=nil,who='public',round=nil,files={},writes=0,
        ok=true}
    f.link={mode=function() return f.mode end,match=function() return f.match end,host=function() return f.host end,
        who=function() return f.who end,group=function() return f.group end,round=function() return f.round end,
        crowd=function() return f.crowd end,lobby=function() return f.lobby end,
        read_file=function(n) return n=='sbo-session.txt' and '11-22\n' or nil end,
        write_file=function(n,text) f.writes=f.writes+1; f.files[n]=text; return f.ok,'cannot write '..n end}
    f.settings={steam_presence=true,discord_presence=true,presence_join=true,who_can_join='public',max_players='4'}
    f.now,f.online,f.realm,f.night,f.fish,f.hunt,f.sp=1000,false,nil,false,nil,nil,false
    f.raid,f.me=false,nil
    f.logs={}
    f.o={link=f.link,settings=f.settings,words=function() return w end,online=function() return f.online end,
        realm=function() return f.realm end,night=function() return f.night end,fishing=function() return f.fish end,
        photohunt=function() return f.hunt end,sp=function() return f.sp end,clock=function() return f.now end,
        raid=function() return f.raid end,me=function() return f.me end,log=function(m) f.logs[#f.logs+1]=m end}
    return f
end

-- Solo.
local f=fake()
local s=Presence.state(f.o)
assert(s.kind=='solo' and say(s.details)==w.presence.solo and s.state==nil and s.group=='0' and s.party_max==0)
assert(s.steam and s.discord and s.join)

-- Coop host, Public: grouped by the lobby's random number, never by its id, (2 of 4).
f.mode,f.host,f.crowd,f.lobby,f.group='host',{id='1'},1,'109775241234567890','8123456789012345678'
s=Presence.state(f.o)
assert(s.kind=='coop' and say(s.details)==w.presence.coop and say(s.state)==w.presence.hosting)
assert(s.group=='8123456789012345678' and s.size==2 and s.party==2 and s.party_max==4)
assert(not Presence.text(s,w,'x',0):find(f.lobby,1,true),'The lobby id never goes to the file')
-- Friends only: grouped too. Invitation and Private: no group, no party, "Private session".
f.who='friends'
assert(Presence.state(f.o).group=='8123456789012345678')
for _,who in ipairs({'invitation','closed'}) do
    f.who,f.group=who,nil
    s=Presence.state(f.o)
    assert(s.group=='0' and s.size==0 and s.party_max==0 and say(s.state)==w.presence.private,who)
end
-- The lobby's own type counts, not the setting: sbo host closed with who_can_join=public, or the setting changed while
-- she hosts.
f.who,f.settings.who_can_join='closed','public'
assert(Presence.state(f.o).group=='0' and say(Presence.state(f.o).state)==w.presence.private)
f.who,f.group,f.settings.who_can_join='public','8123456789012345678','closed'
assert(Presence.state(f.o).group=='8123456789012345678')
-- An older DLL with no who= and no group=: no group, no private claim.
f.who,f.group=nil,nil
s=Presence.state(f.o)
assert(s.group=='0' and say(s.state)==w.presence.hosting and s.party_max==4)
f.who,f.settings.who_can_join='public','public'
-- A guest whose link line has no who= and no group= (an older DLL): no group, Guest, the host's max; her own setting
-- changes nothing.
f.mode,f.host,f.who,f.group='guest',{id='1',max=3},nil,nil
for _,own in ipairs({'public','closed'}) do
    f.settings.who_can_join=own
    s=Presence.state(f.o)
    assert(s.group=='0' and say(s.state)==w.presence.guest and s.party==2 and s.party_max==3,own)
end
-- A guest of an Invitation session shows what its host shows: "Private session", no group, no count.
f.who='invitation'
s=Presence.state(f.o)
assert(s.group=='0' and s.size==0 and s.party_max==0 and say(s.state)==w.presence.private)
-- A guest of a Public or Friends only session: the host's number, so Steam puts her beside the host.
f.who,f.group='friends','8123456789012345678'
s=Presence.state(f.o)
assert(s.group=='8123456789012345678' and s.size==2 and say(s.state)==w.presence.guest)
f.who,f.settings.who_can_join='public','public'
-- A Coop mode: its name, "Coop".
f.mode,f.host,f.fish='host',{id='1'},{phase='play'}
s=Presence.state(f.o)
assert(s.kind=='coop online.modes.fishing' and say(s.details)==w.modules['online.modes.fishing']
    and say(s.state)==w.presence.coop)
f.fish={phase='result'}
assert(say(Presence.state(f.o).details)==w.presence.coop)
f.fish,f.night=nil,true
assert(say(Presence.state(f.o).details)==w.modules['online.modes.nightop'])
f.night,f.sp=false,true
s=Presence.state(f.o)
assert(say(s.details)==w.modules['online.modes.sp'] and s.state==nil and s.party==2) -- No second line, the count stays.
f.sp,f.raid=false,true
s=Presence.state(f.o)
assert(s.kind=='coop world.raids' and say(s.details)==w.modules['world.raids'] and say(s.state)==w.presence.coop)
f.raid=false

-- A match: its mode, in the lobby or in a match, (n of the limit), no Steam group.
f.mode,f.host,f.match='host',nil,{state='open',mode='scoreattack',members=3,limit=8}
s=Presence.state(f.o)
assert(s.kind=='match scoreattack lobby' and say(s.details)==w.lobby.mode.scoreattack
    and say(s.state)==w.presence.lobby)
assert(s.party==3 and s.party_max==8 and s.group=='0')
f.match.state,f.round='playing',{n=3,kind='start'}
s=Presence.state(f.o)
assert(say(s.state)==w.presence.match and s.kind=='match scoreattack round 3')
f.round={n=4,kind='start'}
assert(Presence.state(f.o).kind=='match scoreattack round 4','The clock restarts at each round')
-- A match joined with its code, on its host and on a guest: "Private match", no count, in the lobby and in a round. The
-- words are the lobby menu's, in every language.
f.who='invitation'
for _,mode in ipairs({'host','guest'}) do
    for _,state in ipairs({'open','playing'}) do
        f.mode,f.match.state=mode,state
        s=Presence.state(f.o)
        assert(s.party==0 and s.party_max==0 and s.group=='0' and say(s.state)=='Private match',mode..' '..state)
    end
end
for culture,words in pairs(T) do
    if type(words)=='table' and words.presence then assert(Presence.say('lobby.private',words),culture) end
end
f.mode,f.who='host','public'
f.match={state='searching',mode='race'}
s=Presence.state(f.o)
assert(s.kind=='match race searching' and say(s.details)==w.lobby.mode.race and s.state==nil and s.party_max==0)
f.match,f.round=nil,nil

-- Online: "Online" and the region, no party; a Coop group stays on Steam (D3).
local map,region
for m,r in pairs(Regions.MAPS) do map,region=m,r.name; break end
f.mode,f.host,f.online,f.realm='host',{id='1'},true,{joined=true,region=Place.hash(map),channel=2,roster=40}
s=Presence.state(f.o)
assert(s.kind=='online' and say(s.details)==w.presence.online and say(s.state)==w.entry.places[region],
    tostring(s.state))
assert(s.group=='8123456789012345678' and s.party_max==0)
-- Every map of core/regions.lua names its region: SBO Xion, Outlands, Matrix XIII and the halls among them.
for m,r in pairs(Regions.MAPS) do
    f.realm.region=Place.hash(m)
    assert(say(Presence.state(f.o).state)==w.entry.places[r.name],m)
end
-- Outlands holds two regions: EVE's place names hers, once the realm says she is on that map.
local OUT='/game/sbo_world/outlands_p'
f.realm.region,f.me=Place.hash(OUT),{map=OUT,at={X=0,Y=0,Z=0}}
assert(say(Presence.state(f.o).state)==w.entry.places.wasteland)
f.me.at.X=400000
assert(say(Presence.state(f.o).state)==w.entry.places.desert)
f.realm.region=Place.hash('/game/sbo_world/xion_p') -- The warp's old map still under her: the realm's region.
assert(say(Presence.state(f.o).state)==w.entry.places.xion)
f.me=nil
f.realm.joined=false
assert(Presence.state(f.o).kind=='coop')
f.online,f.realm=false,nil

-- A solo Survival Protocol run.
f.mode,f.host,f.sp='none',nil,true
s=Presence.state(f.o)
assert(s.kind=='sp' and say(s.details)==w.modules['online.modes.sp'] and s.state==nil and s.party_max==0)
-- A raid boss up in solo.
f.sp,f.raid=false,true
s=Presence.state(f.o)
assert(s.kind=='raid' and say(s.details)==w.modules['world.raids'] and s.state==nil)
f.raid,f.mode,f.host=false,'host',{id='1'}

-- Settings off.
f.settings.steam_presence,f.settings.discord_presence,f.settings.presence_join=false,'off',false
s=Presence.state(f.o)
assert(not s.steam and not s.discord and not s.join)
f.settings.steam_presence,f.settings.discord_presence,f.settings.presence_join=true,true,true

-- The file: written on change, then every TOUCH seconds; the clock restarts when the kind changes.
f=fake()
local p=Presence.new(f.o)
p.tick()
local text=f.files[Presence.FILE]
assert(f.writes==1 and text:match('^presence 1\nsession=11%-22\nsteam=1\ndiscord=1\njoin=1\ngroup=0\nsize=0\n'))
assert(text:find('\ndetails='..w.presence.solo..'\n',1,true) and text:find('\nstart=1000\n',1,true))
assert(text:find('\nparty=0/0\n',1,true) and text:sub(-1)=='\n')
f.now=1004
p.tick()
assert(f.writes==1)
f.now=1005
p.tick()
assert(f.writes==2 and f.files[Presence.FILE]==text)
f.mode,f.host,f.crowd,f.group,f.now='host',{id='1'},1,'5',1006
p.tick()
assert(f.writes==3 and f.files[Presence.FILE]:find('\nstart=1006\n',1,true))
assert(f.files[Presence.FILE]:find('\ngroup=5\nsize=2\n',1,true) and f.logs[#f.logs]=='presence: coop, grouped')
f.crowd,f.now=2,1007 -- A third player: same kind, the clock keeps its start.
p.tick()
assert(f.writes==4 and f.files[Presence.FILE]:find('\nstart=1006\n',1,true))
-- A failed write logs once and waits for the next TOUCH.
f.ok,f.crowd,f.now=false,3,1008
p.tick()
assert(f.writes==5 and f.logs[#f.logs]=='presence: cannot write sbo-presence.txt')
f.now=1009
p.tick()
assert(f.writes==5)
f.now=1013
p.tick()
assert(f.writes==6)

-- A session token that cannot be read yet (sbo-session.txt missing or empty) is read again at the next pass, then
-- written at once: the native part drops a state with no token.
f=fake()
local token
f.link.read_file=function(n) return n=='sbo-session.txt' and token or nil end
local late=Presence.new(f.o)
late.tick()
assert(f.files[Presence.FILE]:find('\nsession=\n',1,true))
token=''
late.tick()
token='33-44\n'
late.tick()
assert(f.writes==2 and f.files[Presence.FILE]:find('\nsession=33-44\n',1,true),f.files[Presence.FILE])
token='55-66\n' -- Once read it stays: one token a Lua load.
f.now=f.now+60
late.tick()
assert(f.files[Presence.FILE]:find('\nsession=33-44\n',1,true))

-- The language (words()) is read only when the state or the menu language changes, not at each pass or touch.
local reads=0
f=fake()
local words=f.o.words
f.o.words=function() reads=reads+1; return words() end
local q=Presence.new(f.o)
q.tick(); q.tick()
f.now=f.now+Presence.TOUCH
q.tick()
assert(reads==1 and f.writes==2,reads)
f.mode,f.host,f.crowd,f.group='host',{id='1'},1,'5'
q.tick()
assert(reads==2)
f.settings.ui_language='english'
q.tick()
assert(reads==3)
f.now=f.now+60 -- SB's own language is read again once a minute.
q.tick()
assert(reads==4)

-- No line break gets into a value.
local broken=Presence.text({steam=true,discord=true,join=false,group='0',size=0,details='presence.solo',
    state='presence.coop',party=0,party_max=0},{presence={solo='a\nb',coop='c\rd'}},'x',0)
assert(broken:find('\ndetails=a b\nstate=c d\n',1,true),broken)

-- sbo presence.
local Cmd=require('online.presence.commands')
local ok,line=Cmd.new({presence=p}).presence()
assert(ok and line=='presence: Steam on, group shown (size 4), Join Game on (no follow token yet); Discord '
    ..w.presence.coop..' / '..w.presence.hosting..' (4 of 4)',line)
local g=fake() -- Nothing on Steam: no group, no Join Game.
g.settings.steam_presence,g.mode,g.host,g.crowd,g.group=false,'host',{id='1'},1,'5'
local gp=Presence.new(g.o)
gp.tick()
ok,line=Cmd.new({presence=gp}).presence()
assert(line:find('^presence: Steam off, group none, Join Game off; Discord '),line)
ok,line=Cmd.new({}).presence('status')
assert(ok and line=='presence: off (no Steam link)')
ok,line=Cmd.new({presence=p}).presence('nope')
assert(not ok and line=='Use: sbo presence [status]',line)
print('presence_test ok')
