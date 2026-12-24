-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- What the runtime and the modules share: notices, words, ask, the coop save check, the values several files read.
return function(M)
local print,log=M.print,M.log
M.notice=require('ui.kit.notice').new()
-- The UI kit (M.kit), the SBO menu, the chat's box and feed, the partner HUD, the coop saves' question, the code
-- box, the host's question, the Sessions screen, the Create a session screen and the SBO lobby's screens: with the
-- Steam link, built by main/ui.lua and the modules' build steps. The SBO lobby itself (M.sbo) and its hall maps' rows
-- (M.halls) are built by online/lobby/wiring.lua.
-- The screen that holds the keys, while one is open: the Sessions screen, the Create a session screen, the SBO menu
-- (ui/kit/hub.lua), Adam's talk, the arrival's movie, Lily's intro, the character creator, Survival Protocol's menu
-- (online/modes/sp/ui/menu.lua) or the title's Online flow (online/entry/ui/screen.lua; an off module's stub reads
-- nil here).
function M.open_screen() return M.sessions.is_open() and M.sessions or M.create.is_open() and M.create
    or M.menu.is_open() and M.menu
    or M.adam_talk.is_open() and M.adam_talk -- story/adam/ui/talk_box.lua
    or M.arrival.is_open() and M.arrival -- online/arrival/wiring.lua
    or M.tour_intro.is_open() and M.tour_intro -- online/tour/ui/intro_box.lua
    or M.nova_talk.is_open() and M.nova_talk -- Nova's talk, world/raids/nova/ui/talk_box.lua
    or M.character_creator.is_open() and M.character_creator
    or M.class_tree_screen.is_open() and M.class_tree_screen -- fight/classes/ui/choice/, tree/ and talk_box.lua
    or M.sp_menu.is_open() and M.sp_menu
    or M.entry_flow.is_open() and M.entry_flow or nil end
-- The context the SBO menu's Online and Settings tabs and the pause menu's Online page read at each call (the fields
-- their row models read): the link's state, the chat box, the values of sbo-settings.txt and online (M.online(): no
-- setting row shows then).
function M.online_ctx()
    local link=M.link
    local values=require('ui.kit.model').read(link and link.settings_text() or '')
    if not link then return {values=values,online=M.online()} end
    return {mode=link.mode(),chat=M.box~=nil and M.box.can()==true,code=link.code(),stranger=link.stranger(),
        values=values,members=link.members(),words=M.words(),online=M.online()}
end
-- sbo ui reset and the focus watchdog: the menu, the chat's box, the code box, the Sessions and Create a session
-- screens and the lobby's screens closed, an open host's question denied, the coop saves' question closed as Decide
-- later, the game's input given back now and the menu's mouse cursor put back; a lobby screen closed in the lobby world
-- gives the view back to EVE with the room's overlay, as Back does. With why (the watchdog's): it is logged. A coop
-- saves pass under way is kept. Survival Protocol's menu, the arrival's movie, Lily's
-- intro, Adam's talk and his missions screen close too.
function M.ui_reset(why)
    -- The Equipment page's closet pages and camera mode forgotten first (its hold dropped, SB's list shown), then the
    -- menu closed forced (its stop).
    M.closet_equip.forget()
    M.menu.stop(); M.box.close(); M.code_box.close(); M.approval.close(); M.saves_ui.close(why~=nil); M.wheel.close()
    M.sessions.close(); M.create.close(); M.character_creator.close(); M.class_tree_screen.close()
    M.sp_menu.close('sbo ui reset')
    M.arrival.stop()
    M.tour_intro.stop() -- Not close(): that waits for a camera pan.
    M.adam_talk.stop() -- His talk and his missions screen.
    M.entry_flow.close()
    local was=M.lobby.is_open()
    M.lobby.close()
    if was and M.sbo.in_lobby() then M.sbo.to_room(); M.lobby.room(true) end
    M.kit.reset()
    if why then log(why) end
