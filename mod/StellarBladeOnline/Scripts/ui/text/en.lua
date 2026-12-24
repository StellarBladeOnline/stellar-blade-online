-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- T.en of ui/text.lua (see there).
return {
    title='SBO',
    head={presence='PRESENCE',closet='STELLAR CLOSET',tools='TEST TOOLS',
        modes='MODES',
        session='SESSION',settings='SETTINGS',help='HELP',controls='CONTROLS',photo='PHOTO MODE',partner='PARTNER',
        ghost='GHOST',saves='SAVES',combat='COMBAT',display='DISPLAY',chat='CHAT',line='COOP LINE'},
    row={closet_key='Function wheel',
        emote_key='Emote wheel key',emote_pad='Emote wheel on a controller',
        scoreattack='Score attack',fishing='Fishing tournament',race_match='Doro race',
        photohunt='Photo hunt',sp='Survival Protocol',
        host='Host a session',leave='Leave the session',invite='Invite a friend (Steam)',find='Find a session',
        copy='Copy my code',remove='Remove %s',join_code='Join with a code',
        chat='Chat',options='Options',report='Write a bug report',close='Close',
        menu_key='Online menu',host_key='Host at once',status_key='Show the status',leave_key='Leave the session',
        photo_sync='Photo sync',photo_freeze_max='Longest pause',photo_ghost='Ghost in my photos',
        photo_name_tag='Name tag in my photos',photo_pause='Photo mode pause (experimental)',name_tag='Name tag',
        cloth='Ponytail cloth',dyes='Outfit colours',
        effects='Attack effects',send_rate='Poses sent a second',shared_enemies='Shared enemies (experimental)',
        drone='Her drone',sounds='Her sounds',faces='Face and shape keys',
        ui_scale='Menu size',ui_sounds='Menu sounds',ui_language='Menu language',partner_bar='HP marker',
        partner_arrow='Off-screen arrow',partner_card='Partner card',card_details='Ping and map on the card',
        who_can_join='Who can join',friends_ask='Friends join without asking',
        max_players='Players',auto_coop_save='Coop saves',enemy_hp_scale="Enemy HP (host's)",
        enemy_damage_scale="Enemy damage (host's)",enemy_balance_scale="Enemy balance (host's)",kill_credit='My kill rewards',
        same_place='Same place (experimental)',aggro="Enemies attack (host's)",
        hit_reactions='Shared flinches (experimental)',stagger_resist='Stagger resistance (experimental)',
        same_spawns='Same spawns (experimental)',enemy_extra="Extra enemies (host's)",
        bosses='Shared bosses (experimental)',boss_hp_scale="Boss HP (host's)",
        shared_quests='Shared quests (experimental)',
        shared_world='Shared world (experimental)',
        shared_story='Story together (experimental)',
        revive='Friend can revive me',
        cutscene_wait='Wait for host cutscenes',
        no_pause='Keep world running in menus',
        collide='Solid partner',
        follow_host='Follow the host',follow_key='Travel to the host',menu='SBO menu',hangup='Hang up',
        status_overlay='Status line',race_key='Set a race checkpoint',
        bike='Bike',bike_key='Get on or off the bike',bike_pose='Riding pose (test)',
        gun_mode='Gun mode',gun_key='Bring out or put away the rifle',daynight='Day and night',weather='Weather',daynight_dark='Night darkness',drone_light='Drone light at night',
        pause_tab='Online tab in the pause menu',
        hide_popups='Hide popups online',
        steam_presence='Steam presence',discord_presence='Discord presence',presence_join='Join from Steam (Online)',
        spectate='Watch a friend when I fall',
        boss_finish="Boss finisher (host's)",
        reset_keys='Reset all keys'},
    functions={title='Functions',
        busy='No functions now: EVE is in a fight or a cutscene.',
        world='The function wheel opens in the game world only, with no menu open.',
        native='The function wheel needs the native part of this version.',
        off='The function wheel is off (the UI stopped).'},
    value={emote_pad_dpad_left='D-pad Left held',
        on='On',off='Off',both='Both',notice='Notice only',game='Game language',english='English',
        ask='Ask',always='Always',together='Fought or within 30 m',
        fought='Only enemies I fought',aggro_game='Both players',aggro_host='The host only',photo_pause_full='Full',
        photo_pause_scenery='Scenery live',compact='Compact',detailed='Detailed',
        boss_finish_first='First press',
        boss_finish_host='The host only',
        bike_pose_rig='Hidden copy',bike_pose_hold='On EVE',
        who_can_join_public='Public',who_can_join_friends='Friends only',who_can_join_invitation='Invitation',
        who_can_join_closed='Private',friends_ask_on='Off',friends_ask_off='On'},
    no_limit='No limit',minutes='%d min',seconds='%d s',percent='%d %%',press='Press a key',
    hint={move='Move',select='Select',back='Back',default='Default'},
    sit='Sit',stand='Stand up',
    lift_operate='Operate',
    line={talk='Talk',hold_view='Hold View',hold_touchpad='Hold touchpad',prompt='Coop line',free='The line is free. Host a session or join a friend.',
        open='Your session is open. Invite a friend from here.',linked='On the line with %s.'},
    confirm_host='Select again within 3 s to host a Coop session.',
    confirm_leave='Select again within 3 s to leave.',confirm_remove='Select again within 3 s to remove and block %s.',
    confirm_reset_keys='Select again within 3 s to reset every key.',
    reload='Saved. It takes effect when the mod reloads (game start or Ctrl+R).',
    capture='Press F1 to F12, with Shift, Ctrl or Alt if you like. Esc cancels.',
    clash='%s already uses this key.',f10='F10 opens the console.',
    keys='Use F1 to F12, with at most one of Shift, Ctrl, Alt.',
    unreadable='Not saved: sbo-settings.txt cannot be read.',not_saved='Not saved: %s',
    report='The bug report goes to sbo-report.txt in the mod folder.',
    chat={you='You',partner='Partner',said='%s: ',hint='Message · Enter to send · Tab: replies · Esc to close',
        no_session='Chat needs a session or the PvP lobby.',
        alone='No other player is connected yet: your messages stay on your screen.',
        off='Chat is off (SBO menu, Settings, Chat).',not_sent=' (not sent)',
        ui_off='The chat box is off (the UI stopped, see UE4SS.log).',
        -- The pad's keyboard and quick strip (online/session/ui/chat_pad.lua): its special keys, Keyboard.
        keys={shift='Shift',accents='àé¿',letters='abc',space='Space',delete='Delete',send='Send',quick='Replies',
            keyboard='Keyboard'},
        quick={'Follow me','Wait here','Ready','Thanks!','Nice!','Need help','Heading to camp','Be right back'}},
    partner={partner='Partner',down='DOWN',lost='connection lost',elsewhere='elsewhere · %s'},
    -- The status strip above the partner card (online/partner/hud.lua, status_overlay): its second row (detailed) holds
    -- the shared enemies, the same-place enemies (%d: how many), shared quests on and the poses sent a second (%d); its
    -- top row starts with paused while her photo mode pauses your game.
    overlay={enemies='Enemies %d',place='Same place %d',quests='Quests on',rate='%d/s',paused='paused'},
    -- The code box and the host's question (online/session/join.lua).
    join={title='JOIN WITH A CODE',hint='XXX-XXXX',join='Join',cancel='Cancel',
        bad='A join code is 7 letters and digits, like XXX-XXXX.'},
    -- A join Steam refused (T.join_refused, link/core.h's join_refusal() by EChatRoomEnterResponse): 2 gone, 3 closed,
    -- 4 full, 5 error, 6 banned, 7 limited, 8 group, 9 community, 10 blocked_you, 11 you_blocked, 15 rate; other: any
    -- other number (%d).
    join_refused={gone='Could not join: that game no longer exists.',
        closed='Could not join: that game is closed (a private session, or a match that started).',
        full='Could not join: that game is full.',
        error='Could not join: Steam had an unexpected error. Try again.',
        banned="Could not join: Steam has banned you from that game's lobby.",
        limited='Could not join: your Steam account is limited. Spending 5 USD on Steam lifts the limit.',
        group='Could not join: that Steam group is locked or disabled.',
        community='Could not join: your Steam account has a community ban.',
        blocked_you='Could not join: a player in that game has blocked you on Steam.',
        you_blocked='Could not join: you have blocked a player in that game on Steam.',
        rate='Could not join: too many tries in a short time. Wait a moment and try again.',
        other='Could not join: Steam response %d.'},
    -- The join popups (online/session/join.lua): the host's question (title, desc, left, accept and deny when SB's own
    -- words are missing) and the joiner's wait (wait_title with host when the host's name is empty, wait_desc,
    -- wait_left, close when SB's Close is missing).
    ask={title='%s wants to join',someone='A player',accept='Accept',deny='Deny',
        desc='They wait for your answer before they enter your game.',left='Declined in %d s if you do not answer.',
        wait_title="Waiting for %s's answer",host='the host',wait_desc='Close cancels your request to join.',
        wait_left='The host has %d s left to answer.',queue='Players waiting after this one: %d.',close='Close'},
    -- The question at the title (online/saves/saves.lua) and its notices.
    saves={title='COOP SAVES',new='Play coop on copies of your saves?',
        new_about='SBO copies your saves to separate coop files, and Continue and Load Game then use those '
            ..'copies. Your own saves are not changed.',
        invite="Your friend's invite waits until your save loads.",
        old='Play coop on your coop saves?',
        old_about='Continue and Load Game then use your coop copies. Your own saves are not changed.',
        convert='Convert and play coop',play='Play coop',solo='Play solo normally',later='Decide later',
        always="Don't ask again",always_value='Always coop',
        switching='Switching to the coop saves.',copying='Making the coop copies: step %d of %d.',
        failed='The coop saves could not be switched on. Your own saves were not changed.',
        see_log='sbo-link.log says why',
        on='Coop saves on: you play coop copies of your saves. Your own saves are not changed.',
        off='Coop saves off for this load: %s. You play your own saves.',
        build='Coop saves are off: SBO does not support this version of the game. You play your own saves '
            ..'until SBO is updated.',
        -- The manual coop slot's digit, twice.
        manual='Coop now plays StellarBladeCoop0%s.sav. With the game closed, you can move StellarCoopSlot.txt out of '
            ..'the save folder, and StellarBladeSave0%s.sav unless you played it after that copy was made.'},
    -- The status line (core/link.lua's summary(): under the menu, and the status key's notice); %s: her Steam name, or
    -- friend.
    summary={stopped='Coop: the Steam link stopped; sbo status says why.',waiting='Coop: waiting for Steam.',
        held='Coop: invite held until your save has loaded.',rejoin="Coop: rejoining your friend's game (try %s/3).",
        none='Coop: not in a session.',alone='Coop: hosting, no friend yet.',connecting='Coop: %s is connecting.',
        friend='your friend',hosting='Coop: hosting %s.',guest="Coop: in %s's game.",paused=' Paused by %s.',
        lost=' Connection lost.'},
    -- Why the menu key did not open the menu (ui/kit/menu.lua).
    refused={off='The SBO menu is off (the UI stopped, see UE4SS.log): use the sbo commands.',
        world='The SBO menu opens in the game world only.',
        paused='The SBO menu does not open while the game is paused or shows a menu.'},
    -- The ghost's notices (online/partner/puppet.lua): her name, her map, yours.
    ghost={failed='Ghost failed 3 times: the reason is in UE4SS.log.',away='%s is in %s, you are in %s.',
        mods='%s wears parts from mods your game cannot load: %s. They show on the base suit or are left out.',
        aside='The game crashed last time while the ghost used the mod asset %s. It stays off the ghost until sbo cns '
            ..'reset.'},
    -- UE4SS-settings.ini's notices (main.lua, core/ue4ss_settings.lua): HookBeginPlay or bUseUObjectArrayCache on.
    ue4ss={hook='In UE4SS-settings.ini, HookBeginPlay is on: Stellar Blade can crash when EVE lets go of a movable '
            ..'crate. Set it to 0 (the SBO UE4SS 4.0 value).',
        cache='In UE4SS-settings.ini, bUseUObjectArrayCache is on: it can cause stutter and crashes at startup. Set it '
            ..'to false (the SBO UE4SS 4.0 value).'},
    -- The notice when a session starts with weather=off or daynight=off (world/weather/weather.lua): both stay on.
    -- toxic: the notice when a toxic storm starts where she is (world/weather/toxic/toxic.lua). forecast: the Online
    -- page's forecast section (world/weather/ui/forecast.lua): its header, the kinds and regions, a spell (kind, start,
    -- end), a running one (kind, end), calm (no spell in 2 hours). arrive and soon: the Xion notices
    -- (world/weather/ui/notice.lua): at an arrival (a spell or calm), 10 minutes before a spell (kind, start).
    weather={lock='Weather and day/night stay on in a Coop session.',
        toxic='Toxic storm. Get under a roof.',
        forecast='Weather forecast',
        kinds={rain='Rain',storm='Storm',snow='Snow',sand='Sandstorm',toxic='Toxic storm',wind='Wind'},
        regions={wasteland='Wasteland',desert='Great Desert',eidos7='Eidos 7',eidos9='Eidos 9',xion='Xion',matrix11='Matrix 11',spire4='Spire 4',nikke='NIKKE',matrix13='Matrix XIII',halls='SBO lobby'},
        spell='%s %s to %s',now='%s until %s',calm='Clear for 2 hours',
        arrive='Weather in Xion: %s.',soon='%s in Xion at %s.'},
    -- The notice for a module that failed to load (main/loader.lua), said once by main/pass.lua: %s is its name in
    -- modules, which holds one for each module of main.lua's list.
    module_off='%s is off until the mod reloads: it failed to load. UE4SS.log says why.',
    modules={['online.partner']='The ghost',['online.modes.nightop']='Night Operation',['fight.bosses']='Cut enemies',
        ['online.group']='Group play',['online.modes.race']='Doro races',['eve']="EVE's cut moves",
        ['story.scenes']='Cut scenes',['world.maps.matrix13']='Matrix XIII',['online.session']='Coop sessions',
        ['online.photo']='Synced photo mode',['fight.enemies']='Shared enemies',['story.quests']='Shared quests',
        ['world.objects']='Shared world',['story.together']='Story together',['online.lobby']='The SBO lobby',
        ['vehicles.bike']='The bike',['world.daynight']='Day and night',['world.weather']='Weather',['cutmenus']='Cut menus',
        ['online.saves']='Coop saves',
        ['world.teamshop']='Team shop',['fight.gunmode']='Gun mode',['online.modes.scoreattack']='Score attack',
        ['online.modes.fishing']='Fishing tournament',['online.modes.photohunt']='Photo hunt',
        ['world.maps.sboxion']='SBO Xion',['world.maps.outlands']='Outlands',['closet']='Stellar Closet',
        ['characters']='Characters',['world.xionlift']='Xion lift',
        ['online.auth']='SBO sign-in',['online.mmo']='Shared world',['online.staff']='Staff tools',
        ['online.modes.sp']='Survival Protocol',['fight.tiers']='World tiers',['world.raids']='Raid bosses',
        ['fight.scaling']='Enemy scaling',
        ['online.entry']='Online entry',['online.tour']="Lily's guide",['fight.classes']='Classes',
        ['story.escalation']='Difficulty',
        ['story.replay']='Story replay',
        ['fight.density']='Enemy density',
        ['story.adam']='Adam',
        ['world.areas']='Areas',['world.markers']='Quest markers',['world.mapmarks']='Map marks',
        ['world.residents']="Xion's residents",
        ['online.notices']='Announcements and notices',
        ['online.presence']='Presence'},
    -- The shared enemies' notices (main.lua): on, off, stopped, and what keeps sbo fight on from sharing (%s: her
    -- name). The title question's buttons are saves.convert and saves.play.
    fight={on='Shared enemies on: %d enemies linked.',one='Shared enemies on: 1 enemy linked.',
        scale="Enemy HP %d %%, balance %d %% (the host's setting).",
        off='Shared enemies off. sbo-link.log says why.',
        stopped='Shared enemies stopped until the game restarts. sbo-link.log says why.',friend='your friend',
        you='Shared enemies need a coop save, not your own. Quit to the title screen, choose Convert and play coop '
            ..'(or Play coop), then Continue or load the same slot.',
        you_manual='Shared enemies need a coop save, not your own. With the coop copies off, only the manual coop '
            ..'slot counts (see INSTALL.md).',
        her_save='Shared enemies wait: %s plays their own save. They can switch at the title screen with Convert and '
            ..'play coop (or Play coop).',
        her_off='Shared enemies wait: %s has them off (SBO menu, Settings, Combat).',
        her_stopped="Shared enemies stopped for this run in %s's game. Their sbo-link.log says why.",
        map='Shared enemies wait until you and %s are on the same map.',
        maxhp="Shared enemies: some enemies have another max HP in %s's game (another difficulty or New Game+). They "
            ..'stay unshared.',
        spectate='You are down. Watching %s. You get up when the boss falls or reaches its next phase.',
        watching='%s is down and watching.',
        qte_you='QTE for you.',
        qte_other='QTE for %s.',
        qte_missed='%s failed the QTE. QTE for you.',
        finisher='%s finishes the boss.',
        host_down='Shared enemies: %s is down. If they respawn at a camp, the enemies you share go back to full '
            ..'health.',
        paks='%s loads other .pak mods than you (%d there, %d here). Enemies that differ stay unshared.',
        mods_missing="%s uses mods you don't have: %s. Parts of their outfit from them look different here.",
        mods_other='%s uses other versions of mods you have: %s. Parts of their outfit from them may look different '
            ..'here.'},
    -- The DLC notice (main.lua, T.dlcs): the DLCs she has and you lack (theirs), those you have and she lacks (yours);
    -- %s: her name, then the DLCs' names.
    dlc={theirs="%s has DLCs you don't have: %s.",yours="You have DLCs %s doesn't have: %s."},
    -- The New Game+ notice (main.lua, T.cycle): %s her name, her cycle, her difficulty, your cycle, your difficulty.
    cycle={notice='%s is on %s (%s); you are on %s (%s). Enemies with another max HP stay unshared.',
        their_first='their first playthrough',your_first='your first playthrough',plus='New Game+ %d',
        normal='Normal',story='Story',hard='Hard'},
    -- Same place's notices (main.lua): how many enemies it moves, and why it went off (off with host or stopped; %s
    -- in host: her name, or fight.friend).
    pilot={on='Same place: %d enemies piloted.',one='Same place: 1 enemy piloted.',off='Same place off: %s',
        host="%s's game turned it off.",stopped='stopped by an error until the game restarts. sbo-link.log says why.'},
    -- Same spawns' notices (main.lua): on, in the host's words or the guest's, stopped by same place's error, and
    -- enemies that differ between the two games (%s: her name, or fight.friend).
    spawns={host='Same spawns on: where you and %s stand within 100 m of each other in one zone, their game holds '
            ..'the same common enemies as yours.',
        guest='Same spawns on: where you and %s stand within 100 m of each other in one zone, your game holds the '
            ..'same common enemies as theirs.',
        stopped='Same spawns stopped by an error until the game restarts. sbo-link.log says why.',
        differ="Same spawns: some enemies differ between your game and %s's (other .pak mods or fight_chars) and "
            ..'stay as they are. sbo-link.log names them.'},
    -- Camp rests in a shared area, as the guest (main.lua): the host's rest reset the area in their game, or ours
    -- reset our own only. The revive by the friend (online/group/group.lua): she is down near us, we are down and she
    -- can revive us, she revived us, we revived her; and our game waiting while the host watches a cutscene. (%s: her
    -- name, or fight.friend.) The return after our death: the offer and always's notice (her name, follow_key). A
    -- member in a solo area (her name, then one of places by the zone type) and back from it (her name). A member's
    -- camp rest (online/group/group.lua, %s: her name, or someone): it reset this area in our game, or did not while we
    -- were busy for a minute; then the stop after too many resets. In a Survival Protocol run: the wait and her down
    -- with the bleed-out's seconds left (her name, then the seconds). Then the end of the bleed-out.
    group={rest="Enemies are back: the area reset in %s's game.",
        rest_guest="Shared area: only %s's camp rest brings its enemies back.",
        down='%s is down. Stand next to them for 3 s to revive them.',
        wait='%s can revive you: wait, or respawn at a camp.',
        wait_xion="%s can revive you. Otherwise you get up here in %d s.",
        wait_sp="%s can revive you in the next %d s.",
        down_sp="%s is down: %d s left. Stand next to them for 3 s to revive them.",
        bled="No revive now: you get up when the next wave starts.",
        revived='Revived by %s.',
        you_revived='You revived %s.',
        cutscene='%s is watching a cutscene. Your game waits until it ends.',
        back='%s is alive. Press %s to go back to them.',
        back_auto='Going back to %s in 5 s. Press %s to stay.',
        solo='%s is in %s. Online play waits until they are back.',
        places={training='the training room',spirit='the Matrix 11 demo room',test='a test zone',
            boss='a Boss Challenge',nikke='a NIKKE stage'},
        solo_back='%s is back.',
        rested='%s rested at a camp. The enemies of this area are back.',
        rest_skipped='%s rested at a camp. This area did not reset in your game: you were busy for a minute.',
        rest_stopped="Other players' camp rests no longer reset your area until the game restarts. UE4SS.log says why.",
        someone='A player'},
    -- The follow (online/group/travel.lua), the guest's: the offer when the host is on another map or far on hers (%s:
    -- her name, her map, follow_key), always's notice (her name, follow_key), the travel taken, no camp found, a
    -- guard of the moment, the host's last ground point missing or too old (her name), and the native part's refusal
    -- or a warp that never started. The function wheel's Warp to last camp (camp): going, a guest's press refused
    -- (the host leads), not a coop save, no camp to warp to.
    travel={offer='%s is in %s. Press %s to travel to them.',
        auto='Following %s in 5 s. Press %s to stay.',going='Travelling to %s.',
        none='No camp you have found is near %s.',busy='You cannot travel now. Try again in a moment.',
        air='%s is not on solid ground. Try again in a moment.',
        noxion="SBO Xion is not ready on this PC: you cannot follow %s there.",
        failed='The travel did not start. UE4SS.log says why.',
        camp='Warp to last camp',camp_going='Warping to your last camp.',
        camp_guest='The host leads the Coop session. Only the host can warp to the last camp.',
        camp_coop='Warp to last camp works on a coop save only.',
        camp_none='No camp to warp to yet. Rest at a camp first.'},
    -- The parked bike (vehicles/bike/ride.lua): a mount refused with the bike's distance and side from her camera (%d
    -- metres, then one of the four side words), refused before it is back on her map (2 s after her arrival) or while
    -- it is on another (%s: the map's name); the prompt once she comes within reach of it (%s: bike_key). At a Xion
    -- camp the paid fetch (vehicles/bike/fetch.lua): its offer after the far or another-map refusal (%s: bike_key, %d:
    -- the price, %s: the money's name as SB writes it in the game's language, else betacrystal), the payment under way
    -- and paid (the price, the name), too little money (the name, the price, then her count) and a failure.
    bike={far='Your bike is %d m away, %s.',ahead='ahead of you',behind='behind you',left='to your left',
        right='to your right',not_back='Your bike is not back yet.',other_map='Your bike is on another map: %s.',
        prompt='%s: get on the bike',
        offer='Press %s again within 5 s to pay %d %s to bring it here.',
        paying='Paying %d %s for your bike.',paid='Your bike was brought here for %d %s.',
        poor='Not enough %s: %d needed, you carry %d.',
        unpaid='Your bike was not brought here. UE4SS.log says why.'},
    -- sbo gift (cutmenus/mailbox.lua): a send that went (%d, %s: the count and the item's alias); one stopped with the
    -- items still there, with too few of them (the count carried, the alias), with the items maybe gone after the
    -- remove, with the items given back or not given back; a gift back in the inventory; her gift (%s: her name, or
    -- friend), or one to ourselves in sbo loopback; our gift kept by her (the same) or by ourselves, or refused. The
    -- log keeps why.
    gift={sent="Gift sent: %d %s. It waits for your friend's answer.",failed='Gift not sent. UE4SS.log says why.',
        few='Gift not sent: you carry %d %s.',gone='Gift not sent. The items may be gone. UE4SS.log says why.',
        back='Gift not sent. The items came back. UE4SS.log says why.',
        lost='Gift not sent. The items could not be given back. UE4SS.log says why.',
        returned='Gift returned: %d %s are back in your inventory.',
        got='%s sent you %d %s: sbo gift take puts them in your inventory.',
        got_self='You sent yourself %d %s: sbo gift take puts them in your inventory.',kept='%s got your %d %s.',
        kept_self='You got your %d %s.',refused='Gift refused: the %d %s come back. UE4SS.log says why.',
        friend='your friend'},
    -- Gun mode (fight/gunmode/mode.lua): its notices while it is parked for its rebuild (gun_key shows it and does
    -- nothing else) or during an SBO match; one for each refused toggle: the drone aim held, no EVE, a state of hers or
    -- another module that holds her, a start that failed. round, reload and empty go on the reticle's round slot
    -- (fight/gunmode/ammo.lua): the round's name (NIKKE RAPID, a name, kept in every language), the reload, no round
    -- left.
    gun={rebuilding='Gun mode: rebuilding',
        match='Gun mode: not during a match. Rifle hits past 15 m do not count there yet.',
        round='NIKKE RAPID',reload='RELOADING',empty='NO AMMO',
        aim='Gun mode: release the drone aim first.',
        eve='Gun mode: EVE is not in the game world.',
        busy='Gun mode: EVE cannot take the rifle now. UE4SS.log says why.',
        failed='Gun mode: the start failed. UE4SS.log says why.'},
    -- Night Operation's run (online/modes/nightop/run.lua): its card at the top centre (the title, then the countdown,
    -- the wave or the next wave's countdown, each with the time left and the score), its result panel (the heading, the
    -- line under it, the rows) and its notices while the UI is off. success, fail and died are the game's own words,
    -- its StringTable_UI rows UI_Night_OperationSuccess, UI_Night_OperationFail and UI_Night_OperationFail_Des, which
    -- the panel reads from the game when it can; why: what ended a stopped run, by its reason. A run for two linked
    -- players: her card's title with the host's level (title_level, %s: one of levels, each level's word), the host's
    -- card while he waits for her answer, her notice when his countdown starts (%s his name, then his level), his
    -- notice when she cannot join (%s her name, then refuse's word), and whose EVE died (named, so no word agrees with
    -- a player's gender). earned: the points a run gave for the shop (online/modes/nightop/shop.lua), then the player's
    -- total; unpaid: a run's points that could not be credited (UE4SS.log says why).
    -- panel reads from the game when it can; why: what ended a stopped run, by its reason. A challenge (sbo challenge)
    -- uses the same card, panel and end notice, with challenge's words: names, its name, the card's title in place of
    -- night.title and the %s of its notices (start, wave, clear); best, the panel's fifth row, which Night Operation
    -- shows too; record, the line under the heading after a success that wrote a new best; stopped, what ended a
    -- challenge stopped with sbo challenge stop; coop_notice, her notice when the host starts a coop challenge (the
    -- Shooting Range): its name, then his.
    night={title='NIGHT OPERATION',title_level='NIGHT OPERATION (%s)',
        levels={easy='Easy',normal='Normal',hard='Hard',nightmare='Nightmare'},
        starts='STARTS IN %d',wave='WAVE %d/%d',next='NEXT WAVE IN %d',score='SCORE %d',
        success='Operation Successful',fail='Operation Failed',died='All players have died.',time_up='Time is up.',
        why={stop='Stopped with sbo nightop stop.',map='Ended by a map change or a load.',
            left='You were more than 80 m from the start for 10 s.',slot='This save is no longer a coop save.',
            link='A Steam session started during a solo run.',
            mate='Your partner left the run.',lost='The link to your partner was lost.',
            error='Stopped by an error. UE4SS.log says why.'},
        waves='Waves cleared',kills='Kills',points='Score',time='Time',start_notice='Night Operation starts in %d s.',
        wave_notice='Night Operation: wave %d/%d.',clear_notice='Night Operation: wave %d cleared.',
        end_notice='%s: %d/%d waves cleared, %d kills, score %d, time %s.',
        waiting='WAITING FOR PARTNER',coop_notice='%s started Night Operation (%s). It begins in %d s.',
        refused='%s cannot join the run: %s.',refuse={far='more than 50 m from you',map='on another map',
        slot='not on a coop save',busy='already in a run',near='enemies or people within 40 m',
        taken='monsters of an earlier run are still there',none='no answer'},mate_died="Your partner's EVE died.",
        you_died='Your EVE died.',
        earned='Night Operation: +%d points, %d in all.',
        unpaid='Night Operation: the points could not be saved. UE4SS.log says why.',
        booked='Night Operation starts once you leave Xion and no one is within 40 m.',
        host_only='In a Coop session, only the host starts Night Operation.',
        pair_only='Night Operation does not run in a session of more than 2 players.',
        shop_failed='The Night Operation shop could not open. UE4SS.log says why.'},
    challenge={names={swarm='Antlion Swarm',skulls='Skull Squad',gauntlet='Gauntlet',targets='Target Practice',
        range='Shooting Range'},
        best='Best',record='New personal best.',stopped='Stopped with sbo challenge stop.',
        start_notice='%s starts in %d s.',wave_notice='%s: wave %d/%d.',clear_notice='%s: wave %d cleared.',
        coop_notice='%s: %s started the challenge. It begins in %d s.'},
    -- The shared quests' notices (main.lua): on with her, waiting for a coop save, stopped, her side off, and one
    -- per quest note; %s: her name (or fight.friend), the quest's row name, a zone or the quest's number, in that
    -- order where they appear.
    quests={on='Shared quests on with %s.',
        save='Shared quests need a coop save, not your own. They start once you load one.',
        stopped='Shared quests stopped until the game restarts. sbo-quests.log says why.',
        partner_off='%s stopped sharing quests.',
        ahead_host='%s is ahead of you on %s. Nothing is undone; the step stays in their save.',
        ahead_guest='You are ahead of %s on %s. Nothing is undone; the step stays in your save.',
        behind='You are behind %s on %s. Finish it in your own game to share it again.',
        zone="%s's step on %s waits until you reach %s.",
        board='%s is ready: hand it in at your request board.',
        kill='%s waits until you kill its target yourself. sbo quests force %s skips that step.',
        forced='%s: the held step was applied.',
        forced_warp='%s: the held step was applied, and the game moves you for it.',
        not_forced='%s: nothing to force. sbo quests status lists what each quest waits for.'},
    world={on='Shared world on with %s.',
        stopped='Shared world stopped until the game restarts. sbo-link.log says why.'},
    story={on='Story together on with %s.',
        stopped='Story together stopped until the game restarts. sbo-link.log says why.'},
    -- The Doro race's words (online/modes/race/run.lua, ui/hud.lua): its panel, banners and results on the HUD, its
    -- notices (the feed, or the line above EVE), and why a race ended early for you (why), was raced alone (refused:
    -- the host's, her answer) or was not joined (declined: the guest's, the host's track); %s: her name, a track's name
    -- or a key's, in order. A match round's results note (still: the players still racing; best; unranked) and, with
    -- the UI off, our place (placed: ours, of how many). match: the notices of a Doro race round in a match lobby
    -- (online/modes/race/match/game.lua): why we sit out the round, the host's room with no track, the host who left
    -- and a round cancelled before its ranking.
    race={title='DORO RACE',cp='CP %d/%d',lap='LAP %d/%d',pos='POS %d/%d',go='GO!',wrong_way='WRONG WAY',
        missed='MISSED CHECKPOINT %d',finished='FINISHED',dnf='DNF',slot='Your start',waiting='Waiting for %s',
        results='RESULTS',fast='fast run',pause='paused',why={teleport='Moved more than 20 m at once.',
        map='Left the map.',quit='Quit the race.',left='The session ended.',late='Not finished 60 s after the winner.',
        time='Over the 15 min limit.',
        crowd='Doro races do not run in a session of more than 2 players.'},armed='Race ready: walk to your start.',
        armed_guest='%s starts a race: walk to your start.',false_start='False start: back to your start.',
        cancelled='Race cancelled.',out='%s left the race.',refused={map='%s is on another map. You race alone.',
        track='%s could not read the track. You race alone.',save='%s is not on a coop save. You race alone.',
        silent='%s did not answer. You race alone.'},declined={map='%s started a race on another map.',
        track="%s's track could not be read.",save='%s started a race. Races need a coop save.'},
        recording='Recording %s: press %s at each checkpoint.',dropped='Checkpoint %d set.',
        too_close='Too close: 15 m at least between checkpoints.',full='64 checkpoints already: save the track.',
        other_map='This track is on another map.',
        saved='Track %s saved, %d checkpoints.',
        still='Results still to come: %d.',best='New personal best.',unranked='Not ranked.',
        placed='Doro race: you placed %d of %d.',
        match={off="Doro races are off in the SBO menu's Settings: you sit out this round.",
            bike='Get off the bike to race in the next round.',
            seat='Get up from your seat to race in the next round.',
            night='A Night Operation run is on: you sit out this round.',
            save='Doro races need a coop save: you sit out this round.',
            room='You are not in the waiting room: you sit out this round.',
            fence='The track runs outside this room: you sit out this round.',
            map='The track is on another map: you sit out this round.',
            busy='You are recording a track or testing the drive: you sit out this round.',
            refused='Your game could not start the race: you sit out this round. UE4SS.log says why.',
            track='The track did not arrive whole: you sit out this round.',
            notrack='No track here: record one in this room with sbo race record.',
            host_left='The host left. This round has no ranking.',cancelled='The round was cancelled.'}},
    -- The SBO lobby's notices (online/lobby/sbo.lua): the coop save before the entry, why an entry is refused (no),
    -- and what failed (fail). nightop and boss use the game's own name for each mode in each language, its
    -- StringTable_UI rows UI_Night and UI_BossRush_Title.
    sbo={saving='Saving the coop game. Leaving the lobby brings you back here.',
        no={coop='The PvP lobby needs coop saves (saves=coop).',
            lobby='The PvP lobby is off (sbo_lobby=off in sbo-settings.txt).',steam='Steam is not ready.',
            partner='End the Coop session first.',fight='Not during a fight.',
            nightop='Not during a Night Operation run.',busy='Not now: the game is loading or travelling.',
            save='The game cannot save here.',boss='Not during a Boss Challenge.',
            queue='The game is saving. Try again in a moment.',
            record='An SBO session is still open. Quit to the title to restore the coop save.',
            hall='Left the match: its lobby map is missing or a different version here.'},
        fail={save='The game did not save. Nothing changed.',warp='The lobby did not load. Nothing changed.',
            leave='Could not go back to Xion. Quit to the title: the coop save is restored there.'}},
    -- The lobby menu (mockup B, online/lobby/ui/lobby.lua): its sub and page lines, a mode's name and line (desc), the
    -- rows (more and its tag for the modes not built yet), the status line under them, the members box and the waiting
    -- room's notice (room, %s: the menu key); the settings (mockup C): tabs, each setting's title (set; arena waits for
    -- stage 4) and value (val; race_ranking: the Doro race's ranking); the Leave question (pop). Outside English and
    -- French, Settings, Cancel, Difficulty, Equipment and Change are the game's own StringTable_UI words
    -- (UI_Lobby_Options, UI_Cancel, UI_Setting_GamePlay_Mode, UI_Equipment, UI_Setting_Rolling), and Search, Start and
    -- Normal Mode (UI_Interaction_T_Search, UI_BossRush_Start, UI_NormalMode) where the game's word means the same thing
    -- there.
    lobby={sub='PvP LOBBY · SBO',page='LOBBY · SBO',mode={race='Doro race',
            scoreattack='Score attack',
            ffa='Free-for-all'},
        desc={
            race='2 to 8 players race as Doros on the same track. The shortest time wins.',
            scoreattack='2 to 8 players play the same challenge at once. The best score wins, then the shortest time.',
            ffa='2 to 8 players. First to 20 kills, or the best score after 10 minutes. You respawn after 4 s.',
            more='More modes come in later versions.'},row={track='Track',
            challenge='Challenge',
            search='Search',cancel='Cancel',private='Private match',
            code='Code %s',join_code='Join with a code',room='Waiting room',settings='Settings',leave='Leave',
            more='More modes'},tag={picked='picked',
            soon='soon'},status={idle='Pick a mode, then Search.',searching='Searching…',
            open='In the lobby, %d of %d',full='Lobby full, %d of %d',start='Starting in %d s',
            private='Private match, %d of %d',created='No lobby found. Yours is open.',copied='Code copied.'},
        members='Members',count='%d of %d',you='you',host='host',connecting='connecting…',lost='lost',
        empty='No lobby yet. Search finds one or opens one.',empty_search='Looking for a public lobby of this mode.',
        hint={change='Change',tabs='Tabs'},room='Lobby menu: %s',tab={match='MATCH',sbo='SBO'},
        head={lobby='LOBBY'},set={track='Track',
            challenge='Challenge',ranking='Ranking',
            damage='Damage between players',
            room='Map',hour='Hour',players='Players',finish='End',tie='Tie',respawn='Respawn',
            protection='Spawn protection',difficulty='Difficulty',equipment='Equipment',arena='Arena',start='Start',
            lobby='Lobby',version='Version',mute='Mute %s'},val={
            race_ranking='Shortest time, ties within 0.01 s',
            ranking='Best score, then shortest time',
            damage='None',host_pick="Host's pick",
            random='Random',clock='Shared clock',hour='%s:00',
            players='2 to 8',finish='20 kills or 10 min',
            tie='Sudden death, 60 s at most',respawn='4 s',protection='6 s, ends when you attack',
            difficulty='Normal for everyone',equipment='The same for everyone',
            start='10 s from 2 players, 5 s when full',public='Public',private='Private, code %s',
            version='%s, protocol %d'},pop={leave_title='LEAVE THE LOBBY',
            leave='Go back to Xion? You return where you talked to the recruiter.'}},
    -- Find a session (online/session/ui/sessions.lua): the Select and Refresh hints, the host's revive rule as the
    -- joiner reads it, the status line, the friend mark, the version in the details (protocol, game build) and the
    -- footer with ours.
    sessions={ask='Ask to join',refresh='Refresh',empty='No open session.',
        revive='You can revive the host',
        failed='The search failed. Refresh to try again.',idle='Press Refresh to search.',
        wait='You can search again in %d s.',friend='Steam friend',version='Protocol %s, game build %s',
        footer='Your version: protocol %s, game build %s. Sessions of other versions are not listed.'},
    -- Create a session (online/session/ui/create.lua): its page title, the rules header, the Start row, why a locked
    -- row cannot change and Who can join's value explained in the right pane.
    create={title='Create a session',rules='SESSION RULES',start='Start',
        locked='sbo-settings.txt cannot be read: this setting cannot change now.',
        who={public='Listed in Find a session for players of your version. Players who are not your Steam friends ask '
            ..'to join.',
            friends='Only your Steam friends can join. They find it in Find a session or in Steam.',
            invitation='Not listed. Players join with a Steam invite or your join code.',
            closed='Nobody can join, not even with an invite or a code.'}},
    -- Score attack (online/modes/scoreattack/ui/board.lua, game.lua): the in-round board's wave and end words (ending:
    -- win, time, dead, stop); the result panel's line under its heading (mine: the end word, the score, the time); its
    -- note (waiting, unranked; the record line is challenge.record); why a round ends without a ranking (host_left,
    -- cancelled); why a player sits out a round (out: off, bike, night, room, refused). With the UI off: her run's end
    -- (end_notice: the challenge, the end word, the score, the time) and her place (placed: hers, of how many).
    scoreattack={wave='Wave %d/%d',ending={win='Cleared',time='Time up',dead='Died',stop='Stopped'},
        mine='%s · score %d · %s',
        waiting='Results still to come: %d.',
        unranked='Not ranked.',
        host_left='The host left. This round has no ranking.',
        cancelled='The round was cancelled.',
        out={off="Score attack is off in the SBO menu's Settings: you sit out this round.",
            bike='Get off the bike to play the next round.',
            seat='Get up from your seat to play the next round.',
            night='A Night Operation run is on: you sit out this round.',
            room='You are not in the waiting room: you sit out this round.',
            refused='Your game could not start the challenge: you sit out this round. UE4SS.log says why.'},
        end_notice='%s: %s, score %d, time %s.',
        placed='Score attack: you placed %d of %d.'},
    -- The fishing tournament (online/modes/fishing/ui/board.lua): the corner board's title line (head, then the
    -- countdown, the time left or up); the result panel's heading (title), the line under it (mine: our points and
    -- fish), a ranking row's fish and its notes (waiting, unranked, best, norank); the notices: the start (start: the
    -- host's name, the minutes), why a player sits out (out: off, slot, table), why a tournament ends with no ranking
    -- (host_left, cancelled), a reloaded game (reloaded). With the UI off: GO (go: the minutes), each change of our
    -- place and points (standing), our end (end_notice: points, fish), the first three (top: their entries, each
    -- place, name and points, joined by sep) and our place (placed: ours, of how many).
    fishing={head='FISHING',count='Starts in %d',up='Time up',title='Fishing tournament',mine='%d points · %d fish',
        fish='%d fish',waiting="Waiting for the host's ranking.",unranked='Not ranked.',best='New personal best.',
        norank='No ranking came from the host.',start='%s starts a fishing tournament: %d min.',
        out={off="Fishing tournament is off in the SBO menu's Settings.",
            slot='Load a coop save to fish in the tournament.',
            table='Could not read the fish table.'},
        host_left='The host left. This tournament has no ranking.',cancelled='The tournament was cancelled.',
        reloaded='Your game reloaded: your catches no longer count in this tournament.',
        go='Fishing tournament: start fishing. %d min left.',standing='Fishing tournament: place %d, %d points.',
        end_notice='Fishing tournament: time up, %d points, %d fish.',top='Fishing tournament: %s.',entry='%d. %s %d',
        sep=', ',placed='You placed %d of %d.'},
    -- The photo hunt (online/modes/photohunt/ui/board.lua): the card's title line (head, then the countdown, the time
    -- left or up), each target's taker (open, you or her name) and its last line (card: our points and place); the
    -- targets' names (cat, butterfly and fish with the row's number, memory); a world's name with its preposition
    -- (places: Xion, WasteLandA, WasteLandB, other with the alias); the result panel's heading (title), the line under
    -- it (points) and its notes (waiting, unranked, best, norank); the notices: the start (start: the host's name, the
    -- world, the three targets joined by sep, the minutes) and the Camera's after it (camera), a target taken (took:
    -- the taker's name and the target; you_took), why a player sits out (out: off, slot, checks), why our photo checks
    -- stopped (stopped: fault, unpinned, names), why a photo hunt ends with no ranking (host_left, cancelled), a
    -- reloaded game (reloaded), a shot's words for a drawn target once the selfie mode closes (shot: counts, yours,
    -- close with the target; taken with the target and the taker's name). With the UI off: GO (go: the minutes), our
    -- end (end_notice: our points), the first three (top: their entries, each place, name and points, joined by sep)
    -- and our place (placed: ours, of how many). one: card, points and end_notice for 1 point, with no number.
    photohunt={head='PHOTO HUNT',count='Starts in %d',up='Time up',open='open',you='you',card='%d points · place %d',
        cat='Cat %d',butterfly='Butterfly %d',fish='Fish %d',memory='Memory of Xion',
        places={Xion='in Xion',WasteLandA='in the Wasteland',WasteLandB='in the Great Desert',other='in %s'},
        title='Photo hunt',points='%d points',waiting="Waiting for the host's ranking.",unranked='Not ranked.',
        best='New personal best.',norank='No ranking came from the host.',
        start='%s starts a photo hunt %s: %s. %d min.',camera='Use the Camera to take the photos.',
        took='%s took %s.',you_took='You took %s.',
        out={off="Photo hunt is off in the SBO menu's Settings.",
            slot='Load a coop save to play the photo hunt.',
            checks='Photo checks are off in this game.'},
        stopped={fault='Photo checks stopped in this game: restart the game to play.',
            unpinned='Photo checks are off in this game.',
            names="This game does not know this photo hunt's targets: your photos do not count."},
        host_left='The host left. This photo hunt has no ranking.',cancelled='The photo hunt was cancelled.',
        reloaded='Your game reloaded: your photos no longer count in this photo hunt.',
        shot={counts='%s counts: 1 point.',yours='%s is yours already.',taken='%s was taken by %s.',
            close='%s was in your photo: get closer, centre it and face it.'},
        one={card='1 point · place %d',points='1 point',end_notice='Photo hunt over: 1 point.'},
        go='Photo hunt: take your photos. %d min left.',end_notice='Photo hunt over: %d points.',
        top='Photo hunt: %s.',entry='%d. %s %d',sep=', ',placed='You placed %d of %d.'},
    -- What Steam and Discord friends see (online/presence/presence.lua): Discord's two lines by mode.
    presence={solo='Solo',coop='Coop',hosting='Hosting',guest='Guest',private='Private session',lobby='In the lobby',
        match='In a match',online='Online'},
    -- The pause menu's Online tab (ui/kit/pause_tab.lua): its word and the notice when the game stays paused.
    pause_tab={tab='Online',stuck='The game stayed paused, so the SBO menu did not open.',
        shop_stuck='The game stayed paused, so the shop did not open.'},
    -- The pause menu's Online page (ui/kit/online_page.lua): the left list's categories and the section headers.
    online_page={cat={sbo='SBO',session='Session',players='Players',world='Shared world',combat='Combat',modes='Game modes',
        controls='Controls',display='Display',others='Other players',photo='Photo mode',saves='Saves',help='Help'},
        sec={presence='Presence',play='Play online',current='This session',hosting='Hosting',members='Members',
        sharing='What is shared',travel='Travel',difficulty='Difficulty',rules='Rules',modes='Modes',
        keyboard='Keyboard and mouse',controller='Controller',features='Features',all='All keys',interface='Interface',
        names='Names',sky='Sky',look='Look',sound='Sound',motion='Motion',chat='Chat',photo='Photo mode',saves='Saves',
        help='Help'}},
    -- The emote wheel (ui/kit/wheel.lua, eve/ui/wheel.lua): its hints, the centre's word while nothing is pointed at
    -- (after StringTable_UI's UI_HUD_Gesture) and why it did not open.
    wheel={title='Social action',release='Release: play',point='Point',next='Next category',
        world='The emote wheel opens in the game world only, with no menu open.',busy='No emote now: EVE is busy.',
        native='The emote wheel needs the native part of this version.',
        off='The emote wheel is off (the UI stopped): use sbo emote.'},
    -- The emote wheel's page and slot names where the game has none (the Cut clips) or gives none (ui_language),
    -- after StringTable_UI's UI_Gesture_Category_* and UI_PhotoMode_Pose_*; left and right: the two waves.
    emote={cats={greetings='Greeting',expression='Expression',orders='Orders',emotion='Emotions',pose='Pose',
        dance='Dance',cut='Cut'},
        left='%s (left)',right='%s (right)',
        names={hello='Wave',salute='Salute',kungfu='Kung fu salute',toast='Toast',clap='Clap',heart='Heart hands',
        thumbsup='Thumbs up',victory='Victory',kiss='Kiss',bringiton='Bring it on',giveme='Give me',hush='Hush',
        reach='Reach',omg='OMG',what='What?',worry='Worry',wish='Wish',wedidit='We did it',charm='Charm',
        confident='Confident',cutie='Cutie',sweetie='Sweetie',squat='Squat',stretch='Stretch',warmup='Warm-up',
        walk='Walk',shutter1='Shutter chance 1',shutter2='Shutter chance 2',shutter3='Shutter chance 3',flow='Flow',
        nataraja='Natarajasana',somersault='Somersault',chariotstruggle='Chariot struggle',
        chariotcounter='Chariot counter',chariotfail='Chariot fail',chariottakedown='Chariot takedown',
        kalitakedown='Kali takedown',kaligrab='Kali grab'}},
    -- The SBO menu's TEST TOOLS pages (eve/ui/tools.lua, cutmenus/ui/devmenu.lua, fight/bosses/ui/viewer.lua).
    tools={done='Asked of the game.',
        eve={fly='Debug flight',slowmo='Slow motion',glide='Glide'},
        dev={title='Developer menu',eve='EVE',enemies='ENEMIES NEAR EVE',panels='PANELS',nodamage='No damage',
        stealth='Hidden from enemies',speed150='Speed x1.5',speed200='Speed x2',attack5='Damage x5 (adds up)',
        attack30='Damage x30 (adds up)',gauges='Beta and Burst refill',tachy='Tachy refills',tachyfull='Fill Tachy',
        heal='Full health',hp1='Health to 1',nolockswitch='Lock-on stays off',enemynodamage='Take no damage',
        enemynoai='Stop acting',enemyimmortal='Cannot die',enemyshield1='Shield to 1',enemybalance1='Balance to 1',
        enemyclear='Clear the enemies',clear='Clear all',devinfo='Developer panel',quest='Quests',
        player='Player info'},
        viewer={title='Cut models',model='Model',part='Part',skin='Skin',show='Show',cam='Free camera',
        remove='Remove',nothing='Nothing shown',leviathan='Leviathan',gardener='Gardener',tendril='Tendril',
        mann='Mann',nier='NieR machine',orcal='Orcal prototype',enya='Enya prototype'}},
    -- Stellar Closet on the pause menu's Equipment page (closet/equip/): its rows and pages (equip), a region page's
    -- label for each closet/slots.lua Slots.MENUS id (tabs), a name for each Slots.LIST slot (slots), a region page's
    -- None row (row), the answers of Clear preview pictures (thumbs) and the reset done. Outfit, pack, piece and morph
    -- names stay as their pack writes them.
    closet={
        -- The Equipment page's rows (closet/equip/rows.lua): the closet's own sorts after
        -- SB's (Custom: only the custom outfits; Stock: only the base-game suits), Reset, the preview picture rows and
        -- the suffix of a stock row SB does not own. no_favs: an empty Favorites page; no_custom: the empty Custom sort.
        equip={no_open='Open the pause menu: Stellar Closet is on its Equipment tab.',
            sorts={custom='Custom',stock='Stock',sb='Default',fav='Favorites'},
            reset='Reset Stellar Closet',no_favs='No favourites yet.',no_custom='No custom outfits to show.',make_thumbs='Make preview pictures',clear_thumbs='Clear preview pictures',stock='(preview only)',
            -- The closet's pages on the Equipment page (closet/equip/page_model.lua).
            global='Global colours',no_tint='This stock outfit has no tint parameter on the body material.',wear='Wear',rename='Rename',delete='Delete',name='Name',
            save='Save',yes='Yes',no='No',
            reset_ask='Reset Stellar Closet? Every closet piece and colour comes off EVE.',
            clear_ask='Clear every preview picture?',delete_ask='Delete %s?',
            -- The Presets page (closet/equip/page_model.lua): its Save row, a preset's Load and Overwrite rows,
            -- the Overwrite question (%s the preset's name) and the line of a preset with a pack removed.
            save_look='Save current look',save_look_line="Saves EVE's whole look as a new preset.",
            load='Load',overwrite='Overwrite with current look',
            overwrite_ask='Overwrite %s with the current look?',missing='Missing pieces',load_failed='This preset did not load. UE4SS.log says why.',
            -- A Base Body row: a base body's name and the parts it can wear (plural, singular).
            parts='%s · %d parts',
            part='%s · %d part',
            -- The Mix and Match grid (closet/equip/page_model.lua): a Base Body row of another skeleton (its body's
            -- name, then the skeleton's), a greyed region's line (nothing_fits_on: after its name), the line after a
            -- body that leaves worn parts off (plural, one) and the grid's title.
            -- EVE's own eyes' row on the Head page (no name of SB's).
            own_eyes="EVE's eyes",
            body_tag='%s · %s body',nothing_fits='Nothing fits this body',nothing_fits_on='%s: %s',base_first='Pick a base body first. The other parts open once one is worn',
            hidden='%d parts hidden',
            hidden_one='1 part hidden',grid_title='Mix and Match',
            -- Base Body's first row: the base body off, the look worn on EVE's own body.
            no_base='No base body',
            -- The Weapons page (closet/equip/page.lua): its title, its first row (SB's own sword) and the line
            -- of a weapon whose mesh did not load.
            weapons_title='Weapons',blood_edge='Blood Edge',
            weapon_failed='This weapon did not load: its pack may be missing a file. UE4SS.log says why.',
            -- Our four tiles (Presets, Head, Body, Weapons) on the Equipment grid in SB's detail panel (closet/equip/
            -- page.lua): the line under each tile (mix: the Body tile's, the Mix and Match page; weapons: the Weapons
            -- tile's, its page of Blood Edge and the installed weapon mods); title a section title above them (closet/equip/buttons.lua), shown by
            -- no layout today (Schizo 5 Dec 2026: no Wardrobe title).
            tiles={title='Wardrobe',presets="Save and load EVE's whole look.",head="Change EVE's face, eyes, piercings and accessories on any body.",weapons="Choose EVE's sword: Blood Edge or an installed weapon mod.",mix='Wear single pieces of different outfits together. In beta.'},
            -- The hint line of the studio camera (closet/equip/page.lua over closet/equip/hints.lua): a key's word after
            -- its glyph (the pad) or its key name (the keyboard); sort: the closet's sort shown (%s its name); colour:
            -- the D-pad Right or Right arrow hint on a highlighted suit row or salon tile (its Colour and options page);
            -- colour_short: the same hint where the line does not fit two rows (Schizo 1 Dec 2026: 'Customize').
            -- camera: the Camera/Lighting mode's name; move: the keys, Shift + right drag and Square held with the
            -- right stick (the pad's glyphs before it) that move the light around her in it. rotate: the right stick's
            -- turn in it, shown as rotate/zoom (Y zooms); pan: LT held with the right stick there too; bright_hold:
            -- Square held with a trigger press (the Square glyph before it). save_preset:
            -- the top Equipment screen's Save preset (N, the pad's View); preset_saved: its line after a save (%s the
            -- preset's name). fav: a region piece's favourite mark (G, R3); preview: Make preview on a row of ours;
            -- snap and cancel: its framing mode's picture and way out. sorts.fav: a region page's Favorites sort.
            -- apply: the Colour & options page's Apply (Y, F): its piece worn with the options shown.
            hints={search='Search',search_box='Search outfits',sub='Category',colour='Colour & options',colour_short='Customize',camera='Camera/Lighting',pan='Pan/Height',light='Light',bright='Brightness',reset='Reset',leave='Leave',sort='Sort: %s',
                zoom='Zoom',rotate='Rotate',bright_hold='Hold + triggers: Brightness',move='Move light',
                save_preset='Save preset',preset_saved='%s saved',
                fav='Favorite',preview='Make preview',snap='Take picture',cancel='Cancel',select='Select',back='Back',
                letter='Change letter',value='Change value',apply='Apply'}},
        tabs={presets='Presets',head='Head',weapons='Weapons',base='Base Body',torso='Torso',arms='Arms',hips='Hips',intimate='Intimate',legs='Legs',body='Skin & Shape',tile_body='Body',mix='Mix and Match (Beta)'},
        slots={Face='Face',Hair='Hair',Ponytail='Ponytail',Ears='Ears',Eyes='Eyes',Makeup='Makeup',
            FaceTattoo='Face tattoo',HairAccessory='Hair accessory',Headwear='Headwear',Mask='Mask',Glasses='Glasses',
            EarringL='Earring L',EarringR='Earring R',BrowPiercing='Eyebrow piercing',NosePiercing='Nose piercing',
            SeptumPiercing='Septum piercing',LipPiercing='Lip piercing',TonguePiercing='Tongue piercing',
            TattooChest='Chest tattoo',TattooStomach='Stomach tattoo',TattooBack='Back tattoo',
            TattooShoulders='Shoulder tattoo',UndergarmentTop='Bra',Chest='Top',Outerwear='Jacket',Cape='Cape',
            Collar='Collar',Necklace='Necklace',ChestHardware='Harness',NippleL='Nipple piercing L',
            NippleR='Nipple piercing R',Navel='Navel piercing',
            TattooUpperArm='Upper arm tattoo',TattooForearm='Forearm tattoo',TattooHand='Hand tattoo',
            Fingernails='Fingernails',Gloves='Gloves',Sleeves='Sleeves',BraceletL='Bracelet L',BraceletR='Bracelet R',
            Rings='Rings',Armbands='Armbands',
            TattooHips='Hip tattoo',TattooLowerBack='Lower back tattoo',TattooButt='Buttocks tattoo',
            UndergarmentBottom='Underwear',Pants='Bottoms',Belt='Belt',Garter='Garter',
            PubicHair='Pubic hair',Anus='Anus',TattooPubic='Pubic tattoo',ClitPiercing='Clit piercing',
            LabiaPiercing='Labia piercing',AnalPlug='Anal plug',
            TattooThigh='Thigh tattoo',TattooCalf='Calf tattoo',TattooFoot='Foot tattoo',Toenails='Toenails',
            Legs='Legwear',Shoes='Shoes',ThighStraps='Thigh straps',AnkletL='Anklet L',AnkletR='Anklet R',
            BaseBody='Body',SkinSuit='Skin suit',SkinTone='Skin tone',TanLines='Tan lines',SkinShine='Skin shine',
            Dermal='Body glow',TattooFull='Full-body tattoo',Weapon='Weapon',FullOutfit='Full outfit',DecalChest='Chest decal',DecalButt='Buttocks decal',DecalPubic='Pubic decal',BridgePiercing='Bridge piercing'},
        -- The body families of base bodies and pieces (closet/fits.lua's Body; eve: EVE's own body).
        families={eve='EVE',peakform='Peak Form',horsen='Horsen',p_series='P Series',minervha='Minervha',
            ripped='Ripped Shirt',muse='Muse'},
        subs={hair='Hair',face='Face & Makeup',eyes='Eyes',piercings='Piercings',accessories='Accessories',clothing='Clothing',tattoos='Tattoos & Decals',decals='Decals',skin='Skin',shape='Shape'},
        row={none='None'},
        -- The notice on a pack face not built on EVE's skeleton (closet/head/wear.lua).
        head={face_rig="This face is not built on EVE's skeleton, so it may not move."},
        -- A preset with no name (the Presets page, closet/equip/page_model.lua).
        presets={name='Preset %d'},
        -- An outfit's rows on the Colour and options page (closet/equip/page_model.lua over closet/options.lua): the
        -- Variant row, a piece's value, the Other section, a hair's Parts section, a control row's kind and the title
        -- of one whose name differs from its piece's (the kind, then the name), the Shape section, the Reset this
        -- outfit row, a colour's Pack colour value and the Custom colour's channel rows.
        options={variant='Variant',on='On',off='Off',other='Other',parts='Parts',part='Part %d',part_named='Part %d (%s)',
            kinds={finish='Finish',colour='Colour',number='Number'},named='%s: %s',
            shape='Shape',reset='Reset this outfit',pack='Pack colour',channels={r='Red',g='Green',b='Blue',a='Alpha'}},
        -- The notices of the Preview picture (P or View held, closet/thumbs.lua's snap from the studio camera): a
        -- picture taken, no whole outfit worn and a failure.
        picture={saved='Preview picture saved for %s.',
            none='Wear one whole outfit first: a preview picture shows one outfit.',
            failed='The preview picture could not be taken. UE4SS.log says why.'},
        -- The Global colours section (closet/colour.lua): each role's row and each swatch's name.
        colour={roles={primary='Primary',secondary='Secondary',accent='Accent',glow='Glow'},
            swatches={off='Off',white='White',black='Black',charcoal='Charcoal',silver='Silver',gold='Gold',
                crimson='Crimson',wine='Wine',rose='Rose',violet='Violet',navy='Navy',azure='Azure',teal='Teal',
                emerald='Emerald',sand='Sand'}},
        -- The Shape page's rows (closet/shape.lua): a value in percent.
        shape={value='%d%%'},
        thumbs={cleared='Every preview picture is deleted.',
            busy='Preview pictures are being made. Clear them once that is done.',
            failed='The preview pictures could not be deleted. UE4SS.log says why.'},
        reset_done='Stellar Closet is reset. EVE wears her own look.'},
    -- The Xion lift (world/xionlift/lift.lua): its notices; failed when the cabin went back, arrival when the lift
    -- could not bring EVE to its cabin after the map change.
    -- sbo character (characters/front.lua): its answers on screen; %s is a character's name or the roster.
    characters={on='%s is on. sbo character off brings EVE back.',off='%s is off. EVE\'s own look is back.',
        none='No character is worn.',list='Characters: %s.',
        wear_on='Take off the sbo wear suit first: sbo wear off suit.',
        cutscene='Wait for the cutscene to end, then try again.',no_eve='EVE is not in the world yet.',
        missing='%s is missing on this PC.',failed='EVE could not play as %s.',
        no_link='sbo character needs the Steam link.',use='Use: sbo character [name [mix]|off|list]',
        closet_aside='The Stellar Closet look is set aside. sbo character off brings it back.',
        closet_back='The Stellar Closet look is back.',
        closet_lost='The Stellar Closet look could not come back now. sbo character off tries again.',
        closet_stuck='The Stellar Closet look could not be set aside. Use sbo closet off first.',said='%s',
        own_save='Characters play on the coop save only. Load a coop save, then pick again.',
        mix='%s mix works in Online only. Pick the character without mix.',
        dlc='%s needs the %s DLC.',
        -- The character creator (characters/ui/creator_view.lua): its tabs, list, right pane and Identity tab.
        creator={
            dlc='Needs the %s DLC.',
            id_label='SBO ID (once, permanent)',id_warn='You choose it once. It can never be changed.',
            id_free='This ID is free. It can never be changed.',name_label='Character name',
            name_note='Free: other players may have the same name.',sbo_id='SBO ID',char_name='Name',
            title_note='Other players see the character name above your head. The SBO ID shows on your profile and '
                ..'in friends lists.',
            outfit='Outfit',slot_row='Slot',
            identity='Identity',character='Character',confirm='Confirm',user='Username: %s',name='Username',
            head='Characters',base='Default outfit',size='Size',height='%d.%02d m',yes='Yes',
            no='No',outfits='Outfits',online='Online',
            note='Other players see you with this character. You can change it later from the Online page of the pause menu.',
            hint='Your SBO name',steam='Steam name: %s',signin='Your SBO name comes with the SBO sign-in.',
            checking='Checking the name...',keep='Keep this choice?',
            change='Opens the character creator on its Character tab once the pause menu closes.',
            later="The character creator cannot open now. Try again once EVE is free to move in the game world.",
            no_stage="This map has no stage for the character creator. It opens on the next map.",
            busy="The character creator's stage is busy. Try again in a moment.",
            stuck="The character creator's view stayed on. Open and close the game menu to get the game view back."}},
    entry={places={wasteland='Wasteland',desert='Great Desert',eidos7='Eidos 7',eidos9='Eidos 9',xion='Xion',matrix11='Matrix 11',spire4='Spire 4',nikke='NIKKE',matrix13='Matrix XIII',halls='SBO lobby'},
        connect_sub='Reading your characters',who='SBO ID: %s · %d slots',level_short='Lv. %d',
        create_sub='Create a character',deleted_tag='Deleted',restore_by='restore before %s',level_row='Level',
        play_row='Play time',place_row='Last place',login_row='Last login',
        play_about='Play loads this character and takes you to its last place.',deleted_row='Deleted on',
        until_row='Restorable until',deletion='Deletion',
        deletion_about='After this date, %s and everything this character owns online are erased for good.',
        del_key='Del',no_map='The Online map is missing from this SBO install. Install SBO again with its assets.',
        creator_off='The character creator cannot open. UE4SS.log says why.',
        online='Online',later='Online opens in a later build of SBO.',
        connecting='Connecting to the SBO server...',down='The SBO server does not answer. Solo play is open.',
        world_closed='The online world is closed for now. Try again in a minute.',
        solo_open='Solo play stays open.',update='This build of SBO is too old for the server. Update SBO.',
        server_error='The SBO server had an error. Try again later.',
        local_only='Online needs the SBO sign-in. For now only the test build has it.',
        failed='Online could not load your character. UE4SS.log and sbo-link.log say why.',loading='Loading %s...',
        retry='Try again',back='Back',play='Play',delete='Delete',restore='Restore',create='Create',
        character='Character',
        id_taken='Another player already has this ID.',id_bad='This ID is not allowed.',
        name_sanction='A name sanction holds on this account: you cannot choose an SBO ID until staff lift it.',
        slots_title='Characters',empty='Empty slot',level='Level %d',play_time='%d h %02d min',
        none='-',
        purging='Being deleted for good: it can no longer be restored.',
        slot_taken='This slot already holds a character.',purged='This character is deleted for good.',
        create_about='Choose a name and a character. Other players see the name above your head.',
        bad_name='This name is not allowed.',bad_model='This character is not available.',
        delete_title='Delete %s',
        delete_about='Type the name %s to delete this character. You can restore it for 7 days.',
        name_differs='The name does not match.',
        equip_refused='The SBO server did not take this outfit piece. Other players see the outfit it holds.'},
    lift={placed='Lift placed here.',removed='Lift removed.',
        no_bottom='The lift has no end in SBO Xion yet.',
        no_top='The lift has no end in Xion yet.',
        busy='The lift cannot run now.',trigger='Too close to a place the story uses.',
        guest='Only the host places the lift in a Coop session.',
        solo='The lift works on the coop saves only.',
        failed='The lift went back.',
        arrival='The lift could not bring EVE to its cabin.'},
    -- Lily's guide (online/tour/). lily: her name, also the hint at her place. says: her line on screen (her name, the
    -- words). paid: the seeds, the new total. quests: each quest's row, what Lily says when she gives it and the row's
    -- detail line.
    tour={title="Lily's guide",lily='Lily',says='%s: %s',now='NOW',list='QUESTS',done='Done',
        start='Start the guide',resume='Go on with the guide',skip='Skip the guide',
        skip_step='Skip this step',confirm_yes='Yes, skip',confirm_no='No, keep going',
        intro_again='Play the intro again',
        skipped='Skipped. Every quest below can still be played.',
        later='This quest opens later in the guide.',again='That is how it works. Come back any time.',
        finished='That was everything I can show you. The rest is yours.',
        objective={aria='Get a discipline from Lieutenant Aria'},
        skip_line='Skipping this? You can always do it later from my page.',
        reminders={aria='Welcome back. Aria\'s still waiting for you.',
            adam='Welcome back. Adam has a mission ready when you are.',
            social='Welcome back. Want to finish learning the chat? Come find me.',
            opened='Nice work out there! I\'ve added a few more things to show you. Check my page.'},
        intro={lines={
            'There you are! Welcome to SBO Xion. I\'m Lily. I keep things running around here.',
            'Lots of new faces lately. Don\'t worry, I\'ll get you sorted.',
            'That\'s Adam. Well, a hologram of him. When you\'re ready, he puts you in the pod and you live '..
                'one of EVE\'s missions.',
            'And the grumpy lady next to him? Lieutenant Aria. She trains everyone who wants to fight. Talk to her '..
                'first.',
            'She\'s nicer than she looks. A little.',
            'Want a quick look around before you go? It only takes a few minutes.'},
            rows={tour='Show me around',
                later='Later'},
            answers={tour='Great! Follow the markers. I\'ll talk you through it on the radio.',
                later='No problem. Find me if you change your mind.'}},
        stops={vending='This is Kaya\'s shop. She trades Beta Seeds for supplies and outfits. Her prices are fair. Mostly.',
            cabinet='This cabinet runs Survival Protocol. Waves of Naytiba, real rewards. Come back once you\'ve got '..
                'a class.',
            finished='That\'s the tour! Aria\'s waiting. Then Adam has work for you.'},
        quests={
            tour={name='Tour of SBO Xion',
                say='Okay, I\'m on the radio now. Follow the marker.',
                how='Follow the marker to each stop. Lily speaks on the radio when you arrive.'},
            social={name='Talk with other players',
                say='Out here you\'re never really alone. Let me show you how to talk to people. Practise on me, '..
                    'nothing goes out.',
                how='Send a message, switch the chat to Global, start a party, then mute, block and report Lily as practice. Any order.'},
            adam={name='Talk to Adam',
                how='On the SBO menu\'s Modes tab, open Adam and select Talk to Adam.'},
            closet={name='Look into the closet',
                say='Open the closet and try something new. You earned it.',
                how='Open the pause menu and go to its Equipment tab.'},
            wheel={name='Open the function wheel',
                say='Hold the function wheel. Everything you need is one flick away, the SBO menu too.',
                how='Hold %s, or hold D-pad Right on a controller.'},
            gun={name='Bring out the rifle',
                say='Draw your rifle. It\'s a different fight at range.',
                how='Press %s, or tap D-pad Right on a controller.'},
            clerk={name='Visit Survival Protocol',
                say='Now that you\'ve got a class, the Survival Protocol cabinet is worth a try.',
                how='Talk to the clerk in SBO Xion, or open Survival Protocol on the Modes tab.'}}},
    -- SBO Xion's NPCs (world/maps/sboxion/npcs/npcs.lua): says is the line with its speaker (%s the name, %s the
    -- words), then each NPC's name and what it says when EVE comes close.
    xion={wheel='Warp to Xion',no_pak='Warp to Xion needs the zSBO_Xion test pak.',says='%s: %s',repairer='Repairer',
        repairer_hello='If it hums or throws sparks, bring it over. I can usually get it running again.',
        plate_gate_guard='Gate guard',plate_gate_guard_hello='You came down the arch stair? Then you found us.',
        plate_storyteller='Storyteller',plate_storyteller_hello='Before the city was hung here, this was all falling air.',
        plate_porter='Porter',plate_porter_hello='Everything that comes down, comes down that stair.',
        plate_welder='Welder',plate_welder_hello='Stand back from the sparks.',
        plate_stall_keeper_1='Stall keeper',plate_stall_keeper_1_hello='Fresh from the upper streets.',
        plate_stall_keeper_2='Stall keeper',plate_stall_keeper_2_hello='Cells, cable, anything that still works.',
        plate_stall_keeper_3='Cook',plate_stall_keeper_3_hello='Find yourself a seat and I\'ll be right with you.',
        plate_resident_a='Resident',plate_resident_a_hello='Come in if you like. Just keep clear of the dartboard.',
        plate_mechanic='Mechanic',plate_mechanic_hello='Bring me what the upper streets threw away.',
        plate_resident_b='Resident',plate_resident_b_hello='We came down when the stairs were finished.'},
    -- The SBO menu (ui/kit/hub.lua): its tab names, why it does not open (refused).
    hub={closet_desc='Opens the pause menu on the Equipment page.',tabs={online='Online',closet='Closet',shop='Shop',modes='Modes',settings='Settings',help='Help'},
        shop={team='Team shop',night='Night Operation shop',locked='Coop save only'},
        lobby_menu='Lobby menu',
        refused={combat='The SBO menu does not open in combat.',
            cutscene='The SBO menu does not open during a cutscene.',
            photo='The SBO menu does not open in photo mode.',
            busy='The SBO menu does not open while another SBO screen is open.',
            empty='The SBO menu has no tab to show.'}},
    -- The friend picker (ui/kit/friend_picker.lua): Invite a friend in both Online menus.
    picker={title='INVITE A FRIEND',reading='Reading your Steam friends...',empty='No Steam friend is online.',
        sent='Invite sent to %s.',overlay='Invite with the Steam overlay',
        online='Online',busy='Busy',away='Away'},
    -- Survival Protocol's Beta Seeds (online/modes/sp/economy/economy.lua): paid, a run's seeds and the new total;
    -- unpaid, a run's seeds that could not be credited (UE4SS.log says why).
    spseeds={paid='Survival Protocol: +%d Beta Seeds, %d in all.',
        unpaid='Survival Protocol: the Beta Seeds could not be saved. UE4SS.log says why.'},
    -- Survival Protocol's page on the SBO menu's Modes tab (online/modes/sp/ui/page.lua): its headings, a tier's state,
    -- the wallet heading, an offer's state or price, the buy's confirm and done notes. cabinet and vending: the menu's
    -- hint at SP's two spots in SBO Xion (online/modes/sp/xion/spots.lua). open_menu: the page's first row. From title
    -- on: SP's own menu (online/modes/sp/ui/menu.lua): its title and subtitle, its four tabs, its rows and values, the
    -- hint bar's verbs, the rows that say why a tab is empty, its refusals to open.
    -- won_: its win screen after a won run (title, raid subtitle, rows, the tiers it opened, the Return hint, the shop
    -- line, the countdown). won_opened: the notice of a tier it opened when no win screen showed (one notice a tier).
    -- won_done: the notice of a won run that opened no tier when no win screen showed.
    spmenu={jukebox='Jukebox',jukebox_why='Unlocks when you own every Survival Protocol reward. It plays every track anywhere.',
        runs='Runs',shop='Shop',open='Open',locked='Locked',
        locked_why='This tier is locked: clear the one before it in Survival Protocol.',back='Leave the run',
        unavailable='Not available now',seeds='Beta Seeds: %d',
        tier='Tier %d',price='%d Beta Seeds',owned='Owned',no_sale='Not for sale',needs='Needs another reward',
        confirm='Select again within 3 s to buy for %d Beta Seeds.',bought='Bought. It shows after a game restart.',
        restart='Outfits show after a game restart',cabinet='Survival Protocol',vending='Beta Seeds shop',
        no_tier='Survival Protocol lists no tier',
        title='SURVIVAL PROTOCOL',open_menu='Open Survival Protocol',subtitle='Combat simulation',
        tab_protocol='PROTOCOL',tab_rewards='REWARDS',tab_jukebox='JUKEBOX',tab_settings='SETTINGS',
        start='Start run',verb_start='Start',verb_buy='Buy',record='Record',best='Best wave',clears='Clears',
        rewards='Rewards',colourways='Colourways',accessories='Accessories',tracks='Tracks',
        sp_unavailable='Survival Protocol is unavailable',needs_names='Needs %s',
        no_scripts='Survival Protocol\'s scripts are not loaded',no_tracks='No track is unlocked yet',track='Track',
        play='Play',stop='Stop',now_playing='Now playing',status='Status',
        music='Music volume',sounds='SP sounds',quieter='Quieter',normal='Normal',louder='Louder',change='Change',
        refused_off='The Survival Protocol menu needs the SBO UI, which is off (see UE4SS.log).',
        refused_world='The Survival Protocol menu opens in the game world only.',
        refused_paused='The Survival Protocol menu does not open while the game is paused or shows a menu.',
        refused_photo='The Survival Protocol menu does not open in photo mode.',
        refused_cutscene='The Survival Protocol menu does not open during a cutscene.',
        refused_busy='The Survival Protocol menu does not open while another screen holds the input.',
        won_title='PROTOCOL COMPLETE',won_raid='Raid boss defeated',won_waves='Waves survived',
        won_seeds='Beta Seeds earned',won_back='Return to Stellar Blade Online',won_go='Return',
        won_new='New in the shop: %s',
        won_open='Now open',won_opened='Survival Protocol: %s is now open.',won_done='Survival Protocol: protocol complete.',
        won_timer='Back to Stellar Blade Online in %d s'},
    -- World tiers (fight/tiers/tiers.lua): the page's rows (fight/tiers/ui/page.lua): this save's setting and its
    -- notes, the state, the open kills' seeds; the name of the module and of its page; paid, a batch of kills paid
    -- (the seeds, the new total, SP's name of the best kill); cap, the hourly cap of respawned enemies' seeds reached.
    -- why_...: why the state is held or off, or why a row refuses (page.lua's WHY).
    -- The waiting notice (online/modes/sp/ui/notice.lua): the players and the cap are its two numbers. start.pair_only:
    -- sbo sp start's refusal while the host has 2 or more guests linked (online/modes/sp/coop.lua). online: SP in
    -- Online (online/modes/sp/economy/online.lua, run/run.lua): the server's refusal of a run (its word), no answer, a
    -- purchase done (the reward, the Beta Seeds left) or refused (its word), the way back that did not reach SBO Xion.
    sp={notice={open='SP host · open to join (%d/%d)'},start={pair_only='Survival Protocol takes 2 players for now'},online={refused='Survival Protocol: the SBO server refused the run (%s).',
        no_answer='Survival Protocol: the SBO server does not answer. Try again in a moment.',
        bought='Survival Protocol: %s bought. %d Beta Seeds left.',
        buy_refused='Survival Protocol: the SBO server refused the purchase (%s).',
        home='Survival Protocol: EVE did not get back to SBO Xion. Quit to the title and Play again.'}},
    -- Survival Protocol's own menu, HUD and banners (online/modes/sp/legacy/: spmenu.lua, announcer.lua, hazards.lua):
    -- the menu's header tag (an arena code, BETA in the beta), its panels, a tier's detail lines, the reward fanfare, the
    -- invite popup's empty row, the Tachy partner's hint, the loading screen, the modifier and roster heads and the
    -- hazard banners that ui/text names (by SP's slug; the others keep SP's English).
    splegacy={tag='EVE  //  COMBAT SIMULATION  //  %s',beta='%s  //  BETA',subtitle='20 waves.   One life.   No mercy.',
        audio='AUDIO',saved='SAVED AUTOMATICALLY',music_head='MUSIC',music='Music',soon='COMING IN A FUTURE UPDATE',
        collect_row='COLLECT EVERY OTHER REWARD TO UNLOCK  (%d / %d)',beat_row='BEAT %s ONCE TO UNLOCK',
        track_count='TRACK  %d / %d',now='NOW PLAYING:   %s',stopped='-   (stopped)',menu_theme='%s   (menu theme)',
        best='wave %d / 20',teaser1='Coming in the full release.',teaser2='This beta includes Difficulty 1 only.',
        teaser3='Your feedback shapes the rest:',teaser4='see the mod page to send it.',classified='Classified.',
        classified_why='Unlock the difficulties above to learn more.',locked='Locked.',
        collect='Collect every other reward to unlock.',beat='Beat %s once to unlock.',
        collected='Rewards collected:   %d / %d',omega1='Revenants: a 6th tier that blinks behind you',
        omega2='All enemies %d%% faster, %d to %d hazards',omega3='Sub-boss: any tier      Final boss: Revenant',
        omega_counts='Clears:   %d      Music:   %d / %d      Outfits:   %d / %d',
        omega_open='Video 2:   %s      Jukebox:   %s',open='OPEN',shut='locked',
        jukebox_all='(every track is in the music player)',jukebox_left='Jukebox (final reward):   %d / %d rewards',
        enemies='Enemies up to:   %s',wave10='Wave 10:   %s',wave20='Wave 20:   %s',
        record='Best:   %s        Clears:   %d',counts='Music:   %d / %d        Outfits:   %d / %d',
        video='        Video:   %s',locked_clear='Locked: clear %s first.',new_one='NEW REWARD UNLOCKED',
        new_many='%d NEW REWARDS UNLOCKED',more='+%d more',version='version %d',track='Track: %s',video1='Title video',
        video2='Title video 2',jukebox='JUKEBOX - every track, anywhere',omega='OMEGA PROTOCOL unlocked',
        no_friend='NO STEAM FRIEND ONLINE',tachy_host='TACHY PARTNER  SET BY HOST',tachy_on='TACHY PARTNER  ON',
        tachy_off='TACHY PARTNER  OFF',loading='NOW LOADING',loading_sub='SURVIVAL PROTOCOL  //  %s  //  %s',
        modifier='MODIFIER: %s',sighted='ENEMIES SIGHTED',
        hazards={heavy_gravity={name='HEAVY GRAVITY',desc='Half-height jumps, fast falls'},low_gravity={name='LOW GRAVITY',desc='Floaty jumps'},time_warp={name='TIME WARP',desc='Time speeds up and slows down'},combat_stims={name='COMBAT STIMS',desc='You move 20%% faster. It hurts'}}},
    tiers={save='This save',state='State',pay='Open kills',on='On',off='Off',
        active='Active',held='Held',seeds='%d Beta Seeds',
        now_on='World tiers are on for this save.',
        now_off='World tiers are off for this save.',
        title='World tiers',paid='World tiers: +%d Beta Seeds, %d in all (%s).',
        cap='World tiers: the Beta Seeds cap of this hour is reached. Respawned enemies pay again next hour.',
        why_load='On hold while the map loads.',why_net='On hold while the map runs as a network game.',
        why_zone='On hold in this area.',why_theater='On hold during a cutscene.',why_photo='On hold in photo mode.',
        why_off='World tiers are off for this save.',why_wait='Waiting for the host of the Coop session.',
        why_host='World tiers are off in the host\'s game.',why_save='World tiers run on a coop save only.',
        why_steam='The Steam link is not ready yet.',why_race='World tiers are off during a race.',
        why_missing='Survival Protocol is not installed.',why_starting='World tiers are still starting.',
        why_stopped='World tiers are off until the game restarts (sbo off).'},
    -- The classes (fight/classes/). The class page's words (fight/classes/ui/page.lua): title, its row on the Modes
    -- tab; pairs, its headings; names, the classes; tools, the tools' names; notes, what a class's tools do, in one
    -- line; note_none, the same line for No class. why_...: why no class can be chosen (fight/classes/choice.lua) or why
    -- a tool is refused (fight/classes/tools/use.lua, wiring.lua); cooling and wait take the seconds left. The class
    -- wheel's (fight/classes/ui/wheel.lua): its two pages, a tool's slot (its name, the seconds), its release hint.
    -- steps: the class tree page's (fight/classes/ui/steps_page.lua): its rows, values and notes; its why_... stand
    -- before the ones above. node takes the tier and a word of kinds (what the node raises). steps: bought, sold, the
    -- next one's price. now: the number now and after the next step, each in percent, seconds, metres or bare. costs to
    -- heals_second: what a node does, a skill's name first. why_closed is the refusal of a skill that is not open yet.
    -- enough is a notice. says: more of what a node does. not %d: the number without the node. Its numbers with %s may
    -- have decimals.
    classes={title='Class',none='No class',chosen='Chosen',
        note_none="Without a class, the grenade wheel is the game's own.",
        pairs={healing='Healing',defense='Defense',attack='Attack',balanced='Balanced'},
        names={
            vitalist='Vitalist',overseer='Overseer',exoguard='Exoguard',mechanist='Mechanist',descender='Descender',
            lancer='Lancer',tachyon='Tachyon',splicer='Beta Splicer'},
        tools={
            heal_pulse='Heal pulse',vital_strike='Vital strike',
            second_wind='Second wind',mending_field='Mending field',sentry='Sentry',
            shield_boost='Shield boost',brace='Brace',beta_battery='Beta battery',barrier='Barrier',
            ricochet='Ricochet',shockwave='Shockwave',scanner='Scanner',long_shot='Long shot',
            counter_window='Counter window',surge='Surge',stasis='Stasis',shield_breaker='Shield breaker',
            slow_field='Slow field',
            purge='Purge',revive='Revive',triage='Triage',good_timing='Good timing',field_medic='Field medic',
            mending_drone='Mending drone',drone_strike='Drone strike',remote_link='Remote link',
            long_circuits='Long circuits',safe_distance='Safe distance',backup_drone='Backup drone',
            challenge='Challenge',guard_slam='Guard slam',counter_plate='Counter plate',
            stand_together='Stand together',last_plate='Last plate',surrounded='Surrounded',shock_mine='Shock mine',
            decoy='Decoy',recycler='Recycler',self_repair='Self repair',spare_mine='Spare mine',live_wire='Live wire',
            drop_strike='Drop strike',frenzy='Frenzy',chain_reaction='Chain reaction',executioner='Executioner',
            momentum='Momentum',blood_rush='Blood rush',piercing_beam='Piercing beam',disengage='Disengage',
            far_sight='Far sight',bounty='Bounty',steady_hands='Steady hands',reload='Reload',
            blink_strike='Blink strike',afterimage='Afterimage',rhythm='Rhythm',quick_hands='Quick hands',flow='Flow',
            even_keel='Even keel',splice='Splice',weak_code='Weak code',beta_blood='Beta blood',siphon='Siphon',
            contagion='Contagion'},
        notes={
            vitalist='Heals at once, by a blow or over a few seconds. Purge ends stuns.',
            overseer='A healing field where you stand. A sentry that hits the nearest enemy.',
            exoguard='A bigger shield and less damage taken. Draws enemies and knocks them down.',
            mechanist='Beta energy at once. A barrier that cuts most shots.',
            descender='Your melee hits strike nearby enemies too. A shockwave around you.',
            lancer='Marks an enemy to take more damage. One long shot from afar.',
            tachyon='Easier perfect parry and dodge. Dashes to an enemy. Stops the next hit.',
            splicer='Slows one enemy to a tenth of its speed. Breaks the shields around you.'},
        -- What each of the 64 skills does, in one line, without its numbers: the class tree's panel. field_dressing: the
        -- self-heal's line on the class screen.
        about={
            heal_pulse='Heals you at once.',
            vital_strike='A heavy blow that heals you when it hits.',
            purge='Ends stuns, knockdowns and blocks on your skills. You take less damage for a while.',
            revive='Heals you over a few seconds.',
            second_wind='A hit that would kill you heals you instead.',
            triage='Your heals are stronger while you are low on health.',
            good_timing='A perfect parry or dodge heals you.',
            field_medic='Potions heal you more.',
            mending_field='A healing field on the ground where you stand.',
            sentry='A sentry that keeps hitting the nearest enemy.',
            mending_drone='A drone follows you or an ally and heals over time.',
            drone_strike='A drone dives on the locked enemy.',
            remote_link='Each hit of your drones and sentries gives Burst.',
            long_circuits='Your field, sentries and drones last longer.',
            safe_distance='You take less damage while no enemy is close.',
            backup_drone='A mending drone comes by itself when your health is low.',
            shield_boost='A bigger shield for a while, filled at once.',
            brace='Cuts the damage you take for a few seconds.',
            challenge='Nearby enemies turn on you and deal less damage to you.',
            guard_slam='A heavy blow that knocks enemies down and fills your shield.',
            counter_plate='A perfect parry fills part of your shield.',
            stand_together='You take less damage.',
            last_plate='When your shield breaks, a blast throws enemies back.',
            surrounded='You take less damage for each enemy close to you.',
            barrier='Cuts the damage of shots for a while.',beta_battery='Gives you Beta energy at once.',
            shock_mine='A mine that goes off under an enemy and stuns it.',
            decoy='A dummy that enemies attack in your place.',recycler='A used-up gadget gives back Burst.',
            self_repair='Your shield refills once you are not hit for a while.',
            spare_mine='More of your mines can lie on the ground at once.',
            live_wire='Enemies stunned by a gadget take more damage.',
            shockwave='A blast around you that hits and stuns enemies.',
            ricochet='For a while, your hits also strike nearby enemies.',
            drop_strike='A leap onto the locked enemy. The slam breaks shields.',
            frenzy='For a while, each hit raises your attack.',
            chain_reaction='A kill makes your active skills ready sooner.',
            executioner='You deal more damage to enemies low on health.',
            momentum='After a perfect dodge or parry, your next hit is stronger.',blood_rush='A kill heals you.',
            scanner='Marks an enemy to take more damage.',long_shot='One strong shot from far away.',
            piercing_beam='A beam that hits every enemy in a line.',
            disengage='A leap back that stuns the nearest enemy.',
            far_sight='The farther away an enemy is, the more damage you deal.',
            bounty='Hits on a marked enemy give Burst.',
            steady_hands='With no hit taken for a while, your next long shot is stronger.',
            reload='The death of a marked enemy gives back gun ammo.',
            counter_window='Perfect parries and dodges are easier for a while. A perfect parry takes 2 balance.',
            surge='More attack for a while. Each hit heals you.',
            blink_strike='A dash to the locked enemy with a strike.',
            afterimage='The next hit on you does nothing and stuns the attacker.',
            rhythm='A perfect dodge or parry gives Burst.',
            quick_hands='A perfect dodge or parry makes your active skills ready sooner.',
            flow='Melee hits in a row with none taken raise your damage.',
            even_keel='More damage at high health. Less damage taken at low health.',
            stasis='Slows one enemy almost to a stop.',shield_breaker='Breaks the shields of the enemies around you.',
            slow_field='Enemies inside the field move slowly.',
            splice='Links you to the locked enemy. It takes damage and you gain Beta energy.',
            weak_code='Slowed enemies take more damage.',beta_blood='Using a Beta skill heals you.',
            siphon="Hits on an enemy's shield fill yours.",
            contagion='When a slowed or linked enemy dies, the effect jumps to another.',
            field_dressing='Heals you by itself when your health is low.'},
        -- The self-heal that every class but the Vitalist has (fight/classes/passives/engine.lua). dressed: the notice
        -- when it starts, the seconds it heals and those until it is ready again. wind: the notice when Second wind
        -- healed EVE and the seconds until it is ready again.
        field_dressing='Field dressing',
        dressed='Field dressing heals you for %d s. It is ready again in %d s.',
        wind='Second wind healed you. It is ready again in %d s.',
        -- The variant of each skill (fight/classes/progress/skill_variants.lua) on the class tree page: its name,
        -- what it does with the numbers of steps.lua's Steps.says in their order, its price in grade points, on and
        -- off, the notes of a switch. steps.why_points: the grade points missing. steps.why_grades: none can be read
        -- or spent.
        variants={
            names={
                heal_pulse='Slow pulse',
                vital_strike='Blood price',
                second_wind='Last breath',
                mending_field='Wide field',
                sentry='Heavy sentry',
                shield_boost='Quick plate',
                brace='Iron stance',
                barrier='Long wall',
                beta_battery='Trickle cell',
                shockwave='Focused wave',
                ricochet='Short fuse',
                scanner='Bright mark',
                long_shot='Snap shot',
                counter_window='Narrow window',
                surge='Red surge',
                stasis='Cheap freeze',
                shield_breaker='Wide break',
                slow_field='Deep field',purge='Quick purge',
                revive='Cheap breath',
                triage='Last moment',
                good_timing='Held breath',
                field_medic='Strong dose',challenge='Long grudge',guard_slam='Full weight',counter_plate='Parry plate',
                stand_together='Last line',last_plate='Heavy plate',surrounded='Close ring',
                drop_strike='Heavy fall',
                frenzy='Cold fury',
                chain_reaction='Domino',
                executioner='Last cut',
                momentum='Quick answer',
                blood_rush='Small prey',
                blink_strike='Close cut',
                afterimage='Short shadow',
                rhythm='Hard beat',
                quick_hands='Light touch',
                flow='Fast current',
                even_keel='High tide'},
            does={
                heal_pulse='Heals %d%% more. Its cooldown is %d s longer.',
                vital_strike='Hits %d%% harder. It heals nothing.',
                second_wind='Ready again %d%% sooner. It heals %d%% less.',
                mending_field='The field is %d%% wider. It heals %d%% less.',
                sentry='Hits %d%% harder. Waits %d%% longer between hits. Costs %d Burst less.',
                shield_boost='Costs %d Burst less. Runs %d%% shorter.',
                brace='Its damage cut is %d%% larger. It runs %d%% shorter.',
                barrier='Runs %d%% longer. Costs %d Burst more.',
                beta_battery='Gives %d%% less Beta. Its cooldown is %d%% shorter. It costs %d%% less.',
                shockwave='Hits %d%% harder. Its reach is %d%% smaller.',
                ricochet='Its jumps hit %d%% harder. It runs %d%% shorter.',
                scanner='The marked enemy takes another %d%% damage, %d%% at most. The mark runs %d%% shorter.',
                long_shot='Hits at once. It deals %d%% less damage.',
                counter_window='The perfect window grows %d%% more. It runs %d%% shorter.',
                surge='Its attack bonus is %d%% larger. Hits heal nothing.',
                stasis='Costs %d Burst less. It holds %d%% shorter.',
                shield_breaker='Reaches %d%% farther. It breaks %d%% less of a shield.',
                slow_field='The field is %d%% smaller. It runs %d%% longer.',
                purge='Its cooldown is %d s shorter. It cuts %d%% less damage.',
                revive='Costs %d Burst less. It heals %d%% less.',
                triage='Its bonus is %d%% larger. It starts at %d%% lower health.',
                good_timing='Heals %d%% more. Heal pulse is not ready sooner.',
                field_medic='Gives %d%% more. The free potion comes %d potion later.',
                challenge='Lasts %d%% longer. Its cooldown is %d s longer.',
                guard_slam='Hits %d%% harder. It fills no shield.',
                counter_plate='A perfect parry fills %d%% more. A perfect dodge fills nothing.',
                stand_together='Cuts %d%% more damage. It works only below %d%% of your HP.',
                last_plate='The blast stuns %d%% longer. Its cooldown is %d%% longer.',
                surrounded='Cuts %d%% more for each enemy. Its reach is %d%% smaller.',
                drop_strike='Hits %d%% harder. Its cooldown is %d s longer.',
                frenzy='Each hit adds %d%% more attack. Hits heal nothing.',
                chain_reaction='Your skills are ready %d%% sooner still. A kill gives no Burst.',
                executioner='Deals %d%% more. It starts at %d%% lower HP.',
                momentum='The next hit is %d%% stronger still. Its time is %d%% shorter.',
                blood_rush='A kill heals %d%% more. An elite or a boss heals no more than others.',
                blink_strike='Hits %d%% harder. Its reach is %d%% smaller.',
                afterimage='Its stun is %d%% longer. It runs %d%% shorter.',
                rhythm='Gives %d%% more Burst. It heals nothing.',
                quick_hands='Your skills are ready %d%% sooner still. It gives no Beta.',
                flow='Its most is %d%% higher. It ends %d%% sooner without a hit.',
                even_keel='Its damage bonus is %d%% larger. It no longer cuts damage taken.'},
            price='%d grade points',on='On',off='Off',now_on='%s is on.',now_off='%s is off.'},
        why_save='Classes work on a coop save only.',
        why_online='Classes are off in Online.',
        -- The class record on the Online save (fight/classes/online/record.lua): why_server (not read yet),
        -- why_asked (a pick or respec asked), why_calling (another call runs), why_variants; server: picked (the
        -- class's name), respec, refused (one of words, the SBO server's refusal).
        why_server='The SBO server has not sent your class yet. Try again in a moment.',
        why_asked='Asked of the SBO server. Its answer follows.',
        why_calling='Another call to the SBO server runs. Try again in a moment.',
        why_variants='The SBO server does not keep variants yet.',
        server={picked='%s is your class now.',respec='The respec is done. Your XP is back.',refused='The SBO server refused it: %s',
            words={no_answer='no answer.',bad_request='the call was not valid.',character_unknown='this character is not known.',character_deleted='this character was deleted.',banned='this account is banned.',unknown_class='unknown class.',xp='not enough XP.',
                not_active='that is not your class.',no_class='pick a class first.',nothing='nothing to respec.',
                seeds_off='this server cannot take Beta Seeds yet.',seeds='not enough Beta Seeds.',rate_limited='too many calls. Try again in a moment.'}},
        why_link='The Steam link is not ready yet.',
        why_write='The class was not saved. Try again.',
        why_cooling='Not now: the tools of your class are ready again in %d s.',
        why_fight='Not during a fight.',
        -- Lieutenant Aria: her name and the hint at her place. The respec on her class screen
        -- (fight/classes/ui/choice/): its button, the price (the wallet too), the confirm (the class, the price, the
        -- XP back), the note when done (the XP back, the price); free, confirm_free (the class, the XP back) and
        -- done_free (the XP back) for a free respec in Online. why_nothing, why_seeds (the count missing),
        -- why_seeds_off, why_seeds_busy and why_none are the respec's refusals.
        trainer={name='Lieutenant Aria',hint='Lieutenant Aria: pick, change or respec your class',
            respec_head='Respec',price='%d Beta Seeds',
            confirm='Press again to respec %s for %d Beta Seeds. %d XP comes back. Its bought steps and opened skills are cleared.',
            done='%d XP is back for %d Beta Seeds.',nothing='Nothing to respec',
            free='Free',done_free='%d XP is back. The respec was free.',
            confirm_free='Press again to respec %s for free. %d XP comes back. Its bought steps and opened skills are cleared.',
            -- talk: her talk (fight/classes/trainer/talk.lua). who: the speakers' names. rows: the choice list (pick
            -- in place of class while no class is chosen). Each other key a list of sets, a set a list of lines {who,
            -- text}, who 'aria' or 'eve' (keep it as is):
            -- first (the first talk), none (no class yet), changed (the class changed since the last talk), common,
            -- changed_ok (a class picked with her), kept (her class screen closed with no change, or the skill tree
            -- closed), respec_ask, respec_nothing, respec_done, end (the closing back and forth), end_none (with no
            -- class).
            talk={who={aria='Aria',eve='EVE'},
                rows={class='Change class',pick='Choose a class',tree='Class tree',respec='Respec',close='End Conversation',
                    yes='Yes, respec',no='No'},
                first={{{'aria',"Airborne squad, Seventh. You're the one who keeps walking out of places nobody walks out of."},
                    {'eve',"I'm EVE. Who are you?"},
                    {'aria',"Lieutenant Aria. I train survivors into soldiers. Pick a discipline. I'll make sure it sticks."}}},
                none={{{'aria','Still fighting on instinct?'},{'eve',"It's worked so far."},
                        {'aria','So far. Choose a discipline before your luck runs out.'}},
                    {{'aria','Back again, and still no discipline.'},{'eve',"I'm still deciding."},
                        {'aria',"Decide faster. The Naytiba won't wait for you."}}},
                changed={{{'aria','How does the new discipline feel?'},{'eve',"Strange. But I'm getting used to it."},
                    {'aria',"That's how it should feel. Comfort comes later."}}},
                common={{{'aria','Report.'},{'eve','Still standing.'},{'aria',"Good. Let's keep it that way."}},
                    {{'aria',"You look like you've been busy."},{'eve','The Naytiba keep coming.'},
                        {'aria','Then so do you. What do you need?'}},
                    {{'aria',"Word travels. They say you're getting sharper."},{'eve','You taught me well, Lieutenant.'},
                        {'aria',"Flattery won't get you anywhere. Training will."}}},
                changed_ok={{{'aria',"Done. Your body will fight it for a while. Don't let it."},{'eve','Understood.'}}},
                -- In place of changed_ok's first line, by the class picked (its id in fight/classes/classes.lua).
                changed_to={vitalist={'aria',"Vitalist. You keep them breathing. Don't leave yourself out of the count."},
                    overseer={'aria','Overseer. Hold the ground. Let the sentry do the shouting.'},
                    exoguard={'aria',"Exoguard. You stand in front so the others don't have to. Don't make me regret it."},
                    mechanist={'aria','Mechanist. Beta energy on demand. Spend it smart.'},
                    descender={'aria','Descender. Get close, and everything around you pays for it. Good.'},
                    lancer={'aria','Lancer. Mark them, drop them from afar. Patience wins this one.'},
                    tachyon={'aria',"Tachyon. Faster than them, every time. Miss once and you'll feel it."},
                    splicer={'aria','Splicer. Slow them down, tear their shields apart. Dirty work. Necessary.'}},
                kept={{{'aria',"Keep the one you've got, then."}}},
                respec_ask={{{'aria',"Wipe it all and start again? You'll keep the experience. Not the habits."}}},
                respec_nothing={{{'aria',"There's nothing to undo."}}},
                respec_done={{{'eve','Do it.'},{'aria',"Clean slate. Don't waste it."}}},
                ['end']={{{'eve',"That's all for now."},{'aria','Then go. And come back in one piece.'}},
                    {{'eve','Thank you, Lieutenant.'},{'aria','Thank me by staying alive.'}},
                    {{'eve',"I'll be back."},{'aria','See that you are. I hate training replacements.'}}},
                -- Online and a character who is not EVE (Schizo, 17 December): first_online (the first talk in
                -- Online; its eve line plays only for EVE), handoff (after the first class picked in Online, in place
                -- of the end set), and the <kind>_solo sets, Aria alone, for a character who is not EVE in Online.
                first_online={{{'aria',"So you're the one Lily sent. Let me guess. She called me grumpy."},
                    {'eve',"I'm EVE. Lily said you could help."},
                    {'aria',"Lieutenant Aria, Starfall Squad. I train the ones who mean to stay alive."},
                    {'aria',"Adam's waiting with your missions. He won't send anyone out without a discipline. Pick one, you can always come back."}}},
                handoff={{{'aria',"Good. Now go see Adam. He's waiting."}}},
                none_solo={{{'aria',"Back again, and still no discipline. Decide. The Naytiba won't wait for you."}}},
                common_solo={{{'aria','Still in one piece. Good. What do you need?'}},
                    {{'aria',"Word travels. They say you're getting sharper. Don't let it go to your head."}}},
                changed_solo={{{'aria',"How's the new discipline? Strange, I expect. Comfort comes later."}}},
                respec_ask_solo={{{'aria','Wipe it all and start again? You keep the experience. Not the habits.'}}},
                end_solo={{{'aria','Go. And come back in one piece.'}},
                    {{'aria','See that you come back. I hate training replacements.'}}},
                end_none_solo={{{'aria','Think about it. Quickly.'}}},
                end_none={{{'eve',"I'll think about it."},{'aria','Think quickly.'}}}}},
        why_nothing='This class has nothing to respec.',
        why_seeds='%d Beta Seeds missing.',
        why_seeds_off='Beta Seeds cannot be read here.',
        why_seeds_busy='Beta Seeds are busy. Try again in a moment.',
        why_none='Pick a class first.',
        why_class='You have no class yet. Choose one at Lieutenant Aria in SBO Xion.',
        why_trainer='Change your class at Lieutenant Aria in SBO Xion.',
        why_rows='The class tools did not load. UE4SS.log says why.',
        why_eve='EVE cannot use a tool right now.',
        why_mode='Class tools are off in races, matches, PvP and the SBO lobby.',
        why_rifle='Put the rifle away first.',
        why_bike='Get off the bike first.',
        why_enemy='No enemy is close enough.',
        why_wheel='The class wheel cannot open right now.',
        day_full='Your classes have earned all XP of today.',
        -- screen: the class tree screen (fight/classes/ui/tree/view.lua) and its row on the class tree page:
        -- skills: its key hint on SB's Skills page (fight/classes/ui/skills_entry.lua, C or R3), as SB's hints
        -- there read ('Enter Training'); the row and its note, the key hints, why it does not open or closes.
        -- Lieutenant Aria's class screen (fight/classes/ui/choice/) and what the class tree screen adds (ui/tree/). yours:
        -- the heading over the class played. choose: the button that picks. keys: the hints (role: LB and RB, E and Q, go
        -- to the next pair of classes). foot and tiers: the line at the bottom of each screen. closed: a fight or a
        -- cutscene closed it. now and next: over what an upgrade gives before and after its next step. buy, open,
        -- turn_on, turn_off: the button for a variant or a closed skill. variant: over a variant's name, %s its skill.
        -- keys.switch: LB and RB, E and Q, go to the tree's other page. active and passive: those pages and the headings
        -- on the class screen. unbuilt: a skill that is not in the game yet.
        choice={yours='Your class',choose='Choose',keys={select='Select',role='Role',back='Back',switch='Switch'},
            active='Active skills',passive='Passive skills',unbuilt='Not in the game yet',
            foot='Lieutenant Aria, Starfall Squad',closed='The class screen closed.',
            tiers='The difficulty tier sets how many steps each upgrade can take.',
            now='Now',next='Next step',buy='Buy',open='Open',turn_on='Turn on',turn_off='Turn off',
            variant='Variant: %s'},
        screen={skills='Class Tree',row='Skill tree',row_note='Opens the skill tree of your class.',
            buy='Buy a step',
            why_busy='Another SBO screen is open.',why_fight='The skill tree closes in a fight.',
            why_away='The skill tree closes in a cutscene.',why_off='The SBO screens are off. UE4SS.log says why.'},
        steps={
            why_points='Grade points missing: %d.',
            why_grades='Grade points cannot be used right now.',
            title='Class tree',xp='Class XP',unread='Class progress cannot be read',
            how='Raid bosses, Survival Protocol, world tiers, story missions and skills used in a fight give XP.',
            daily='At most %d XP a day, missions not counted.',
            full='This class holds %d XP, the most it can until %s, tier 6. What is over it is lost.',
            open='Open: %d XP',opened='%s is open.',steps='%d / %d, %d XP',tier='Needs %s',
            node='Upgrade %d: %s',mastery='Mastery: %s',
            kinds={healing='Healing',shield='Shield',damage='Damage',time='Time',range='Range',cooldown='Cooldown',
                cost='Cost',charges='Charges',less='Less damage',beta='Beta',targets='Targets'},
            names={later='Second heal',lifeline='Lifeline',overflow='Overflow',steady='Steady footing',
                at_once='Instant heal',more='More healing',sooner='Faster return',refill='Refill',drip='Steady refill',
                balance='Off balance',dodge='On a dodge',sturdier='Sturdier',phalanx='Phalanx',
                aftershock='Aftershock',cataclysm='Cataclysm',
                breaker='Shield break',meteor='Meteor',
                faster='Attack speed',berserker='Berserker',
                shatter='Broken shields',avalanche='Avalanche',
                final_word='Final word',
                breakthrough='Breakthrough',
                big_prey='Big prey',
                wider='Wider window',strike_back='Strike back',perfect_form='Perfect form',
                overdrive='Overdrive',
                behind='From behind',
                longer_stun='Longer stun',
                in_tune='In tune',
                blur='Blur',
                fewer='Fewer hits',
                unbroken='Unbroken',
                equilibrium='Equilibrium'},
            percent='%s%%',seconds='%s s',metres='%s m',now='Now %s, next step %s.',price='%d XP.',
            all='All steps are bought.',later='Later',why_later='This node comes with a later version of SBO.',
            last_later='Its last step comes later.',filler='Each step makes %s 1%% stronger.',last='The last one: %s',
            costs='%s costs %d Burst, not %d.',two='%s: two at the same time.',
            second='%s also affects a second enemy.',shield_second='%s also fills %d%% of the shield each second.',
            slows='%s also slows enemies around it by %d%%.',
            inside='%s also cuts the damage you take inside by %d%%.',
            heals_second='%s heals %s%% of max HP each second, not %s%%.',why_xp='XP missing: %d.',
            why_tier='It needs the difficulty tier %s or higher.',
            why_closed='This skill is still closed. Open it on the Class tree page.',
            why_unread='The difficulty tier cannot be read right now.',
            why_write='Nothing changed: the progress file could not be written.',
            why_broken='The file of your class progress is damaged. It stays as it is. Only the first two skills of the class work, without steps.',
            why_held='Another program holds the file of your class progress. SBO reads it again every second.',
            enough='You have enough class XP for a next step. Buy it on the Class tree page.'},
        says={
            cooldown='%s is ready %d s sooner.',
            charges='%s holds two charges.',lasts='%s lasts %d s, not %d s.',again='%s strikes again after %d s.',
            shield='%s also fills %d%% of the shield.',beta='%s also gives %d Beta.',
            heal='%s also heals %d%% of max HP.',heals='%s heals %s%% of max HP, not %s%%.',
            later_heal='%s heals another %d%% of max HP after %d s.',refill='%s fills the shield again after %d s.',
            hits='%s deals %d%% of your attack, not %d%%.',
            every='%s hits every %d ms, not every %d ms.',sooner='%s hits after %d ms, not %d ms.',
            reaches='%s reaches %s m, not %s m.',max_shield='%s raises max shield by %d%%, not %d%%.',
            cuts='%s cuts damage by %d%%, not %d%%.',cuts_too='%s also cuts all damage by %d%% for %d s.',
            gives='%s gives %d Beta, not %d.',
            attack_too='%s also raises attack by %d%% for %d s.',attack='%s raises attack by %d%%, not %d%%.',
            marks='%s: the marked enemy takes %d%% more damage, not %d%%.',
            window='%s makes the perfect window %d ms longer, not %d ms.',
            melee='%s: each melee hit heals %s%% of max HP.',breaks="%s breaks %s%% of a shield, %s%% of a boss's.",
            stuns='%s also stuns.',tiers='%s lasts up to %d s longer against enemies of tier %d and up.',
            lifeline='HP stays above 0 for 5 s, once every 60 s.',overflow='healing over full HP fills your shield.',
            steady='%s: for %s s no hit can stun you, throw you or knock you down.',
            gives_burst='%s gives back %d Burst.',
            ready_after='%s is ready again after %d s, not %d s.',
            heals_in='%s heals in %s s, not in %s s.',at_once='%s also heals %d%% of max HP at once.',
            cover_for='%s also cuts the damage you take by %d%% for 6 s.',
            stronger='%s makes your heals %d%% stronger, not %d%%.',under='%s works under %d%% HP, not %d%%.',
            after_heal='%s: such a heal also cuts the damage you take by %d%% for 3 s.',
            pulse_sooner='%s also makes Heal pulse ready %s s sooner.',
            potions='%s: potions heal %s%% more, not %s%%.',
            clears='potions also end skill and shield blocks.',free='every second potion is free.',
            unmoved='nothing staggers you or knocks you down.',
            each_fills='%s fills %d%% of the shield for each enemy.',
            weakens='%s: each enemy takes %d%% more damage from everyone.',
            slam_fills='%s fills %d%% of the shield for each enemy, %d%% at most.',
            balance='it takes 3 balance from each enemy.',fills='%s fills %d%% of the shield, not %d%%.',
            dodge_too='%s also works on a perfect dodge.',next_hit='%s also cuts the next hit by %d%%, within %d s.',
            plate_fills='%s also fills %d%% of the shield, every %d s.',
            each_cuts='%s cuts damage by %d%% for each enemy close to you, %d%% at most.',
            each_hits='%s cuts up to %d%%. Each enemy adds %d%% damage, %d%% at most.',
            third='every third one hits twice and takes 2 balance.',
            twice='every hit jumps twice.',
            elites='%s hits elites and bosses for another %d%%.',
            refund='a kill refunds Burst and cooldown.',
            stacks='%s: each hit adds %s%% attack, %s%% at most.',faster='%s also makes your attacks %d%% faster.',
            each_kill='%s lasts %s s longer for each kill, %s s at most.',
            all_sooner='%s: a kill makes your active skills ready %s s sooner, not %s s.',
            boss_shield="a boss's broken shield counts as a kill.",kill_burst='%s: a kill also gives %d Burst.',
            finishes='%s: enemies low on HP take %d%% more damage from you, not %d%%.',
            weak='%s works on enemies under %d%% HP, not %d%%.',
            next_harder='%s: the next hit does %d%% more damage, not %d%%.',
            two_hits='it counts for the next two hits.',
            kill_heals='%s: a kill heals %s%% of max HP, not %s%%.',
            elite_heals='%s: an elite or a boss heals another %s%% of max HP.',
            strikes_back='%s: a perfect parry strikes back for %d%% of your attack.',
            dodge_balance='a perfect dodge takes 1 balance.',
            three_balance='a perfect parry takes 3 balance, adds 1 s.',
            kills_longer='kills and perfect parries add 1 s.',
            crits='%s crits with a chance of %d%%.',
            lands_behind='it lands behind the enemy.',
            flash='strikes three enemies or one three times.',
            stuns_attacker='%s stuns the attacker for %s s, not %s s.',
            stopped_fills='%s: each hit it stops fills %d%% of the shield.',
            stopped_strikes='%s: each hit it stops strikes back for %d%% of your attack.',
            stops_two='it stops two hits.',
            just_burst='%s gives %d Burst, not %d.',
            just_sooner='%s makes your active skills ready %s s sooner, not %s s.',
            at_most='%s adds up to %d%% damage, not %d%%.',
            each_hits_of='it grows with every 4 hits.',
            loses_half='a hit you take costs only half of it.',
            keel='%s: %s%% more damage over 50%% HP, %s%% less taken under it.',
            keel_faster='%s also makes your attacks %d%% faster over 50%% HP.',
            keel_both='all of it at any HP.'},
        page_tools='Tools',page_grenades='Grenades',ready='%s: ready',left='%s: %d s',release='Release: use',
        why_wait='This tool is ready again in %d s.'},
    -- Raid bosses (world/raids/raid.lua): near, the boss is up; paid, its kill paid; refund, the warp's price paid
    -- back (the seeds, the new total). The page (world/raids/ui/page.lua): its title (also the kiosk's hint in SBO
    -- Xion), its headings, a raid's row and state, the Leave the raid and Online rows, the confirm notes and why a
    -- row refuses.
    -- sbo replay eidos7 (story/replay/commands.lua): asked the first time, then the second. alone: no session while the
    -- replay save is loaded, the native part's notice (link/core.h's kAloneNotice, through T.join_refused).
    story_replay={again='This replaces coop slot 5 (a backup is kept). Type it again within 10 s.',
        asked='The replay save is being written. Then choose Load Game, slot 5. Play it alone.',
        alone='The replay save is for one player. Load another save to play together.'},
    -- The six difficulty tiers of a coop save, 1 to 6, by name: every page and notice that names a tier reads them here.
    difficulty={'Dawn','Dusk','Eclipse','Abyss','Void','Extinction'},
    -- Adam's talk (story/adam/talk/talk.lua, story/adam/ui/talk_box.lua): who, his name on the subtitles; none and
    -- first, each a list of lines (approved: answer 57 and 17 December; Adam is subtitles only); rows, the choice list;
    -- squad_off, Squad's refusal while the Online party is not there.
    adam={talk={who='Adam',
        none={"Not yet. See Lieutenant Aria first. She'll give you a discipline. Then come back to me."},
        first={
            'I know. You were told Adam is gone. He is. I\'m what EVE remembers of him.',
            'That pod holds everything she fought through. Each mission puts you inside one of her memories. '..
                'Live it again. Then do better.'},
        rows={missions='Missions',squad='Squad',close='End Conversation'},
        squad_off='The Starfall Squad needs an Online party. Parties are not on the server yet.'},
    -- Adam's missions screen (story/adam/ui/missions/). count: the tier's name (difficulty above), the missions done and
    -- those a tier asks for. memory: the mission's number over its name. hidden and ending: a finale's name until it is
    -- open, and until it was done once (its number, 1 to 3). first and paid: the reward's note before and after the
    -- first clear at the tier. sure: Give up's first Select. about: the text of missions 1 to 12, then of every finale.
    -- No text here tells what happens in the story.
    screen={title='Missions',count='%s: %d of %d done',memory='EVE\'s memory %02d',squad='Squad',place='Open place',
        boss='Boss',tier='Tier',reward='Reward',xp='Class XP',first='First clear at this tier',
        paid='Earned at this tier',hidden='? ? ?',ending='Ending %d',
        foot='Each mission is one of EVE\'s memories. Finish 1 to 12 and one ending to open the next tier.',
        sure='Select Give up again to end this mission.',
        keys={select='Select',tier='Tier',back='Back'},
        why_fight='The mission screen closed: an enemy is near.',
        why_away='The mission screen closed.',
        about={'EVE\'s first day on Earth. Cross the ruined streets of Eidos 7. Abaddon waits at the end of them.',
            'Go deeper into Eidos 7, through the flooded district. The Corrupter holds the way on.',
            'The last stretch of Eidos 7, down to the crater. Gigas lives there.',
            'A laboratory under the Wasteland, sealed for a long time. Something still moves in the dark.',
            'Down into Matrix 11, the city under the ground. Something hunts in its tunnels.',
            'Deeper into Matrix 11, through its old lower levels. A giant stands in the way.',
            'The bottom of Matrix 11. What waits there knows EVE.',
            'A second laboratory, far under the Great Desert. The way leads down.',
            'A district of Eidos that only a few still remember. Follow the trail to its end.',
            'Spire 4, the elevator to the sky. Belial guards the way up.',
            'The top of Spire 4, high above the Earth. Demogorgon holds its core.',
            'Back to the Wasteland, for the last piece EVE needs.',
            'The end of EVE\'s memories. There are three ways it can end.'}},
    -- Adam's results page of a finished mission (story/adam/ui/results/). opened_many: how many missions it opened.
    -- raised: over the new tier's name. first and again: beside the class XP, or in its place with a reason under them
    -- when it is 0 (no_xp_limit after a first clear, no_xp_again after a repeat). no_xp: the same, neither known. It
    -- is the reason too after a first clear without a class.
    results={title='Memory complete',played='Played as',opened='New memory open',
        opened_many='New memories open: %d',raised='New tier open',first='First clear',again='Repeat',
        no_xp='No class XP',no_xp_limit='XP limit reached',no_xp_again='XP for first clears only',next='Continue'},
    -- Adam's missions page (story/adam/ui/page.lua). tier: the tier's name (difficulty above), then its number.
    -- tier_high: the highest tier's name. locked_why and picked: a mission's number.
    page={title='Adam: missions',talk='Talk to Adam',none='Missions are not available yet',
        none_why='Your mission record is kept by the SBO server. It is not there yet.',
        tier='Tier: %s, %d of 6',tier_how='Left and right change the tier. Every member must have it open.',
        tier_low='Dawn is the lowest tier.',tier_high='%s is the highest tier every member has open.',
        is_done='Done',is_open='Open',locked='Locked',locked_why='Finish mission %d first.',
        picked='Mission %d picked. Select Start.',start='Start',no_pick='Pick a mission first.',
        no_class='See Lieutenant Aria for a discipline first.',
        -- server: the Start row's call (story.escalation's start): asked (the mission), wait, started (the
        -- mission, the tier's name; it loads), no_load (the same; its start in Online was refused), done (the
        -- mission, the tier's name, the class XP), refused (one of words).
        server={asked='Asking the SBO server to start mission %d.',wait='Another call to the SBO server runs. Try again in a moment.',started='Mission %d started at %s. It is loading.',no_load='Mission %d started at %s. It did not load. Try again.',
            done='Mission %d done at %s: %d class XP.',refused='The SBO server refused it: %s',
            words={no_answer='no answer.',bad_request='the call was not valid.',character_unknown='this character is not known.',character_deleted='this character was deleted.',banned='this account is banned.',no_class='pick a class at Lieutenant Aria first.',locked='this mission is locked.',
                tier='this tier is not open for you.',too_soon='the mission ended too soon.',no_run='no open run.',
                rate_limited='too many calls. Try again in a moment.'}},
        no_instance='This mission cannot start yet.',
        -- Mid-mission play (story/escalation/online.lua). resume, giveup and join: rows; their values name the mission
        -- and the tier's name. invited, joined and no_load: the mission, the tier's name. credited: the same, then the
        -- class XP. ended, left, home, given_up, resumed and restarted: the mission (the last two: then the tier).
        resume='Resume',giveup='Give up',join='Join the host',run_value='Mission %d, %s',
        mid={invited='The host plays mission %d at %s. Join it on Adam\'s page.',
            joined='You joined the host\'s mission %d at %s. It is loading.',
            no_load='You joined the host\'s mission %d at %s. It did not load. Try again.',
            credited='Mission %d done with the host at %s: %d class XP.',
            ended='The host\'s mission %d ended. It gave you no credit.',
            left='You left the host\'s session. Mission %d gives you no credit.',
            home='Mission %d is over. You go back to SBO Xion in a moment.',
            given_up='Mission %d given up. Start it again on Adam\'s page.',
            giveup_asked='Asking the SBO server to end mission %d.',join_asked='Asking the SBO server to join mission %d.',
            resumed='Mission %d at %s goes on from your last save in it.',
            restarted='Mission %d at %s starts again. Its save is not on this PC.',
            no_resume='Mission %d did not load. Try again.',no_run='No mission is open.',
            words={no_invite='no invite.',self='you cannot invite yourself.',full='the run has 7 members already.'}}}},
    -- The Difficulty page (story/escalation/ui/page.lua), the notices of a mission done and of a raised tier. tier, raised
    -- and mission: the tier's name (difficulty above) first. is_done and is_open: a mission's state. mission_fresh and
    -- end_fresh: where a mission seen not done at this tier can be done; mission_open, mission_replay and mission_end:
    -- where one done before it counted can be done. %d the coop slot (from 1), then the number the command takes (from
    -- 0). names: each of the 15 missions' names. The game's own quest title replaces those of 4, 8, 9 and 12 (one
    -- whole quest each) when it is read: then these are the areas they play in. The parts of a quest and the finales
    -- keep SBO's names.
    escalation={title='Difficulty',no_save='Load a coop save first',
        broken='The difficulty file is damaged',
        broken_why='The difficulty file of this save cannot be read. It stays as it is. Repair or remove it, then load the save again.',
        tier='%s, tier %d of 6',
        done='Missions at this tier: %d of 13',
        top='You reached the highest tier',
        how='Finish story missions 1 to 12 and one ending at this tier to open the next one. Raid bosses pay Beta Seeds. They never raise the tier.',
        raised='Difficulty: you reached %s, tier %d of 6.',
        mission='Mission done on %s: %d of 13.',
        is_done='Done',is_open='Open',
        mission_fresh='Finish this mission on coop slot %d. It counts for this tier.',
        end_fresh='Finish the story on coop slot %d. Then load that save once before you start New Game+.',
        mission_open='Finish this mission in New Game+ on coop slot %d. What you finished before this tier opened does not count.',
        mission_replay='Finish this mission in New Game+ on coop slot %d. Or replay it: type sbo replay eidos7 %d at the title.',
        mission_end='Finish the story in New Game+ on coop slot %d. Then load that save once before you start New Game+ again.',
        names={'Eidos 7: Abaddon','Eidos 7: Corrupter','Eidos 7: Gigas','Altess Levoire','Matrix 11: Stalker',
            'Matrix 11: Juggernaut','Matrix 11: Tachy',
            'Abyss Levoire','Eidos 9','Spire 4: Belial','Spire 4: Demogorgon','Wasteland',
            'Ending: save Lily','Ending: kill Lily','Ending: kill Elder Naytiba'}},
    -- Nova at the raid kiosk (world/raids/nova/talk.lua, world/raids/nova/ui/talk_box.lua): who, her name on the
    -- subtitles; hint, the SBO menu's hint at the kiosk; first, the first talk; back, the return visits (one at
    -- random); later, her answer to Not now (approved 17 December; Nova is subtitles only); rows, the choice list;
    -- party_off, Find a party's refusal while no party finder exists.
    nova={talk={who="Nova",hint="Talk to Nova",
        first={"You're the one Lily sent? Good. I'm Nova. I put squads together.",
            "The Wasteland is open, and it's bigger than any one fighter. Out there you'll want people at your back.",
            "When you want company, I'll find you a party. No pressure. Some prefer to go alone. For a while."},
        back={"Looking for a squad?","Back again. Ready for some company?",
            "Starfall Squad's growing. Want me to find you a party?"},
        later={"Suit yourself. I'll be here."},
        rows={party="Find a party",later="Not now"},
        party_off="Find a party is not available yet."}},
    -- Lily's radio line in a closed area of the Online save (world/areas/lines.lua). lily: her name. says: her
    -- line on screen (her name, the words).
    areas={lily='Lily',says='%s: %s',
        wasteland="Whoa, not yet. The Wasteland opens once you've finished Eidos 7. Talk to Adam.",
        desert="Hold on. The Great Desert opens after Matrix 11. Talk to Adam.",
        other="That area's still sealed. Adam can send you there once you're ready."},
    -- SBO's places on SB's map in SBO Xion (world/mapmarks/): an icon's name and the line under it.
    mapmarks={places={
        adam={name="Adam",line="Your missions start here, at his pod."},
        aria={name="Lieutenant Aria",line="Choose or change your class."},
        lily={name="Lily",line="She shows you around."},
        cabinet={name="Survival Protocol",line="Fight waves of Naytiba for rewards."},
        vending={name="Beta Seeds shop",line="Spend Beta Seeds on supplies and outfits."},
        salon={name="Hair salon",line="Change your hairstyle and hair colour."},
        raids={name="Nova",line="She puts squads together for raids."}}},
    raids={near='Raid: the boss is here.',
        -- graded: a kill's grade points, said after its paid or capped notice (world/raids/grades.lua). grades and
        -- grades_note: the raid page's row of them and its note.
        graded='+%d grade points, %d in all.',grades='Grade points',
        grades_note='Each raid boss kill pays grade points. Higher tiers pay more.',
        paid='Raid boss down: +%d Beta Seeds, %d in all.',
        refund='Raid: the warp price is paid back: +%d Beta Seeds, %d in all.',
        title='Raid bosses',seeds='Beta Seeds: %d',wasteland='Wasteland',desert='Great Desert',tier='Tier %d  %s',
        price='%d Beta Seeds',back='Back in %d:%02d',locked='Locked',arena='Arena',unavailable='Not available now',
        missing='Survival Protocol is not installed',no_raid='No raid boss in Survival Protocol',
        under_way='Raid under way',leave='Leave the raid',menu='Online',
        confirm='Select again within 3 s to warp for %d Beta Seeds.',
        confirm_leave='Select again within 3 s to leave the raid.',
        locked_why='This raid is locked: clear its tier in Survival Protocol first.',
        down_why='This boss is back in %d:%02d.',
        gap1='One tier above you: extremely hard.',gap2='Far above you: one hit can kill.',
        enrage_soon='The boss is enraged in 60 s.',enrage='The boss is enraged: one hit can kill.',
        capped='Raid boss down. You have earned all raid Beta Seeds of today.'},
    -- The raid tier glow of EVE's sword (world/raids/glow/) on the raid page.
    raid_glow={title='Sword glow',off='Off',chosen='Chosen',
        colours={'Green','Blue','Red','Purple','Gold','Orange'},
        locked_why='Kill a raid boss of tier %d to unlock this glow.',
        note='Your sword glows in this colour. Only you see it.',
        write='The glow was not saved. Try again.',
        new='New sword glow: tier %d (%s). Choose it on the Raid bosses page.'},
    -- The raid zone bosses' titles on SB's boss bar (world/raids/zones/bodies.lua's keys), at raid tier 1 to 6. The SB
    -- names in them stay in Latin letters, as SB's English writes them.
    raid_bosses={
        brute={'Relentless Savage Brute','Thunderfist Brute','Bloodrage Brute',
            'Voidmaw Brute','Godking Brute','Worldbreaker Brute'},
        abaddon={'Plague-Winged Abaddon','Stormcaller Abaddon','Crimson Herald Abaddon',
            'Abyss Lord Abaddon','Sun-Eater Abaddon','Endbringer Abaddon'},
        corrupter={'Venomspine Corrupter','Frostbite Corrupter','Bloodletter Corrupter',
            'Hollow-Eyed Corrupter','Supreme Corrupter','Omega Corrupter'},
        gigas={'Wild-Hearted Gigas','Thunderclap Gigas','Warbringer Gigas',
            'Void Titan Gigas','Colossus King Gigas','Titanfall Gigas'},
        stalker={'Viper-Fang Stalker','Shiver-Blade Stalker','Red Reaper Stalker',
            'Shadowstep Stalker','Golden Phantom Stalker','Phantom Revenant Stalker'},
        gigas_wl={'Wildland Gigas','Sandstorm Gigas','Bloodhorn Gigas',
            'Void-Scar Gigas','Wasteland King Gigas','Skullbreaker Gigas'},
        stalker_wl={'Sand-Viper Stalker','Dune-Storm Stalker','Red Dune Stalker',
            'Mirage Stalker','Golden Dune Stalker','Sandstorm Revenant Stalker'},
        abaddon_wl={'Ash-Winged Abaddon','Dust Devil Abaddon','Blood Sun Abaddon',
            'Void Desert Abaddon','Sun-King Abaddon','Last Dawn Abaddon'},
        juggernaut={'Overgrown Juggernaut','Glacier Juggernaut','Molten Juggernaut',
            'Doom Juggernaut','Emperor Juggernaut','Unstoppable Juggernaut'},
        corrupter_pack={'Feral Corrupter Swarm','Stormlink Corrupter Pair','Blood-Twin Corrupters',
            'Nightmare Corrupter Twins','Gilded Corrupter Twins','Revenant Corrupter Legion'},
        karakuri={'Spring-Coiled Karakuri','Tempest Karakuri','Bloodgear Karakuri',
            'Void Puppet Karakuri','Shogun Karakuri','Deus Ex Karakuri'},
        democrawler={'Acid-Leg Democrawler','Arc-Charged Democrawler','Siege-Red Democrawler',
            'Abyssal Democrawler','Overlord Democrawler','Doomsday Democrawler'},
        royal_guards={'Thornsworn Royal Guards','Stormward Royal Guards','Bloodoath Royal Guards',
            'Voidsworn Royal Guards','Gilded Royal Guards','Last Oath Royal Guards'},
        tachy={'Emerald Fury Tachy','Azure Edge Tachy','Crimson Blade Tachy',
            'Void Dancer Tachy','Blade Queen Tachy','Last Blade Tachy'},
        behemoth={'Ravager Behemoth','Avalanche Behemoth','Hellfire Behemoth',
            'Void-Born Behemoth','Wasteland Godking Behemoth','Extinction Behemoth'},
        belial={'Thornblade Belial','Stormsteel Belial','Bloodsword Belial',
            'Void Blade Belial','Gilded Duelist Belial','Greatsword Sovereign Belial'},
        raven={'Venomwing Raven','Stormwing Raven','Bloodfeather Raven',
            'Abyss-Wing Raven','Gilded Valkyrie Raven','Eclipse Wing Raven'},
        elder={'Overgrown Elder Naytiba','Frozen Elder Naytiba','Blood Elder Naytiba',
            'Nightmare Elder Naytiba','God-Mind Elder Naytiba','Primordial Elder Naytiba'},
        unidentified={'Thorn-Sickle Naytiba','Storm-Sickle Naytiba','Blood Reaper Naytiba',
            'Void Sickle Naytiba','Golden Orb Naytiba','Unknown Apex Naytiba'},
        providence={'Overgrown Providence','Storm-Array Providence','Crimson Protocol Providence',
            'Void Engine Providence','Gilded Ark Providence','Judgement Providence'},
        mann={'Venom-Edge Mann','Thunder-Hammer Mann','Bloodsworn Mann',
            'Shadow Guard Mann','Golden Bodyguard Mann','Last Guard Mann'},
        scarlet={'Thorned Scarlet','Storm-Veiled Scarlet','True Scarlet',
            'Eclipse Scarlet','Gold-Crowned Scarlet','Blood Moon Empress Scarlet'},
    },
    -- The SBO sign-in's notices (online/auth/auth.lua): each state of the sign-in, a public session's host
    -- without a valid sign-in, a player refused for want of one. %s in banned: the server's reason (60 bytes at
    -- most) or no_reason.
    auth={signing='Signing in to SBO for public play.',
        ok='Signed in to SBO: public play is open.',
        banned='SBO has banned this account from public play: %s',
        no_reason='no reason given',
        unreachable='The SBO server does not answer: public play stays closed until it does. Friends only and '
            ..'Invitation sessions still work.',
        expired='Your SBO sign-in expired: public play stays closed until the server answers. Friends only and '
            ..'Invitation sessions still work.',
        host_bad="Could not join: that public session's host has no valid SBO sign-in.",
        player_refused='A player without a valid SBO sign-in was refused.',
        integrity='SBO\'s files differ from version %s. Reinstall SBO to play Online. Friends only and Invitation '
            ..'sessions still work.',
        update='SBO %s is out. Update SBO to play Online. Friends only and Invitation sessions still work.'},
    -- The SBO shared world's notices (online/mmo/mmo.lua): joined with its channel, each refusal of the join, banned
    -- with the ban's end date (YYYY-MM-DD) or no_end, the loss of the server after 60 s; removed: the server's
    -- movement referee ended her session (realm wire 5's bye removed).
    mmo={
        joined='Joined the shared world, channel %d.',
        refused='The SBO server refused the join.',
        banned='SBO has banned this account from the shared world. End of the ban: %s.',
        no_end='none',
        update='Update SBO to join the shared world.',
        no_region='No shared world on this map.',
        host_absent='Your host is not in the shared world.',
        full='The shared world is full.',
        unreachable='The SBO server cannot be reached. Friends only and Invitation sessions still work.',
        replaced='You joined the shared world from another game.',
        lost='Lost the SBO server. Your game goes on alone.',
        name_required='Choose an SBO name to join the shared world: type sbo name followed by the name you want.',
        kicked='Staff removed you from the shared world.',
        removed='The SBO server took you out of the shared world after a movement check. SBO joins again once the server allows it.'},
    -- Her SBO name (online/mmo/mmo.lua, rule.lua): the Online page's block, sbo name's answers.
    sboname={
        head='SBO name',
        row='Name',
        unknown='Not read yet',
        none='None',
        about='The name other players see in the shared world and in Public sessions. Select to read it again. To choose one, type sbo name followed by the name in the console.',
        shown='Your SBO name: %s.',
        empty='You have no SBO name yet. Type sbo name followed by the name you want.',
        reset='Staff reset your SBO name. Type sbo name followed by a new name.',
        sanction='A name sanction holds: you cannot choose a name for now.',
        locked='Your SBO name is your permanent SBO ID: only staff can change it.',
        set='Your SBO name is now %s.',
        length='A name has 3 to 16 characters, 2 to 8 in Chinese, Japanese or Korean.',
        chars='This name holds a character SBO names do not take.',
        mixed_scripts='This name mixes two alphabets. Use one.',
        digits='A name has at most 4 digits and never starts with one.',
        separators='Spaces, hyphens and apostrophes go between two letters, 2 at most.',
        reserved='This name is reserved.',
        blocked='This name is not allowed.',
        taken='Another player already has this name.',
        too_soon='You can change your name again on %s.',
        rate_limited='Too many name requests. Wait one minute.',
        refused='The SBO server refused the name request.',
        unreachable='The SBO server cannot be reached.',
        busy='A name request is already running.'},
    -- The staff tools (online/staff/): the Online page's block, sbo gm's answers.
    staff={
        head='Staff',
        role='Role',
        admin='Admin',
        moderator='Moderator',senior='Senior moderator',junior='Junior moderator',
        about='Your staff role on SBO. Type sbo gm in the console for the staff commands. Each action needs a reason and goes into the moderation log.',
        watch='Hidden watch',
        on='On',
        off='Off',
        watch_about='The other players of your channel do not see you. Your chat is dropped. A change restarts your shared world session.',
        slot='Slot %d',
        slot_about='Type sbo gm who %d for this player\'s profile. Type sbo gm tp %d to teleport to them.',
        not_staff='You are not staff on this account.',
        me='Staff role: %s.',
        confirm='%s: type the same command again within 10 s to confirm.',
        done='Done: %s',
        refused='Refused: %s',
        world='The world server did not answer: %s',
        unknown='Unknown result. Check the moderation log before you try again.',
        rate_limited='Too many staff requests. Wait one minute.',
        bad_request='The server did not accept this request.',
        usage='Nothing was sent: this command has a word that is not valid.',
        reason='Nothing was sent: the reason is too long or holds a character the server does not take.',
        unreachable='The SBO server cannot be reached.',
        busy='A staff request is already running.',
        no_slot='No player in slot %d of your channel.',
        profile='Profile of %s. Sanctions in force: %s.',
        tp_go='Teleport to %s asked.',
        tp_busy='Teleport refused now: a cutscene, photo mode, a menu, a fight, a load or another travel.',
        tp_failed='Teleport failed. UE4SS.log says why.',
        tp_elsewhere='That player is on another map (%s, channel %d). Go there first, then try again.',
        tp_absent='That player left the shared world.',
        tp_no_seat='Join the shared world first (sbo realm on).',
        tp_no_place='That player\'s place is not known yet. Try again in a few seconds.',
        tp_move_group='Leave your group first. A staff teleport moves you alone.',
        tp_move_not_host='Leave your group first. A staff teleport moves you alone.',
        tp_move_no_channel='That channel closed. Try again.',
        tp_move_cooldown='You changed channel less than 30 s ago. Try again soon.',
        tp_move_busy='You cannot change channel during a fight, a cutscene or photo mode.',
        tp_move_full='That channel is full, even with the staff seats.',
        none='none'},
    -- Announcements and notices (online/notices/): the banner's heads, the Online page's Notices block, each
    -- notice's line, the Appeal row under a sanction that keeps the sign-in and the SBO server's answers to it.
    notices={head='Notices',refresh='Read again',
        about='Notices from SBO staff about your account. Select to read them again from the SBO server.',
        unread='Not read yet',none='None',new='New',
        asked='Reading your notices from the SBO server.',
        signed_out='Sign in to SBO first: choose Online on the title menu.',
        failed='The SBO server did not answer. Select to try again.',
        arrived_one='1 new notice. Read it on the Online tab of the pause menu.',
        arrived='%d new notices. Read them on the Online tab of the pause menu.',
        at='Written on %s.',
        kinds={sanction='Sanction',lift='Sanction lifted',appeal_answer='Appeal answer',report_outcome='Report outcome',
            name_reset='Name reset',removal='Removed from the shared world',message='Staff message',
            character_rename='Character renamed',other='Notice'},
        scopes={chat='Chat',build='Building',name='Name',play='Play',note='Note',warning='Warning'},
        levels={info='Announcement',warn='Warning',urgent='Urgent'},
        sanction='%s sanction from %s to %s. Reason: %s',no_end='no end',
        lift='%s sanction lifted. Reason: %s',
        appeal_kept='Staff kept the sanction after your appeal. Their answer: %s',
        appeal_lifted='Staff lifted the sanction after your appeal. Their answer: %s',
        report_acted='Staff acted on the case your report joined.',
        report_closed='Staff closed the case your report joined with no action.',
        name_reset='Staff reset your SBO name. Reason: %s',
        removal='An SBO check took you out of the shared world for one session.',
        character_rename='Staff renamed your character %s to %s. Reason: %s',
        appeal='Appeal',
        appeal_about='Ask SBO staff to review this sanction. Each sanction takes one appeal, within 6 months of the decision. A staff member who did not decide it answers with a notice.',
        appeal_confirm='Select again within 3 s to send your appeal.',
        appeal_sending='Sending your appeal to the SBO server.',
        appeal_sent='Appeal sent. The staff answer comes as a notice.',
        appeal_twice='This sanction was already appealed.',
        appeal_late='Too late to appeal: more than 6 months passed since the decision.',
        appeal_failed='The SBO server did not take your appeal. Select to try again.',
        newer='This notice needs a newer SBO to show.'},
    -- The sanction card (online/notices/ui/card.lua): SB's popup over the paused game when staff remove her from the
    -- shared world or ban her from Online, at a refused sign-in too; the chat mute's notice on the banner. It never
    -- names a staff member.
    card={title_kick='Removed from the shared world',title_ban='Banned from Online',reason='Reason: %s',
        rule='Rule %s',ends='Ends %s',permanent='Permanent',signed='SBO staff',signed_case='SBO staff, case %s',
        appeal='You can appeal from the Notices page.',button='Return to title',
        owner_body='The owner of the Steam license you play on is banned from Online.',
        owner_wait='You can play Online again when that ban ends.',
        mute_head='Muted in the chat until %s',mute_head_permanent='Muted in the chat',
        chat_open='The chat is open again.',no_reason='No reason given.'},
}
