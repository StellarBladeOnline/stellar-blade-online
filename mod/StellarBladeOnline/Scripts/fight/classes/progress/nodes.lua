-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/nodes.lua: the 96 nodes of the class trees, data only. LIST: by class id, three branches of
-- four nodes. A branch is named after its tool (tool). The last branch of two-tool classes has none: both tools. Node n
-- of every branch costs n points and needs node n-1. Node 3 also needs escalation tier 2, node 4 tier 4 (TIER).
-- A node: id (its name's key, two words at most), then what it changes by tool id:
--   cooldown  seconds added to the tool's cooldown
--   row, lock, active, near  in place of classes.lua's, with the same meaning
--   charges   uses the tool can hold
--   also      a row asked with the tool, or {row=, after= seconds later, lock= its row on the locked enemy
--             within near=}
--   start     a tool of the same class started with it: its row as the player has it, none of its other effects
--   again     the tool's own row asked again that many seconds later
--   off       {tool id = seconds its cooldown loses}, math.huge for ready at once
-- tree.lua adds them up.
local R={ -- The tables and IDs of the nodes' own rows by name, without SBOClass_. Some only serve another row.
    EffectTable={
        HealSome=9101101,ShieldSome=9101102,BetaSome=9101103,
        HealPulse2=9101111,AfterGlow=9101112,SecondWind2=9101113,SecondWindHeal3=9101114,SecondWind3=9101115,
        SecondWindHeal4=9101116,SecondWind4=9101117,
        Sentry2=9101121,SentryHit3=9101122,Sentry3=9101123,Sentry4=9101124,
        ShieldUp2=9101131,ShieldUp3=9101132,Brace2=9101133,Brace3=9101134,
        Battery2=9101141,Barrier2=9101142,Cover=9101143,
        Ricochet2=9101151,RicochetArea3=9101153,Ricochet3=9101154,ShockHit2=9101155,Shock2=9101156,Shock3=9101157,
        AttackUp=9101158,
        Mark2=9101161,Scan2=9101162,Mark3=9101163,Scan3=9101164,ShotHit2=9101165,Shot2=9101166,Shot3=9101167,
        Counter2=9101171,Counter3=9101172,Surge2=9101173,Surge3=9101174,SurgeHeal4=9101175,Surge4=9101176,
        BreakerHit2=9101181,BreakerBoss2=9101182,Breaker2=9101183,Breaker3=9101184,
        -- Scan2, Scan3, Shot2 and Shot3 on the enemy EVE is locked on to (classes.lua's lock).
        Scan2Lock=9101191,Scan3Lock=9101192,Shot2Lock=9101193,Shot3Lock=9101194},
    TargetFilterTable={Area900=9101906},
}
local E=R.EffectTable
-- Rows of classes.lua's tools that another class's node asks too.
local FILL,BARRIER,SHOCKWAVE,SCAN,SCAN_LOCK,SLOW=9101022,9101032,9101044,9101051,9101055,9101096
return {ROWS=R,TIER={[3]=2,[4]=4},LIST={
    vitalist={
        {tool='heal_pulse',
            {id='quick_pulse',heal_pulse={cooldown=-5}},
            {id='deep_pulse',heal_pulse={row=E.HealPulse2}},
            {id='shield_pulse',heal_pulse={also=E.ShieldSome}},
            {id='twin_pulse',heal_pulse={charges=2}}},
        {tool='second_wind',
            {id='early_wind',second_wind={cooldown=-20}},
            {id='long_wind',second_wind={row=E.SecondWind2,active=120}},
            {id='strong_wind',second_wind={row=E.SecondWind3}},
            {id='hard_return',second_wind={row=E.SecondWind4}}},
        {
            {id='field_medic',heal_pulse={off={second_wind=10}}},
            {id='fresh_start',second_wind={off={heal_pulse=math.huge}}},
            {id='beta_pulse',heal_pulse={also=E.BetaSome}},
            {id='after_glow',heal_pulse={also=E.AfterGlow}}}}, -- The row waits its 5 s itself.
    overseer={
        {tool='mending_field',
            {id='quick_field',mending_field={cooldown=-6}},
            {id='shield_field',mending_field={also=E.ShieldSome}},
            {id='still_field',mending_field={also=SLOW}},
            {id='twin_field',mending_field={charges=2}}},
        {tool='sentry',
            {id='quick_sentry',sentry={cooldown=-5}},
            {id='long_sentry',sentry={row=E.Sentry2,active=16}},
            {id='heavy_sentry',sentry={row=E.Sentry3}},
            {id='rapid_sentry',sentry={row=E.Sentry4}}},
        {
            {id='shared_watch',sentry={off={mending_field=8}}},
            {id='safe_post',mending_field={off={sentry=8}}},
            {id='guard_post',sentry={also=BARRIER}},
            {id='full_post',mending_field={start='sentry'}}}},
    exoguard={
        {tool='shield_boost',
            {id='quick_shield',shield_boost={cooldown=-5}},
            {id='long_shield',shield_boost={row=E.ShieldUp2,active=20}},
            {id='thick_shield',shield_boost={row=E.ShieldUp3}},
            {id='second_fill',shield_boost={also={row=FILL,after=10}}}},
        {tool='brace',
            {id='quick_brace',brace={cooldown=-4}},
            {id='long_brace',brace={row=E.Brace2,active=10}},
            {id='firm_brace',brace={row=E.Brace3}},
            {id='twin_brace',brace={charges=2}}},
        {
            {id='shield_brace',brace={also=E.ShieldSome}},
            {id='linked_plates',shield_boost={off={brace=6}},brace={off={shield_boost=6}}},
            {id='shot_plates',brace={also=BARRIER}},
            {id='ram',shield_boost={also=SHOCKWAVE}}}},
    mechanist={
        {tool='beta_battery',
            {id='quick_battery',beta_battery={cooldown=-6}},
            {id='big_battery',beta_battery={row=E.Battery2}},
            {id='warm_battery',beta_battery={also=E.ShieldSome}},
            {id='twin_battery',beta_battery={charges=2}}},
        {tool='barrier',
            {id='quick_barrier',barrier={cooldown=-5}},
            {id='long_barrier',barrier={row=E.Barrier2,active=14}},
            {id='thick_cover',barrier={also=E.Cover}},
            {id='slow_cover',barrier={also=SLOW}}},
        {
            {id='charged_cover',barrier={also=E.BetaSome}},
            {id='linked_tools',beta_battery={off={barrier=6}},barrier={off={beta_battery=6}}},
            {id='salvage',beta_battery={also=E.HealSome}},
            {id='spare_parts',beta_battery={cooldown=-6},barrier={cooldown=-6}}}},
    descender={
        {tool='ricochet',
            {id='quick_ricochet',ricochet={cooldown=-4}},
            {id='long_ricochet',ricochet={row=E.Ricochet2,active=14}},
            {id='hard_ricochet',ricochet={row=E.Ricochet3}},
            {id='opening_shock',ricochet={start='shockwave'}}},
        {tool='shockwave',
            {id='quick_shock',shockwave={cooldown=-3}},
            {id='strong_shock',shockwave={row=E.Shock2}},
            {id='wide_shock',shockwave={row=E.Shock3,near=9}},
            {id='after_shock',shockwave={again=2}}},
        {
            {id='shock_feed',shockwave={off={ricochet=5}}},
            {id='blood_shock',shockwave={also=E.HealSome}},
            {id='hot_blood',ricochet={also=E.AttackUp}},
            {id='twin_shock',shockwave={charges=2}}}},
    lancer={
        {tool='scanner',
            {id='quick_scan',scanner={cooldown=-4}},
            {id='long_mark',scanner={row=E.Scan2,lock=E.Scan2Lock,active=14}},
            {id='deep_mark',scanner={row=E.Scan3,lock=E.Scan3Lock}},
            {id='marked_shot',scanner={start='long_shot'}}},
        {tool='long_shot',
            {id='quick_reload',long_shot={cooldown=-4}},
            {id='heavy_shot',long_shot={row=E.Shot2,lock=E.Shot2Lock}},
            {id='short_breath',long_shot={row=E.Shot3,lock=E.Shot3Lock,active=0.4}},
            {id='double_shot',long_shot={again=2}}},
        {
            {id='shot_feed',long_shot={off={scanner=5}}},
            {id='calm_breath',scanner={also=E.HealSome}},
            {id='beta_scope',scanner={also=E.BetaSome}},
            {id='spare_round',long_shot={charges=2}}}},
    tachyon={
        {tool='counter_window',
            {id='quick_counter',counter_window={cooldown=-3}},
            {id='long_counter',counter_window={row=E.Counter2,active=11}},
            {id='wide_counter',counter_window={row=E.Counter3}},
            {id='time_slip',counter_window={also=SLOW}}},
        {tool='surge',
            {id='quick_surge',surge={cooldown=-6}},
            {id='long_surge',surge={row=E.Surge2,active=13}},
            {id='strong_surge',surge={row=E.Surge3}},
            {id='deep_surge',surge={row=E.Surge4}}},
        {
            {id='surge_feed',counter_window={off={surge=6}}},
            {id='surge_guard',surge={also=E.ShieldSome}},
            {id='double_time',surge={start='counter_window'}},
            {id='twin_surge',surge={charges=2}}}},
    splicer={ -- Deep stasis and Long slow: each tier band has the row and the time of the band below.
        {tool='stasis',
            {id='quick_stasis',stasis={cooldown=-5}},
            {id='beta_drain',stasis={also=E.BetaSome}},
            {id='deep_stasis',stasis={row={9101071,9101071,9101072},lock={9101074,9101074,9101075},active={4,4,3}}},
            {id='twin_stasis',stasis={charges=2}}},
        {tool='shield_breaker',
            {id='quick_breaker',shield_breaker={cooldown=-3}},
            {id='deep_breaker',shield_breaker={row=E.Breaker2}},
            {id='stun_breaker',shield_breaker={row=E.Breaker3}},
            {id='leech_breaker',shield_breaker={also=E.ShieldSome}}},
        {tool='slow_field',
            {id='quick_slow',slow_field={cooldown=-5}},
            {id='life_field',slow_field={also=E.HealSome}},
            {id='long_slow',slow_field={row={9101094,9101094,9101095},active={8,8,6}}},
            {id='weak_field',slow_field={also={row=SCAN,lock=SCAN_LOCK,near=15}}}}},
}}
