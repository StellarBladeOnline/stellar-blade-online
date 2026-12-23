-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/mark.lua and commands.lua: the four contents of the file, a broken line and a file that does not read,
-- a character that had Lily's intro, no character, an unknown one; the two tries and the end, each on its own file; a
-- try that is not on the disk. Then through main.lua: the id of the Online save's character only, Lily's intro from
-- online.tour, online.tour off, sbo arrival status.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Mark=require('online.arrival.mark')
local files,id,met,disk={},'c-1',false,true
local mark=Mark.new({id=function() return id end,met=function() return met end,
    read=function(n)
        if type(files[n])=='number' then return nil,'refused',files[n] end
        if files[n] then return files[n] end
        return nil,'no such file',2
    end,
    write=function(n,t) if disk then files[n]=t end return disk end})
local FILE='sbo-arrival-c-1.txt'
local function at(text) files[FILE]=text return mark.state() end
assert(at(nil)=='movie' and at('v1 try=1\n')=='again' and at('v1 try=2\n')=='place' and at('v1 seen\n')=='seen')
assert(at('v1 try=1\r\n')=='again','a line end of Windows')
assert(at('')=='seen' and at('v1 try=3\n')=='seen' and at('v2\n')=='seen','a broken file never plays the movie')
local state,why=at(13)
assert(state==nil and why=='the mark does not read: refused','a file that is there and does not read')
assert(not mark.try() and files[FILE]==13,'nothing written then')
-- the two tries, then the end
files={}
assert(mark.try() and files[FILE]=='v1 try=1\n' and mark.state()=='again')
assert(mark.try() and files[FILE]=='v1 try=2\n' and mark.state()=='place')
assert(not mark.try() and files[FILE]=='v1 try=2\n','no third try')
assert(mark.done() and files[FILE]=='v1 seen\n' and not mark.try())
id='c-2'; assert(mark.state()=='movie','another character has its own file')
-- a disk that refuses: no try, so no movie
disk=false; assert(not mark.try() and mark.state()=='movie' and not mark.done()); disk=true
-- a character that had Lily's intro, an unknown one, none
met=true; assert(mark.state()=='seen' and not mark.try())
met=nil; state,why=mark.state(); assert(state==nil and why:find('Lily',1,true) and not mark.try())
met,id=false,nil; assert(mark.state()==nil and not mark.try() and not mark.done())
local wrote=0
for _ in pairs(files) do wrote=wrote+1 end
assert(wrote==1,'none of them wrote a file')

dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(m,list) M=m; return run(m,list) end
load_main(true)
local status='slot=online index=0 marker=none saves=online\n'
M.link.status=function() return 'mod=x steamid=7656\n'..status end
files={}
M.link.read_file=function(n) return files[n] end
M.link.write_file=function(n,t) files[n]=t; return true end
local played='c-1'
M.entry_flow.played=function() return played end
local function line(...)
    local ok,l=M.commands.arrival(...)
    assert(ok,l)
    return l
end
assert(line()=='arrival: character c-1, mark movie (never started, the movie is due), movie off',line())
files[FILE]='v1 try=1\n'
assert(line('status')=='arrival: character c-1, mark again (started once, the movie is due again), movie off',line())
files={['sbo-tour-intro-c-1.txt']='v1 seen\n'}
assert(line()=='arrival: character c-1, mark seen (over), movie off','an old character: '..line())
files={}
status='slot=coop index=2 marker=none saves=coop\n'
assert(line()=='arrival: character none, mark none (no character), movie off','a coop save: '..line())
status='slot=online index=0 marker=none saves=online\n'
played='../x'; assert(line():find('character none',1,true),'an id that is no file name: '..line())
played='c-1'
M.off_modules['online.tour']='test'
assert(line():find("mark none (Lily's guide does not answer)",1,true),'online.tour off: '..line())
M.off_modules['online.tour']=nil
local ok,l=M.commands.arrival('nope')
assert(not ok and l=='Use: sbo arrival [status|play [<second>]|skip|shot <1-56>|shot off|screen|pods [clear]|land]',l)
ok,l=M.commands.arrival('status','x')
assert(not ok and l=='Use: sbo arrival [status|play [<second>]|skip|shot <1-56>|shot off|screen|pods [clear]|land]',l)
assert(M.arrival.is_open()==false and M.open_screen()~=M.arrival,'no movie by itself')
print('arrival_mark_test ok')
