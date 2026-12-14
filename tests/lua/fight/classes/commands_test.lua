-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/commands.lua: sbo class [status|pick <class|none>] over a fake choice.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local now,off,refuse,picks=nil,nil,nil,0
local c=require('fight.classes.commands').new({
    state=function() if off then return nil,off end return now end,
    pick=function(id) picks=picks+1; if refuse then return false,refuse,9 end now=id; return true end,
})
local ok,said=c.class()
assert(ok and said=='class: none',said)
ok,said=c.class('pick','vitalist')
assert(ok and said=='class: vitalist (Heal pulse 45 s, Second wind 240 s)',said)
ok,said=c.class('status')
assert(ok and said=='class: vitalist (Heal pulse 45 s, Second wind 240 s)',said)
refuse='cooling'
ok,said=c.class('pick','none')
assert(ok==false and said=='Not now: the tools of your class are ready again in 9 s.' and now=='vitalist',said)
refuse=nil
ok,said=c.class('pick','none')
assert(ok and said=='class: none' and now==nil)
off='save'
ok,said=c.class()
assert(ok and said=='class: none (Classes work on a coop save only.)',said)
picks=0
for _,bad in ipairs({{'x'},{'pick'},{'pick','wizard'},{'pick','Vitalist'},{'pick','vitalist','x'},{'status','x'}}) do
    ok,said=c.class(bad[1],bad[2],bad[3])
    assert(ok==false and said=='Use: sbo class [status|pick '
        ..'<vitalist|overseer|exoguard|mechanist|descender|lancer|tachyon|splicer|none>]',said)
end
assert(picks==0)
print('classes commands_test ok')
