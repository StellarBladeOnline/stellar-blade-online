-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/board.lua: the relay's and the server's announcements merged by id; the lowest live id not shown to
-- the end comes next; an id that leaves a source's list has ended, as one past its to; bad records skipped with one log
-- line each, control bytes read as ?.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Board=require('online.notices.board')
local logs={}
local function new() logs={}; return Board.new({log=function(line) logs[#logs+1]=line end}) end
local function a(id,level,text,to) return {id=id,level=level or 'info',text=text or 'Hi',from=1000,to=to or 61000} end
local NOW=2000

-- Shown to the end: never next again, even when the relay sends it again.
local b=new()
b.set('relay',{a(1,'warn')})
local r=b.next(NOW)
assert(r and r.id==1 and r.level=='warn' and r.text=='Hi' and r.from==1000 and r.to==61000)
b.done(1)
assert(b.next(NOW)==nil)
b.set('relay',{a(1,'warn')})
assert(b.next(NOW)==nil and b.live(1,NOW))
local live,shown=b.counts(NOW)
assert(live==1 and shown==1)
-- The lowest id first.
b=new()
b.set('http',{a(3),a(1),a(2)})
assert(b.next(NOW).id==1)
b.done(1)
assert(b.next(NOW).id==2)
-- An id that left the server's list has ended.
b=new()
b.set('http',{a(1),a(2)})
b.set('http',{a(2)})
assert(not b.live(1,NOW) and b.live(2,NOW) and b.next(NOW).id==2)
-- An id that left the relay's list has ended; a source not read changes nothing.
b=new()
b.set('relay',{a(1)})
b.set('relay',nil)
assert(b.live(1,NOW))
b.set('relay',{})
assert(not b.live(1,NOW) and b.next(NOW)==nil)
-- Ended in one source ends it, though the other still lists it.
b=new()
b.set('relay',{a(1)})
b.set('http',{a(1)})
b.set('http',{})
b.set('relay',{a(1)})
assert(not b.live(1,NOW) and b.next(NOW)==nil)
-- Ended for good: a later list does not bring it back.
b.set('http',{a(1)})
assert(not b.live(1,NOW))
-- Past its to on the PC clock: not live.
b=new()
b.set('relay',{a(1,'urgent','Hi',61000)})
assert(b.live(1,60999) and not b.live(1,61000) and b.next(61000)==nil)
live,shown=b.counts(61000)
assert(live==0 and shown==0)
-- A changed record replaces the one kept.
b=new()
b.set('relay',{a(1,'info','Hi',61000)})
b.set('relay',{a(1,'urgent','Bye',91000)})
r=b.next(70000)
assert(r and r.level=='urgent' and r.text=='Bye' and r.to==91000)
-- Bad records are skipped with one log line each; a text of 200 bytes is kept; control bytes read as ?.
b=new()
local list={a(10,'loud'),a(11,'info',''),a(12,'info',('x'):rep(201)),a(0),a(4294967296),a(13,'info',('y'):rep(200)),
    a(14,'info','a\tb'),a(17,'info','\0x\127\31'),{id=15,level='info',text='Hi',from=1000,to='61000'},
    {id='16',level='info',text='Hi',from=1,to=2},'nope'}
b.set('relay',list)
b.set('relay',list)
assert(#logs==8,#logs)
assert(logs[1]=='announcement 10 from relay skipped: unknown level',logs[1])
assert(logs[2]=='announcement 11 from relay skipped: text not 1 to 200 bytes',logs[2])
assert(logs[3]=='announcement 12 from relay skipped: text not 1 to 200 bytes',logs[3])
assert(logs[4]=='announcement 0 from relay skipped: id out of range',logs[4])
assert(logs[5]=='announcement 4294967296 from relay skipped: id out of range',logs[5])
assert(logs[6]=='announcement 15 from relay skipped: from or to not an integer',logs[6])
assert(logs[7]=='announcement 16 from relay skipped: id out of range',logs[7])
assert(logs[8]=='announcement ? from relay skipped: not a record',logs[8])
for _,id in ipairs({10,11,12,0,4294967296,15,16}) do assert(not b.live(id,NOW),id) end
assert(b.live(4294967295,NOW)==false)
assert(b.next(NOW).id==13 and #b.next(NOW).text==200)
b.done(13)
assert(b.next(NOW).id==14 and b.next(NOW).text=='a?b')
b.done(14)
assert(b.next(NOW).id==17 and b.next(NOW).text=='?x??')
-- The highest id the wire carries is kept.
b.set('http',{a(4294967295)})
b.done(17)
assert(b.next(NOW).id==4294967295)
print('notices_board_test ok')
