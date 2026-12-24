-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/skill_variants.lua: the variant of every class skill, by its id, data only. A variant is
-- another way to play the skill: it gives something and takes something. steps.lua puts it on the skill's numbers
-- after the steps bought, while it is on, so the nodes still count. Its name and what it does are the skill's id in
-- the variants table of ui/text/'s classes. Each change, in order:
--   [1]     a number of skill_nodes.lua, cost or cooldown, or a list of them
--   times   the number times that
--   plus    then that added
--   most    then that at most
-- What it does names the numbers of steps.lua's Steps.says in the same order.
return {
    heal_pulse={{'heal',times=1.6},{'cooldown',plus=8}},                       -- Slow pulse
    vital_strike={{'rate',times=1.4},{'heal',times=0}},                        -- Blood price
    purge={{'cooldown',plus=-3},{'less',times=0.5}},                           -- Quick purge
    revive={{'cost',plus=-300},{{'heal','now'},times=0.6}},                    -- Cheap breath
    second_wind={{'cooldown',times=0.5},{'heal',times=0.5}},                   -- Last breath
    triage={{'extra',times=1.5},{'share',times=0.7}},                          -- Last moment
    good_timing={{'heal',times=1.4},{'sooner',times=0}},                       -- Held breath
    field_medic={{'extra',times=1.6},{'count',plus=1}},                        -- Strong dose
    mending_field={{'size',times=1.5},{'heal',times=0.7}},                     -- Wide field
    sentry={{'hit',times=2},{'every',times=2},{'cost',plus=-100}},             -- Heavy sentry
    shield_boost={{'cost',plus=-200},{'time',times=0.5}},                      -- Quick plate
    brace={{'less',times=1.5,most=60},{'time',times=0.5}},                     -- Iron stance: 60 % is the limit of cuts
    challenge={{'time',times=1.5},{'cooldown',plus=4}},                        -- Long grudge
    guard_slam={{'rate',times=1.4},{{'fill','fourth'},times=0}},              -- Full weight
    counter_plate={{'shield',times=2},{'dodge',times=0}},                      -- Parry plate
    stand_together={{'less',times=1.5},{'below',times=0.5}},                   -- Last line
    last_plate={{{'stun','elite'},times=2},{'cooldown',times=1.5}},            -- Heavy plate
    surrounded={{'each',times=1.5},{'size',times=0.5}},                        -- Close ring
    barrier={{'time',times=1.6},{'cost',plus=200}},                            -- Long wall
    beta_battery={{'beta',times=0.5},{'cooldown',times=0.5},{'cost',times=0.5}}, -- Trickle cell
    shockwave={{{'hit','again'},times=1.5},{'reach',times=0.6}},               -- Focused wave
    ricochet={{'hit',times=1.6},{'time',times=0.5}},                           -- Short fuse
    drop_strike={{{'rate','extra'},times=1.4},{'cooldown',plus=4}},            -- Heavy fall
    frenzy={{'stack',times=1.5},{'heal',times=0}},                             -- Cold fury
    chain_reaction={{'sooner',times=1.5},{'burst',times=0}},                   -- Domino
    executioner={{'deals',times=1.5,most=45},{'under',plus=-10}},              -- Last cut
    momentum={{'bonus',times=1.4},{'time',times=0.3}},                         -- Quick answer
    blood_rush={{'heal',times=1.5},{'elite',times=0}},                         -- Small prey
    scanner={{'mark',plus=10,most=45},{'time',times=0.5}},                     -- Bright mark: 45 at most (docs)
    long_shot={{'after',times=0},{'hit',times=0.65}},                          -- Snap shot
    counter_window={{'longer',times=2},{'time',times=0.5}},                    -- Narrow window
    surge={{'attack',times=1.5},{'heal',times=0}},                             -- Red surge
    blink_strike={{'rate',times=1.4},{'reach',times=0.6}},                     -- Close cut
    afterimage={{{'stun','elite'},times=1.5},{'time',times=0.5}},              -- Short shadow
    rhythm={{'burst',times=1.5},{'heal',times=0}},                            -- Hard beat
    quick_hands={{'sooner',times=1.4},{'beta',times=0}},                       -- Light touch
    flow={{'most',times=1.3},{'hold',times=0.5}},                              -- Fast current
    even_keel={{'power',times=1.5},{'guard',times=0}},                         -- High tide
    stasis={{'cost',plus=-200},{{'normal','elite','boss'},times=0.7}},         -- Cheap freeze
    shield_breaker={{'reach',times=1.5},{{'breaks','boss'},times=2/3}},        -- Wide break
    slow_field={{'reach',times=0.75},{'time',times=1.4}},                      -- Deep field
}