end
-- A notice: above SB's gauges (online/session/chat.lua) while the UI's root is up, else on the line above EVE
-- (ui/kit/notice.lua), the fallback when the UI is off or failed. en: the same line in English (T.en's words), which
-- that line shows when its font cannot draw the other.
function M.say(text,en) if not (M.box and M.box.say(text)) then M.notice.say(text,en) end end
-- The words for the screen (ui/text.lua): the game's language unless ui_language=english; English while unread. The
-- log keeps English.
local T=require('ui.text')
function M.words() return T.pick(M.kit and M.kit.language(),M.settings and M.settings.ui_language) end
-- A notice that build(words) puts together: in the menu's words, and in English for the line above EVE.
function M.tell(build) M.say(build(M.words()),build(T.en)) end
-- UE4SS-settings.ini (core/ue4ss_settings.lua), two folders above the mod's, read only: each key there that UE4SS
-- reads as on is logged now, and its notice said once this Lua load as soon as one can show (main/pass.lua's 250 ms
-- loop, with the Steam link only). A file that cannot be read, or is too large, gets a log line and no notice.
M.ue4ss_notes={}
do
    local root=M.folder and M.folder:match('^(.*)[\\/][^\\/]+[\\/][^\\/]+$')
    if root then
        local S=require('core.ue4ss_settings')
        local text,why=require('core.link').files.read(root..'\\UE4SS-settings.ini',S.LIMIT+1)
        local on
        if text then on,why=S.check(text) end
        if not on then log('UE4SS-settings.ini not checked: '..tostring(why)) end
        for _,k in ipairs(on or {}) do
            log('UE4SS-settings.ini: '..k.key..(k.value and ' = '..k.value or ' missing (UE4SS then uses its default, '
                ..'on)')..'. '..T.en.ue4ss[k.word])
            M.ue4ss_notes[#M.ue4ss_notes+1]=k.word
        end
    end
end
M.aside_note=nil -- The set-aside asset's name for the notice, until said (online/partner/wiring.lua sets it).
-- sbo off lasts until the game restarts, even across a Lua reload (Ctrl+R): the native part remembers it.
-- Read from the pose path's line only, as a peer's Steam name could say the same.
function M.native_off()
    return M.link~=nil and ('\n'..(M.link.status() or '')):find('\nengine=[^\r\n]* reason=sbo_off')~=nil
end
M.off=M.native_off()
-- The native part has it too: from then on its tick runs again, as it only releases a held photo pause tag.
M.blocked=M.off
M.USAGE='Use: sbo puppet | host [public|friends|invitation|closed] | invite | list [public|friends] | join [lobby id|code|row] | copy | allow|deny|remove|block <SteamID> | unblock <SteamID>|all | blocked | leave | match search <mode>|create <mode> [hour]|cancel|end|join <code>|leave | mute|unmute <SteamID> | status | report | mark [text] | where | near [metres] | travel host | loopback <delay ms> <jitter ms> <loss %>|off | record [off] | replay [off|eidos7 [<0-3>]] | basesuit | look [cloth|dyes|effects|drone|sounds|faces on|off] | cns [reset] | wear [<name>|off [hair|suit]] | scene [emil|orcal|stop] | lines [<name>|stop] | emote [list|<name>|off] | bike [status|tune [<name> <value>]] | gun [status] | no [heal|rule|spawnpt|actor] | nightop [start [easy|normal|hard|nightmare] [noaggro|nomove]|stop|revive|shop|buy [<n> [count]]] | challenge [<name>|stop] | scoreattack [status|pick <challenge>] | fish [status|start [<minutes>]|stop] | photohunt [start [<minutes>]|stop|try [<row> ...]|status] | sp [status|start <tier>|back|players <1-4|off>|seeds|shop|buy <n|id>|pay|clerk [status|here|go]|menu [protocol|rewards|jukebox|settings]] | tiers [on|off|pay|force <1-3|boss>] | raid [status|list|go <tier>|leave|spot|zones|try <boss> <tier>|try off|gap <0|1|2|auto>] | arrival [status|play [<second>]|skip|shot <1-56>|shot off|screen|pods [clear]|land] | tour [status|here] | class [status|pick <name|none>|tool <1-3>|wheel|ready|band <a|b|c|auto>] | difficulty [status] | recruiter [off] | gift [send <item> [count]|take [n]] | race record <name>|cp|save [laps]|cancel|start <name>|quit|match [status|pick <track>] | fight on|off|status|probe|test|record|replay|pilot|spawn | spectate on|off|status|test | quests on|off|status|probe|record|replay|force <number> | world on|off|status | teamshop | scenes on|off|status | guide | keys reset [<name>|all] | freeze <seconds>|off | ui reset|off | saves probe|convert|coop|main|refresh <0-4>|export <0-4> <0-4> | off'
function M.ask(line)
    return function()
        if not M.link then return false,'the Steam link needs the native part' end
        return M.link.request(line)
    end
end
-- sbo no, sbo recruiter, sbo fight, sbo revive test, the Doro look and probe, sbo lion's, sbo gardener fight's
-- and sbo tendril fight's words that spawn, show and cam turning the free camera on in sbo leviathan and the other
-- viewer commands,
-- and a scene of sbo scene run only on a coop save (D2, N9): the native part's slot=coop, from the start of its own
-- line (a Steam name never starts one), for a coop copy (saves=coop) or the manual coop slot that StellarCoopSlot.txt
-- names. The ghost, the Steam link and every other command are never locked to it. online true lets the Online save
-- in too (slot=online: StellarBladeOnln, written again from the SBO server at each connection), for SBO Xion where the
-- title's Online flow warps: the player's own saves (slot=main) stay out.
-- Asked several times a frame: the text is searched as it is. A copy with a newline before it made 3 MB of garbage a
-- second (23 December 2026).
function M.slot_line() local t=M.link and M.link.status() or '' return t:match('^slot=[^\r\n]*') or t:match('\n(slot=[^\r\n]*)') end
function M.sbo_slot(what,online)
    local line=M.slot_line()
    if line and (line:find('^slot=coop ') or online and line:find('^slot=online ')) then return true end
    return false,what..' runs only on a coop save'..(online and ' or the Online save' or '')
        ..' (INSTALL.md: Coop saves); now '..(line or 'no slot status')
end
-- Online, the MMO (her decision of 2026-12-05): the Online save loaded (slot=online) or its name in use (saves=online,
-- until the game restarts), the title's Online flow open (online.entry's entry_flow) or the realm joined (online.mmo's
-- realm). There only the SBO server's play rules count (main/rules.lua), no settings page shows and the console
-- refuses the words that change play (main/lock.lua). Solo and Coop otherwise. An off module's stub answers nil.
function M.online()
    local line=M.slot_line()
    if line and (line:find('^slot=online ') or line:find(' saves=online$')) then return true end
    if M.entry_flow and M.entry_flow.is_open()==true then return true end
    return M.realm~=nil and (M.realm.state() or {}).joined==true
end
function M.ui_log(m) print('[SBO][UI] '..tostring(m)..'\n') end -- The UI kit's lines.
-- The bike (vehicles/bike/ride.lua), built by vehicles/bike/wiring.lua: sbo emote, the race, the races' driving, the
-- hall seats and the Doro look read whether EVE rides through riding().
function M.riding() return M.bike~=nil and M.bike.riding() end
-- The session chat's clock: the 250 ms loop's ticks, which main/pass.lua counts. os.clock is CPU time under some C
-- runtimes, os.time whole seconds.
M.chat_clock=0
-- The synced photo mode: our player in SB's photo mode ('1'), its selfie mode ('s') or neither ('0'), from SB's
-- reflected getters (the library's default object, found once). The first failure turns it off for this Lua load
-- ('0' from then on) with one log line.
local U=require('core.unreal')
-- SB's own word for a StringTable_UI key (or a key of the string table at path) in the game's language
-- (core/unreal.lua's game_text), for the Sessions screen, the join popups, the feed's join and leave lines and the
-- bike's money name; none under ui_language=english.
function M.game_words(key,path)
    if M.settings and M.settings.ui_language~='english' then return U.game_text(key,path) end
end
local photo_failed=false
function M.photo_state()
    if photo_failed then return '0' end
    local ok,state=pcall(function()
        local library=U.find('/Script/SB.Default__SBAutomationBlueprintFunctionLibrary')
        if library:IsSelfieMode() then return 's' end
        return library:IsPhotoMode() and '1' or '0'
    end)
    if ok then return state end
    photo_failed=true
    log('photo sync: photo mode unreadable, off until the mod reloads: '..tostring(state))
    return '0'
end
-- An alias's FName is FNAME_Find's and must read back as the alias, as the follow's camps do.
function M.fname(alias)
    local n=U.value_of(FName(alias,EFindName.FNAME_Find))
    local index=n:GetComparisonIndex()
    if not index or index==0 or U.text(n):lower()~=alias:lower() then return nil end
    return {index=index,number=require('core.line').number(alias)}
end
-- Paused also covers our photo mode and the friend's photo mode that pauses our game: SB's logic stops in both.
function M.logic_paused() return M.kit~=nil and M.kit.paused(true) or M.photo_state()~='0' or M.link.paused() end
-- Roxanne's booking (online/modes/nightop/wiring.lua) reads it; main/pass.lua sets it at each 250 ms pass.
M.at_title=false -- The title screen shown at the last tick's puppet.world: it drops her booking.
M.OFF='sbo off is active until the game restarts'
-- Enter with nothing open asks for the chat's box (chat_asked, os.clock), which opens 0.1 s later unless a sbo command
-- came from the console around then (typed_at): UE4SS calls our Enter bind whatever has the keyboard, so that Enter was
-- the console's. Its own state is not reflected, so other console commands may still open the box.
M.chat_asked,M.typed_at=nil,-math.huge
M.hud_shown=false -- Our HUD may show (a world, out of our photos): the chat's box opens then only, not at the title.
-- The gap line's frame start (main/input.lua's gap_line) and the last 250 ms pass's end, length, kit.slow and booth
-- times, which main/pass.lua sets.
M.frame_began,M.pass_ended,M.pass_took,M.pass_slow,M.pass_booth=nil,-math.huge,0,0,0
if M.link then
    -- The keep (core/keep.lua): sbo-keep.txt, the pass's status and its lookup through the soft path.
    require('core.keep').setup({write=function(text) return M.link.write_file('sbo-keep.txt',text) end,
        status=M.link.status,log=log,find=function(p) return U.object_at(p,U.controller()) end})
    -- That name, or the slot-0 member's, cleaned; '' (a stranger's unknown name) as your friend, in w's words.
    function M.her_name(w,name)
        name=require('core.line').clean(name or (M.link.friend()) or '')
        return name~='' and name or w.fight.friend
    end
end
end
