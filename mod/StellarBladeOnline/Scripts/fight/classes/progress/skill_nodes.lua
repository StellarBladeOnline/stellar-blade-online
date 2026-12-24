-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/skill_nodes.lua: every class skill, its numbers and its nodes, data only. steps.lua turns the
-- steps bought into numbers. A skill of burst/skills.lua, by its id:
--   cost, cooldown  its Burst and the seconds between two starts from its button
--   row       the row asked with a skill that is no tool of classes.lua. Without one the game does all of it
--   numbers   by name {base, 'Row.Field', ...}: the fields of SBO's own rows that hold it, without SBOClass_. factor:
--             the field holds the number times that (-1 for damage and the mark, 100 for metres). A base {a, b, c}, one
--             value a tier band (tools/use.lua), has one field for each.
--   near, active  the names of the numbers that are its reach and the seconds it runs. Without one classes.lua's holds.
--   more      the number, or the numbers, that a filler raises
--             burst is what the skill gives back of its cost at a start from its button (tools/use.lua)
--   renew     it may start again while it runs: its rows replace themselves
--   passive   three nodes, at the tiers 2, 4 and 6. The others have six, at the tiers 1 to 6.
--   nodes     each bought in 10 steps:
--     to      what numbers, cost and cooldown are after it. Each step is a tenth of the way.
--     (none)  a filler: each of its first 9 steps makes more 1 % larger
--     also    a row asked with the skill from its first step on, {a, b, c} by tier band
--     last    what comes with its tenth step, also in a node with a to. Its also is a row asked with the skill.
--             Anything else there is a value of the skill from then on: charges, third (a row asked with every third
--             start), a mark that is true
--     sold    how many of its steps can be bought, where the rest of it does not exist yet (nil: 10)
-- No two skills name the same field.
local SPEED=require('fight.classes.rows.list').SPEED -- A stasis row holds its seconds times this.
return {
    heal_pulse={cost=500,cooldown=12,more='heal',
        numbers={heal={35,'HealPulse.CalculationValue'},shield={0,'PulseShield.CalculationValue'},
            later={0,'AfterGlow.CalculationValue'}},
        nodes={{to={cooldown=9}},{to={heal=45}},{to={shield=40},also=9101201},{to={later=15},also=9101112},
            {last={charges=2}},{to={heal=100},last={also=9101320}}}},
    vital_strike={cost=600,cooldown=8,
        numbers={rate={6,'VitalStrike.AttackDamageRate','VitalStrike.ShieldAttackDamageRate'},
            heal={15,'VitalHeal.CalculationValue'},shield={0,'StrikeShield.CalculationValue'}},
        nodes={{to={cooldown=6}},{to={heal=20}},{to={shield=15}},{to={rate=7.5}},{to={cost=450}},
            {to={heal=40},last={over=true}}}},
    purge={cost=400,cooldown=10,
        numbers={less={25,'Purge.CalculationValue'},time={6,'Purge.LifeTime'},heal={0,'PurgeHeal.CalculationValue'},
            safe={0,'PurgeGuard.LifeTime'},burst={0}},
        nodes={{to={cooldown=8}},{to={time=9}},{to={heal=10},also=9101325},{to={less=35}},{to={safe=5},also=9101326},
            {to={burst=200}}}},
    -- Six heals of a sixth each. beat: the seconds in which all six come. Its row ends shortly before a seventh.
    revive={row=9101328,cost=1200,cooldown=60,
        numbers={heal={80,'ReviveHeal.CalculationValue',factor=1/6},time={6,'Revive.LifeTime',factor=6.9/6},
            beat={6,'Revive.LoopIntervalTime',factor=1/6},cover={0,'ReviveCover.CalculationValue'},
            now={0,'ReviveNow.CalculationValue'}},
        nodes={{to={cooldown=50}},{to={time=4,beat=4}},{to={heal=100}},{to={cover=35},also=9101331},{to={cost=900}},
            {to={now=100},also=9101330}}},
    mending_field={cost=600,cooldown=15,more='heal',
        numbers={heal={2.5,'FieldHeal.CalculationValue'},shield={0,'FieldShield.CalculationValue'},
            size={4,'FieldTarget.FarDistance',factor=100},cover={0,'FieldCover.CalculationValue'}},
        nodes={{to={cooldown=12}},{to={shield=40},also=9101208},{to={size=6}},{to={cover=10}},{last={charges=2}},
            {to={heal=3.75},sold=9}}},
    sentry={cost=500,cooldown=12,more='hit',active='time',renew=true,
        numbers={time={12,'Sentry.LifeTime','SentryTwo.LifeTime'},hit={0.5,'SentryHit.CalculationValue',factor=-1},
            every={1,'Sentry.LoopIntervalTime','SentryTwo.LoopIntervalTime'}},
        nodes={{to={cooldown=10}},{to={time=16}},{to={hit=0.7}},{to={every=0.7}},{last={also=9101209}},{sold=9}}},
    shield_boost={cost=500,cooldown=18,active='time',renew=true,
        numbers={time={15,'ShieldUp.LifeTime','ShieldFlow.LifeTime'},more={0.5,'ShieldUp.CalculationValue'},
            again={0,'ShieldAgain.CalculationValue'},drip={0,'ShieldDrip.CalculationValue'}},
        nodes={{to={cooldown=15}},{to={time=20}},{to={more=0.75}},{to={again=100},also=9101210},{to={cost=400}},
            {to={drip=5},also=9101211}}},
    brace={cost=400,cooldown=15,more='time',active='time',
        numbers={time={8,'Brace.LifeTime','BraceAttack.LifeTime','BraceSteady.LifeTime'},
            less={35,'Brace.CalculationValue'},shield={0,'BraceShield.CalculationValue'},
            attack={0,'BraceAttack.CalculationValue'}},
        nodes={{to={cooldown=13}},{to={time=10}},{to={less=45}},{to={shield=40},also=9101213},{last={charges=2}},
            {to={attack=0.2},also=9101214,last={also=9101389}}}},
    challenge={cost=300,cooldown=12,active='time',
        numbers={time={6,'Dare.LifeTime','DareGuard.LifeTime','DareMark.LifeTime'},
            reach={12,'DareFilter.FarDistance',factor=100},less={10,'DareGuard.CalculationValue'},
            fill={0,'DareFill.CalculationValue'},mark={0,'DareMark.CalculationValue',factor=-1}},
        nodes={{to={cooldown=10}},{to={reach=16}},{to={time=8}},{to={fill=5}},{to={less=20}},{to={mark=20}}}},
    guard_slam={cost=600,cooldown=10,
        numbers={rate={6,'GuardSlam.AttackDamageRate','GuardSlam.ShieldAttackDamageRate'},
            reach={5,'SlamFilter.FarDistance',factor=100},
            fill={15,'Slam1.CalculationValue','Slam2.CalculationValue','Slam3.CalculationValue'},
            fourth={15,'Slam4.CalculationValue'},balance={0,'SlamBalance.CalculationValue',factor=-1}},
        nodes={{to={cooldown=8}},{to={rate=7.5}},{to={fill=20,fourth=0}},{to={reach=7}},{to={cost=450}},
            {to={rate=8.5},last={balance=3}}}},
    barrier={cost=500,cooldown=15,more='time',active='time',renew=true,
        numbers={time={10,'Barrier.LifeTime','Cover.LifeTime','BarrierSlow.LifeTime'},
            less={0,'Cover.CalculationValue'},shield={0,'BarrierShield.CalculationValue'}},
        nodes={{to={cooldown=12}},{to={time=14}},{to={less=15},also=9101143},{to={shield=40},also=9101215},
            {last={also=9101216}},{to={less=30}}}},
    beta_battery={cost=500,cooldown=20,more='beta',
        numbers={beta={300,'Battery.CalculationValue'},heal={0,'BatteryHeal.CalculationValue'},
            shield={0,'BatteryShield.CalculationValue'}},
        nodes={{to={cooldown=17}},{to={beta=400}},{to={heal=10},also=9101217},{to={shield=40},also=9101218},
            {last={charges=2}},{sold=9}}},
    shockwave={cost=500,cooldown=8,more='hit',near='reach',
        numbers={hit={4.5,'ShockwaveHit.CalculationValue',factor=-1},reach={6,'ShockFilter.FarDistance',factor=100},
            again={0,'ShockAgainHit.CalculationValue',factor=-1}},
        nodes={{to={cooldown=6}},{to={hit=6}},{to={reach=9}},{to={again=6},also=9101219},{last={charges=2}},
            {last={third=9101443}}}},
    ricochet={cost=500,cooldown=18,more='hit',active='time',
        numbers={time={10,'Ricochet.LifeTime','RicochetStorm.LifeTime'},
            hit={0.35,'RicochetHit.CalculationValue',factor=-1},
            size={6,'RicochetFilter.FarDistance',factor=100},
            heal={0,'RicochetHeal.CalculationValue','RicochetAgainHeal.CalculationValue'}},
        nodes={{to={cooldown=15}},{to={time=14}},{to={hit=0.5}},{to={size=9}},{to={heal=0.5}},
            {last={also=9101444}}}},
    drop_strike={row=9101466,cost=600,cooldown=10,
        numbers={rate={8,'DropStrike.AttackDamageRate','DropStrike.ShieldAttackDamageRate'},
            breaks={30,'DropBreak.CalculationValue',factor=-1},boss={15,'DropBreakBoss.CalculationValue',factor=-1},
            stun={0.1,'DropStun.LifeTime'},elite={0.1,'DropStunElite.LifeTime'},
            extra={0,'MeteorHit.CalculationValue',factor=-1}},
        nodes={{to={cooldown=8}},{to={rate=10}},{to={stun=1.5,elite=0.75},also=9101451},{to={breaks=45,boss=22.5}},
            {to={cost=450}},{to={extra=5},also=9101453,last={meteor=true}}}},
    -- most: the seconds that kills can make it last in all.
    frenzy={row=9101458,cost=600,cooldown=20,active='time',renew=true,
        numbers={time={8,'Frenzy.LifeTime'},stack={0.02,'FrenzyStack.CalculationValue'},
            heal={0,'FrenzyHeal.CalculationValue'},
            speed={0,'Frenzy.CalculationValue','FrenzyMore.CalculationValue'},kill={0},most={20}},
        nodes={{to={cooldown=17}},{to={time=11}},{to={stack=0.03}},{to={heal=1}},{to={speed=10}},{to={kill=2}}}},
    scanner={cost=400,cooldown=15,more='time',active='time',renew=true,
        numbers={time={10,'Mark.LifeTime'},mark={26,'Mark.CalculationValue',factor=-1}},
        nodes={{to={cooldown=12}},{to={time=14}},{to={mark=35}},{last={also=9101222}},{to={cost=300}},
            {to={mark=45},sold=9}}},
    long_shot={cost=600,cooldown=10,more='hit',near='reach',active='after',
        numbers={hit={7,'LongShotHit.CalculationValue',factor=-1},
            after={1,'LongShot.StartDelayTime','LongShotLock.StartDelayTime','DroneShot.StartDelayTime',
                'DroneShotLock.StartDelayTime'},
            reach={40,'One4000.FarDistance','Lock4000.FarDistance',factor=100}},
        nodes={{to={cooldown=8}},{to={hit=9}},{to={after=0.4}},{to={reach=60}},{last={charges=2}},{sold=0}}},
    counter_window={cost=300,cooldown=15,more='time',active='time',
        numbers={time={8,'Counter.LifeTime'},longer={0.1,'Counter.CalculationValue'},
            balance={1,'CounterBalance.CalculationValue',factor=-1},
            strike={0,'CounterStrike.CalculationValue',factor=-1}},
        nodes={{to={cooldown=13}},{to={time=11}},{to={longer=0.14}},{last={dodge=true}},{to={strike=1.5}},
            {last={balance=2,extend=true}}}},
    surge={cost=600,cooldown=20,active='time',
        numbers={time={10,'Surge.LifeTime','SurgeSpeed.LifeTime'},attack={0.15,'Surge.CalculationValue'},
            heal={1.5,'SurgeHeal.CalculationValue'},shield={0,'SurgeShield.CalculationValue'},
            speed={0,'SurgeSpeed.CalculationValue'}},
        nodes={{to={cooldown=17}},{to={time=13}},{to={attack=0.25}},{to={shield=40},also=9101223},{to={heal=2}},
            {to={speed=15},also=9101513,last={extend=true}}}},
    blink_strike={cost=500,cooldown=8,more='rate',
        numbers={rate={5,'BlinkStrike.AttackDamageRate','BlinkStrike.ShieldAttackDamageRate'},
            reach={15,'BlinkFilter.FarDistance','BlinkLock.FarDistance','BlinkNext.FarDistance',factor=100},
            crit={0,'BlinkCrit.CalculationValue'}},
        nodes={{to={cooldown=6}},{to={rate=6.5}},{to={reach=20}},{to={crit=100},last={cast='SBOClass_BlinkVanish'}},
            {last={charges=2}},{last={also=9101509}}}},
    afterimage={cost=400,cooldown=15,more='time',active='time',
        numbers={time={6,'Afterimage.LifeTime','AfterTwo.LifeTime','AfterClock.LifeTime'},stun={2,'AfterStun.LifeTime'},
            elite={1,'AfterStunElite.LifeTime'},shield={0,'AfterShield.CalculationValue'},
            strike={0,'AfterStrike.CalculationValue',factor=-1}},
        nodes={{to={cooldown=12}},{to={time=8}},{to={stun=3,elite=1.5}},{to={shield=20}},{last={also=9101503}},
            {to={strike=3}}}},
    stasis={cost=500,cooldown=15,more={'normal','elite','boss'},active='normal',renew=true,
        numbers={normal={{4,3,2},'StasisA1.LifeTime','StasisB1.LifeTime','StasisC1.LifeTime',factor=SPEED},
            elite={{2.5,1.9,1.3},'StasisA2.LifeTime','StasisB2.LifeTime','StasisC2.LifeTime',factor=SPEED},
            boss={{1.5,1.1,0.8},'StasisA3.LifeTime','StasisB3.LifeTime','StasisC3.LifeTime',factor=SPEED},
            beta={0,'StasisBeta.CalculationValue'}},
        nodes={{to={cooldown=12}},{to={beta=100},also=9101224},
            {to={normal={4,4,3},elite={2.5,2.5,1.9},boss={1.5,1.5,1.1}}},{last={also={9101225,9101226,9101227}}},
            {last={charges=2}},{sold=0}}},
    shield_breaker={cost=500,cooldown=10,near='reach',
        numbers={breaks={35,'BreakerHit.CalculationValue',factor=-1},
            boss={20,'BreakerBoss.CalculationValue',factor=-1},reach={6,'BreakerFilter.FarDistance',factor=100},
            stun={0.1,'BreakerStun.LifeTime'},elite={0.1,'BreakerStunElite.LifeTime'},
            shield={0,'BreakerShield.CalculationValue'}},
        nodes={{to={cooldown=8}},{to={breaks=45,boss=25}},{to={stun=1.5,elite=0.75},also=9101229},
            {to={shield=40},also=9101228},{to={reach=9}},{sold=0}}},
    slow_field={cost=600,cooldown=18,more='time',near='reach',active='time',
        numbers={time={{8,6,4},'SlowA.LifeTime','SlowB.LifeTime','SlowC.LifeTime'},
            reach={9,'SlowArea.FarDistance',factor=100},heal={0,'SlowHeal.CalculationValue'}},
        nodes={{to={cooldown=15}},{to={heal=10},also=9101232},{to={time={8,8,6}}},{sold=0},{to={reach=13.5}},
            {sold=9}}},
    second_wind={passive=true,cooldown=240,
        numbers={heal={45,'SecondWindHeal.CalculationValue'}},
        nodes={{to={heal=60}},{to={cooldown=180}},{to={cooldown=120},sold=9}}},
    -- extra: percent stronger. share: the percent of her max HP under which it works.
    triage={passive=true,numbers={extra={30},share={35},less={0}},
        nodes={{to={extra=40}},{to={share=50}},{to={less=50}}}},
    -- sooner: the seconds it takes off Heal pulse.
    good_timing={passive=true,numbers={heal={3},sooner={0}},nodes={{to={heal=4}},{to={heal=5}},{to={sooner=2}}}},
    -- extra: percent of what the potion heals. clear: a potion ends what Purge ends. free: every potion of so many as
    -- count says comes back.
    field_medic={passive=true,more='extra',numbers={extra={20},count={2}},
        nodes={{to={extra=30}},{last={clear=true}},{last={free=true}}}},
    -- dodge: the share of a parry's shield that a dodge gives.
    counter_plate={passive=true,
        numbers={shield={10},dodge={0},half={0,'Riposte.CalculationValue'}},
        nodes={{to={shield=14}},{to={dodge=100}},{to={half=50}}}},
    -- below: the percent of her max HP up to which it works.
    stand_together={passive=true,numbers={less={8},below={100}},
        nodes={{to={less=10}},{to={less=12}},{to={less=16}}}},
    -- boss: the balance a boss loses. again: the seconds between two times that it fills the shield.
    last_plate={passive=true,cooldown=45,
        numbers={stun={0.1,'PlateStun.LifeTime'},elite={0.1,'PlateStunElite.LifeTime'},
            boss={0,'PlateBoss.CalculationValue',factor=-1},refill={0},again={90}},
        nodes={{to={cooldown=35}},{to={stun=1.5,elite=0.75,boss=1}},{to={refill=100}}}},
    -- each, hit: percent less damage taken and percent more dealt for each enemy within size metres. most, hits: the most
    -- of them.
    surrounded={passive=true,numbers={each={5},most={20},size={8},hit={0},hits={0}},
        nodes={{to={each=6,most=24}},{to={size=10}},{to={most=30,hit=3,hits=15}}}},
    -- sooner: the seconds a kill takes off every active skill. boss: a boss's broken shield counts as a kill.
    chain_reaction={passive=true,more='sooner',numbers={sooner={2},burst={0}},
        nodes={{to={sooner=3}},{last={boss=true}},{to={burst=80}}}},
    -- deals: percent more damage to an enemy with less than under percent of its HP. The game reads under as a whole
    -- number.
    executioner={passive=true,numbers={deals={20,'ExecutionerMark.CalculationValue',factor=-1},
            under={30,'ExecutionerMark.ConditionActive_ActorStatCheckValue1'}},
        nodes={{to={deals=25}},{to={under=40}},{to={deals=40}}}},
    -- two: it counts for two hits.
    momentum={passive=true,more='bonus',
        numbers={bonus={0.5,'Momentum.CalculationValue','MomentumTwo.CalculationValue'},
            time={10,'Momentum.LifeTime','MomentumTwo.LifeTime'}},
        nodes={{to={bonus=0.65}},{last={two=true}},{to={bonus=1}}}},
    -- elite: what an elite or a boss heals on top. over: what is over her max HP fills the shield.
    blood_rush={passive=true,more='heal',numbers={heal={3},elite={0}},
        nodes={{to={heal=4}},{to={elite=6}},{last={over=true}}}},
    rhythm={passive=true,numbers={burst={100},heal={0}},nodes={{to={burst=130}},{to={heal=2}},{to={burst=200}}}},
    quick_hands={passive=true,numbers={sooner={1},beta={0}},
        nodes={{to={sooner=1.5}},{to={beta=20}},{to={sooner=2.5}}}},
    -- Percent more damage for every so many hits, the most of it and the seconds it stays. half: a hit taken takes half.
    flow={passive=true,more='add',numbers={add={3},most={15},hits={5},hold={10}},
        nodes={{last={hits=4}},{to={most=21}},{to={most=30},last={half=true}}}},
    -- Over 50 % HP power and speed, at 50 % and under it guard. both: all of it at any HP.
    even_keel={passive=true,numbers={power={10},guard={10},speed={0}},
        nodes={{to={power=12,guard=12}},{to={speed=5}},{to={power=15,guard=15},last={both=true}}}},
}
