-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The SBO sign-in's wiring (online/auth/): the native part's auth= line as notices, read in the 250 ms loop of
-- main/pass.lua. The login itself and the gate of public play are native (online/auth/login.h, glue/auth.h).
return {
uses={},
exports={'auth_notice'},
new=function(M)
if M.link then
    local Auth=require('online.auth.auth')
    local step=Auth.tracker()
    function M.auth_notice()
        local info=Auth.read(M.link.status())
        if not info then return end -- No status read, or a native part without the line.
        for _,n in ipairs(step(info)) do
            local key,arg,owner=n.key,n.arg,n.owner
            M.tell(function(w)
                if key=='banned' and owner then return w.card.owner_body end -- Her license owner's ban, not hers.
                if key=='banned' then return w.auth.banned:format(arg or w.auth.no_reason) end
                if key=='integrity' or key=='update' then return w.auth[key]:format(arg or '?') end
                return w.auth[key]
            end)
        end
    end
end
end,
}
