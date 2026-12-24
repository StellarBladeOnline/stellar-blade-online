// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by hand. mod/.../fight/classes/rows/list.lua lists the same rows for the read-back.
// The class skills' batch (kClassesRecipe): 11 TargetFilterTable rows, then 80 EffectTable rows, then the 11 rows of
// the Burst skills, then one CharacterTable row, then the 2 EffectTable rows of Field dressing (9101234, 9101235), then
// the 4 rows of Long Shot's drone shot (2 effects 9101236 and 9101237, a hit result 9102202, a projectile 9102401).
// Then come the 18 EffectTable rows of the passives (9101300 to 9101316, 9101319). Last come the rows of the starter
// classes' skills, one skill after the other, their effects from 9101320 on. The skills of fight/classes/classes.lua start the
// first 45 effects (9101001 to 9101096) and Field. A skill is one row put on EVE (core/effect.lua). She is the caster
// of every row it starts, so the damage counts as hers. The batch needs no pak and nothing of Survival Protocol.
//
// The node steps' rows: 35 effects (AfterGlow 9101112, Cover 9101143, 9101201 to 9101233), 6 filters (9101911 to
// 9101916) and the CharacterTable row (9102301). fight/classes/progress/skill_nodes.lua names each field that Lua
// writes into the live rows for the steps bought (fight/classes/rows/live.lua). Here such a field has its value before
// any step, 0 for an effect that a node adds. rows/list.lua does not check these fields.
// - SBOClass_Field is the healing grenade with an actor of ours, whose own effects are FieldSetup, then FieldArea. That
//   one heals EVE and her allies in FieldTarget and ends in SB's own Item_Heal_Grenade_Suicide, which removes the
//   actor. The CharacterTable row has the same name as the effect.
// - SentryTwo, ShieldFlow and BarrierSlow run beside the tool's own row. ShockAgain, ShieldAgain, ScanNext and
//   StasisNextA to C come after it by their StartDelayTime.
// - NextTarget takes the nearest enemy that does not carry Picked. The scanner and the stasis put Picked on the enemy
//   they take, so ScanNext and StasisNextA to C find another one.
// - StrikeShield, RicochetHeal and FieldCover start with a hit or from the field, so they run before their node is
//   bought. Their 0 changes nothing.
// - StrikeShield, FieldHeal and the heals of Surge, Ricochet and Vital Strike count once in 0.4 s: Unique for 0.4 s.
//
// The Burst skills' rows: an effect (9101195), a hit result (9102201), 4 steps (9102101 to 9102104) and 5 skills
// (9102001 to 9102005). SBOClass_Burst1 to 4 are one skill each for the four Burst buttons: the cast of EVE's own
// MeleeCombatBuff and its end, with no blow and no buff. The class tool's effect is not in them. A skill of a starter
// class has a cast of its own: a copy of SBOClass_BurstCast with the show of its move. Lua writes that cast into
// FirstSkillActiveAlias (+0x100) of SBOClass_Burst1 to 4 (fight/classes/burst/slots.lua). SBOClass_VitalStrike
// is her FinishAttack at 600 % without her upgrades. Its blow takes MeleeCombatBuff's hit result, since FinishAttack's
// carries two of those. VitalHit heals EVE through VitalHeal and fills her shield through StrikeShield. Both are
// Unique: a blow into five enemies does each once. A miss does neither, as 0x141c00f80 (a hit result applied) returns
// at once with no target. VitalCast has the show, the time and the way forward of her StrongAttack10, so it looks like
// none of her Burst skills. BurstFinish ends the chain: EVE may act 0.3 s after the blow. No row here writes a skill's
// CoolTime (+0x124) or UseEnergyAmount (+0x130): both are for Lua to write into the live rows, so the read-back does
// not check them.
//
// Field dressing (fight/classes/passives/engine.lua asks it) is SBOClass_Dressing, a loop on EVE herself like
// ShieldFlow, and SBOClass_DressingHeal. 0x141bc5780 adds up the time of each tick, starts the loop's effects once that
// reaches LoopIntervalTime (1 s) and counts from 0 again. It tests the end of the life first (0x141bc7f10), so the
// third heal would never come with a life of 3 s. With 3.5 s there are three heals, after 1, 2 and 3 s, and no fourth.
// On a body whose life state (+0x2600) is not 1 or 6 the tick ends an effect unless 0x141bc6a90 finds its row's
// bPlayOnDead (+0x3f2, set by 0x14264fd50 of its FBoolPropertyParams at 0x145df9220) set. Dressing keeps the template's
// 0 (classes_rows_test.cpp's model of Item_Heal_Grenade_Area), so the heal ends when EVE goes down.
//
// Long Shot's drone shot (fight/classes/tools/use.lua asks it unless sbo class drone off) is SBOClass_DroneShot, or
// SBOClass_DroneShotLock on the locked enemy: Long Shot's rows with no effect on the target, but a projectile at it.
// 0x141bd3e60 (called by 0x141bc8d40 at 0x141bc9339, once the StartDelayTime is over) runs when the row's
// ActiveProjectileTargetFilterAlias (+0x54c, its FNameProperty params at 0x145df73f8) and ActiveProjectileAlias
// (+0x554, params 0x145df73d0) are both set: 0x141c73660 picks the targets of that filter, then 0x141ad2ce0 makes one
// projectile for each, the effect's actor its main actor and the target its other actor. SB's own P_Protector_Crowd2_1
// shoots the Crowd exospine's guided shots at enemies this way. SBOClass_DroneMissile copies the missile of EVE's drone
// gun, P_Eve_Gun_ShootMissile1_Projectile1: a guided missile from her gun socket (SC_GunShoot) that follows the other
// actor, 2000 to 6000 cm/s, 3 s at most. Its hit result (SkillResultAliasWhenProjectileHit, +0xcc, params 0x145e020b0)
// is SBOClass_DroneShotHit, the missile's own hit with its show, stun and push, whose effects on the target
// (ResultTargetCommonEffect +0x28, params 0x145e13b10) are SBOClass_LongShotHit and SB's projectile count. The gun's
// damage (SkillDamage_EveRange) is left out, so the hit deals Long Shot's numbers alone. So are the exospines' gun
// effects on EVE (ResultSelfCommonEffect +0x18, params 0x145e13b38; ResultSelfWeakpointHitEffect +0x298, params
// 0x145e14570). The projectile's start is one of ESBProjectileTarget's MainActor, OtherActor, SkillTargetLocation,
// InputTransform, SetLocation and StartToDestDirection (its names at 0x145e4cec0 to 0x145e4cfc8): no projectile starts
// at EVE's drone body, so the shot leaves from where the drone sits as her gun.
//
// The passives' rows (fight/classes/passives/engine.lua asks them, fight/classes/passives/passives.h reads what runs):
// - What stays on EVE has no end of its own (LifeType Infinite) and a flag of ours: SecondWind and the three triggers
//   OnKill, OnHit and OnHurt have SBOClass_Passive, the five sums Guard, Power, PowerGun, Speed and HealUp one each.
//   PassiveEnd ends them all by those flags (DispelFlagsArray, 0x141ba7310). SecondWind and the triggers are Unique, so
//   a second ask changes nothing. The sums are Change: Lua writes the rate into the live row and starts it again.
// - A trigger's ConditionChainType says when 0x141bb5900 starts its rows: OnKill at a kill of EVE's (DeadTarget), OnHit
//   at a hit of hers (HitTarget), OnHurt at a hit she takes (HitMe). ConditionChainSelfEffectAliasArray goes on EVE,
//   ConditionChainTargetEffectAliasArray on the other actor. OnHit puts EliteTag on an elite or a boss that way.
//   EliteTag starts KilledElite when its bearer dies (DeadMe), for which the other actor is the killer.
// - The game calls DeadTarget for whatever breaks (SBDestructibleActor): a Juggernaut's armour plate, a barrel. Those
//   have no rank. So OnKill puts KillTag on what died, which only a body with a rank takes, dead or not (bPlayOnDead
//   +0x3f2, setter 0x14264fd50). 0x141ba9960 calls the killer's DeadTarget first and the victim's DeadMe after it, in
//   one call. KillTag starts Killed on EVE in that second one.
//   A story boss that ends in its finisher film dies by a row of its own film, with no killer. No kill counts for it.
// - Killed, Struck, Hurt and KilledElite are markers: they do nothing and live long enough for the reader to see each
//   one. Two kills in one blow are two markers. Struck and Hurt are Unique for 0.4 s, so hits count once in 0.4 s.
// - GiveHeal, GiveShield, GiveBurst and GiveBeta are what a trigger gives. Lua writes the amount into the live row
//   before it starts one. With Overlap 0 two at once both count.
// 9101317 is kept for a potion of ours, should SB's own effect not start one.
//
// Heal Pulse's rows. Lifeline copies SB's Immortal: ActorState1 27 (Immortal), with which 0x141a64f60 takes no HP
// below 1. Its flag is ours, so nothing that asks for SB's finds it. It puts LifelineRest on EVE, which does nothing
// for 60 s. 0x141bd0810 refuses Lifeline while the body has LifelineRest (ConditionActive_CheckNoneEffectAliasArray),
// so it comes once every 60 s. PulseCast is the cast of Heal Pulse.
//
// Purge's rows. PurgeCast starts what the skill always does, so it comes with the press: SB's own get-up (FastGetup
// ends every effect with the flag ActorState_Weak, as EVE's quick get-up 1001401 does it) and Purge. That one ends the
// effects with a flag of its DispelFlagsArray and cuts the damage she takes. Five of SB's rows have no flag of their
// own. fight/classes/tools/harm.lua writes these into them: 0x141ba7310 reads the flag from the row of each effect
// that runs, so an effect that started before counts too. A flag each: BlockShieldRegenWhenShieldZero_PC is a Change
// row, which ends all of its flag. PurgeHeal and PurgeGuard come with a node. PurgeGuard adds 3 to EVE's own hit
// defence of 1. 0x141c00f80 starts a hit's effects by the hit's level only when that level is no lower. The enemies'
// go up to 3. Its template refuses the effects of eight groups besides, KnockDown and Airborne among them
// (ImmuneEffectGroupArray, tested at 0x141bc6af0). PurgePrice takes the Burst of a Purge that the button let start for
// nothing (fight/classes/tools/use.lua). 0x141a64f60 adds a gauge's change as it is, a minus too, and stops at 0.
//
// Revive's rows. Revive is a loop on EVE like Dressing: six heals of ReviveHeal, each a sixth of the whole. Lua writes
// a sixth of its time into LoopIntervalTime. Its life ends shortly before a seventh, so the sixth heal comes in slow
// frames too and no seventh. It ends when EVE goes down, as Dressing does. ReviveCover and ReviveNow come with a node.
// ReviveCover has a flag of its own, so Purge's and Brace's cuts run beside it: passives/engine.lua holds all of them
// to 60 %. Its 6 s are fixed. ReviveCast is the cast of Revive.
//
// Triage's row. HealUp is a sum as Guard: how much stronger every heal is that gives EVE a share of her max HP. SB's
// 0x141bcf280 adds the heal times her HealAdditiveRate to the heal (0x141bcf513 to 0x141bcf56b). So 0.3 makes each of
// ours and each potion 30 % stronger. Lua writes the rate.
//
// Field Medic's rows. Lua starts them when EVE used a potion. Cleanse ends what Purge ends by the same flags. The three
// Back rows put the potion, the small one or the tumbler back into her bag. They copy the row that refills her bullets:
// its Action1 is ItemRefill, for which 0x141bc8d40 reads ActionValue1 as JSON and calls 0x141bdbc20 with the item and
// the count. That one stops at the most she can carry. With a RefillTime of 0 the tick (0x141bc5780) adds no more.
//
// ShieldBoostCast is the cast of Shield Boost, BraceCast that of Brace. BraceSteady comes with the last step of Brace's
// mastery. Like PurgeGuard it adds 3 to EVE's own hit defence of 1 and refuses the effects of eight groups
// (EffectGroupName +0x48 of the refused row): the knock-downs of EVE (3000317 to 3000327) are KnockDown, the throws
// (3000500 to 3000507) HitAir. LinkDown is left out: the grabs of bosses are in it and a refused one could break off
// halfway. Lua writes Brace's time into it.
//
// Challenge's rows. A skill of its own like Vital Strike, whose blow takes every enemy of DareFilter around EVE
// (OverrideTargetFilterAlias +0x1b4 of the step). Its hit result DareHit copies 100410102, a row with no effect, no
// show and no move, so nobody is hurt. Once for each enemy it starts:
// - on the enemy Dare. Its bAggroToConstructorActor (+0x401, set by 0x1426cb570) makes EVE its target (0x141b18e90,
//   0x141c3b6d0, 0x141a385e0). ActorState1 44 (KeepDetectTarget) keeps her while the row runs (0x141a35790,
//   0x141a36330).
// - on the enemy DareMark, the scanner's mark with a flag of its own. The two would add up. No class has both. It ends
//   as the scanner's does. 0 before its node. ActorState1 is None: the scanner's ActiveWeakPointDamage would let hits
//   on a weak point deal more (0x141bf2310, 0x141bc82c0) before the node too.
// - on EVE DareGuard, less damage for her. It is Change with a flag of its own: the next enemy starts it again. The cut
//   is hers and not the enemies', so passives/engine.lua counts it into the 60 %.
// - on EVE DareFill, a share of the shield for each enemy. 0 before its node.
//
// Guard Slam's rows. Built like Vital Strike too. Its blow hits every enemy of SlamFilter around EVE for 600 %.
// - SlamHit throws enemies down with KnockDownBackward and KnockDownForward (3000305 and 3000306), one for each half of
//   the circle an enemy stands in. Both take actors of the type Monster alone. A boss is a BossMonster with rows of its
//   own (_Boss). They are left out, so no boss falls.
// - Slam1 to Slam4 fill the shield for the first four enemies. The hit starts all four for each enemy, the last one
//   first. ConditionActive_CheckEffectAliasArray (+0x080) lets each start only while the one before it runs and each is
//   Unique for 0.4 s. So the first enemy starts Slam1, the second Slam2. A fifth starts none.
// - SlamBalance takes balance (stat Stamina) from each enemy, whole points alone: the game cuts the fraction
//   (0x141c78870, called by 0x141ba9960). It copies the row of EVE's flash grenade with its group StaminaDamage, so who
//   is immune to that loses none. 0 before its node.
//
// Counter Plate's rows. Lua fills the shield with GiveShield and asks Riposte with the mastery alone. Riposte cuts the
// next hit EVE takes. It has a flag of its own, so it runs beside Brace and DareGuard: passives/engine.lua holds all of
// them to 60 %. ConditionChainType HitMe (+0x414, 2) starts RiposteEnd when a hit reaches her: 0x141bfd160 calls
// 0x141bb5900 with it before it works out the result of that hit (0x141c00f80). RiposteEnd waits 0.1 s, so this hit
// still finds the cut, then dispels Riposte by its flag. Without a hit Riposte ends after 5 s. 0 before its node.
//
// Last Plate's rows. Lua asks PlateBlast when EVE's shield breaks and PlateStunArea with it once node 2 has a step.
// - PlateBlast gives the enemies within 6 m the two rows by which EVE's Pulse Grenade throws them back (8000054 and
//   8000085). The grenade's own show is left out: it plays a clip of a grenade on her body.
// - PlateStun and PlateStunElite are Shield Breaker's stuns with times of their own. No boss is stunned.
// - PlateBoss takes 1 balance from a boss, as SlamBalance takes it. It does not start on a boss that SlamBalance runs
//   on, which is for 10 s after Guard Slam hit it. 0 before node 2 has a step, whole only with the tenth.
//
// Shockwave's rows. ShockwaveCast is its cast.
// - ShockStun and ShockStunElite are Shield Breaker's stuns with times of their own. No boss is stunned.
// - BossSway takes 1 balance from a boss, as SlamBalance takes it, once in 5 s. It is what any stun of a Descender does
//   to a boss. Its bAggroToConstructorActor (+0x401) is 0, so it does not turn the boss away from a Challenge.
// - Cataclysm is a second blast on the same enemies. Lua asks it with every third Shockwave once the mastery is whole
//   (fight/classes/tools/use.lua). Its hit is ShockwaveHit again. CataclysmSway takes 2 balance from everyone it hits.
// Both sways are Unique: a boss loses 1 in 5 s and an enemy 2 in 10 s, 5 in 10 s at most. That is from one player.
// Nothing counts over two games, so two players can take more than 6 together.
//
// Ricochet's rows. RicochetCast is its cast. RicochetStorm runs beside Ricochet for the same time once the mastery is
// whole. Then each hit of EVE's starts RicochetAgain too: the same jump, 0.2 s later. Its delay and its life make the
// 0.4 s of the first jump, in which both are Unique. A jump is damage of an effect, so it starts no jump itself.
// RicochetAgainHeal is what the second jump heals. Lua writes the time and the heal into both pairs.
//
// Drop Strike's rows. DropStrike is a Burst skill of its own. The game looks for the enemy: the one EVE is locked on to
// (DropLock), else the nearest one (DropNear), within 10 m. With none it refuses the press and takes no Burst
// (bCheckTargetExists +0x088, 0x141ba3600). Its steps:
// - DropRise lifts her about 2.5 m with the first move of her Burst finisher. DropDive brings her down on the enemy
//   with the move of her own plunge from the air.
// - DropBlow is the blow of that plunge on every enemy within 3 m (DropArea). It ends in BurstFinish: EVE may act 0.3 s
//   after it. The plunge's own steps after the blow would hold her for 0.9 s and play a landing of their own.
// - DropHit is the plunge's hit without EVE's gains. DropBreak and DropBreakBoss take a share of the enemy's shield
//   first, then the damage falls on what is left: the game starts the list in its order (0x141c00f80).
// - DropStunning and DropMeteor are on EVE for 1.2 s from the press, once their nodes have a step. The blow comes 0.8 s
//   after it. While they run her hit starts the stuns with BossSway, or MeteorHit on an elite and a boss.
// - DropGlow does nothing. It carries the glow of the look.
//
// Frenzy's rows. Lua asks Frenzy with the press.
// - Each hit of EVE's starts FrenzyHit on her, once in 0.4 s. It starts FrenzyStack and FrenzyHeal.
// - FrenzyStack raises her attack for 10 s. Ten run at once at most: its Overlap is None, so 0x141bc6af0 counts them
//   and ends the oldest where OverlapCount (+0x194) is reached.
// - FrenzyEnd ends all stacks. ChainEffectAliasArray starts it when Frenzy's time is over (0x141bcb980).
// - FrenzyMore is Frenzy again for the time that a kill makes longer. Lua writes that time into it. Both are Change
//   rows with one flag, so it takes the place of Frenzy. A row that ends that way starts no end chain (0x141ba7560
//   calls 0x141bcb980 with 0), so the stacks stay. It has no show: the glow comes with the press alone.
// - FrenzyCast is the cast. FrenzyRise follows it and carries the second clip, which puts the sword back into her right
//   hand. It holds her for 0.3 s as BurstFinish does.
//
// Executioner's rows.
// - The holder Executioner stands on EVE. Each enemy that she hits gets ExecutionerMark.
// - ExecutionerMark is the scanner's mark for 0.5 s, without its weak point. The game puts it on an enemy only while
//   its HP is under a share of its max: ActorStat1 HP (1), ActorStatCheck1 UnderRate (2) and the share in percent, read
//   by 0x141bd0810. The hit that puts it on deals more already: 0x141bff4e0 calls 0x141baf7a0, which starts the mark,
//   before 0x141c00f80 works out the damage.
// - It stays off an enemy with one of the shipped rows that hold it at 90 % less damage or more. A mark would let such
//   an enemy die before its phase changes.
// - Its flag is DareMark's. Both are Change rows, so a later mark ends an earlier one (0x141ba7560): with an Exoguard
//   and a Descender on one enemy the last one counts and they never add up. No class has both. A mark works only in the
//   game that runs the enemy.
//
// Momentum's rows. Lua asks Momentum at a perfect parry or dodge, MomentumTwo once node 2 has all its steps.
// - Momentum raises EVE's attack for 10 s. A hit of hers starts MomentumSpent, which ends it 0.1 s later. So one swing
//   that reaches several enemies is stronger for each of them.
// - MomentumTwo ends in MomentumNext instead, which starts Momentum for the second hit. It ends a Momentum that still
//   runs, so the two never add up.
//
// Counter Window's rows. Counter gives EVE more time for a perfect parry and a perfect dodge. It is a Change row: the
// mastery asks it again with more time and the new one takes the place of the old one. CounterCast is its cast.
// - 0x141bffc30 answers a perfect parry or dodge: it starts the step that JustSkillActiveAlias of the guard or the
//   dodge names and applies that step's SkillResultAlias (+0x0cc) to the attacker alone (0x141c00f80). While Counter
//   Window runs fight/classes/tools/tachyon.lua has ParryResult there, with the tenth step of node 4 DodgeResult too.
// - ParryResult is the result of EVE's own perfect parry with two rows more on the attacker. DodgeResult has nothing
//   but the balance that a perfect parry of hers takes. Its template is the empty row that DareHit copies.
// - CounterBalance takes balance beside the game's own, whole points alone as SlamBalance. It copies the game's row, so
//   an enemy that loses none to a perfect parry (NoJustParryStaminaDamage_Infinite) loses none to it either.
// - CounterStrike strikes the attacker, once in 0.4 s. 0 before its node. It copies AfterStrike, the sentry's hit with
//   the light of a sword's hit and no clip on the enemy.
//
// Surge's rows. SurgeSpeed raises the speed of EVE's attacks beside Surge, 0 before node 6. Both are Change rows, so
// the mastery asks both again with more time. SurgeCast is its cast. Surge itself has the light of EVE's fusion form
// until ours is made. BraceAttack copies it with no show.
//
// Blink Strike's rows. BlinkStrike is a Burst skill of its own. The game looks for the enemy: the one EVE is locked on
// to (BlinkLock), else the nearest one (BlinkFilter), within 15 m. With none it refuses the press and takes no Burst
// (bCheckTargetExists, 0x141ba3600).
// - BlinkCast is a dash of Tachy Mode. EVE is hidden from 0.3 to 0.5 s of its show. Its move takes her to the enemy in
//   that time. BlinkHit is the blow, 0.75 s after the press. It ends in BurstFinish.
// - BlinkVanish and BlinkBehind take the place of BlinkCast with the tenth step of node 4
//   (fight/classes/burst/slots.lua). The show is the same. The move is SB's own jump to the socket Sc_BackAttack behind
//   an enemy, while she is hidden. SB's show for that jump slows the game, so it is left out.
// - BlinkCrit adds to EVE's chance of a critical hit (stat 38, read at 0x141bfadac) for as long as the skill runs
//   (LifeType 0). 0 before node 4. Every blow may crit (bCritical +0x238 of its template).
// - BlinkCast puts BlinkMark on its enemy at the press (StartTargetEffect). BlinkNext2 looks for its enemy before the
//   mark of the blow is on it. BlinkVanish copies this.
// - BlinkResult is the hit of that jump's skill without its 600 Burst, its Beta and its stun. It puts BlinkMark on the
//   enemy for 1.5 s.
// - The mastery asks BlinkMark on EVE with the press. BlinkHit then goes on to BlinkNext2 once its blow landed
//   (NextStepCheckEffectArray, 0x141bfd160). BlinkNext2 and BlinkNext3 dash to an enemy with no mark within the
//   skill's reach (BlinkNext, 0x141bfaef0). With none left the skill ends. With no second one BlinkLone2 swings twice
//   at the one that has the mark (BlinkLone). Those two blows deal half: BlinkLoneHit2, BlinkLoneHit3.
//
// Afterimage's rows. AfterCast is its cast. It starts Afterimage on EVE and has the show and the first move of
// Scarlet's counter: 1.3 m right and 0.5 m back.
// - While Afterimage runs EVE has ActorState NoDamage: no row takes HP from her (0x141a64f60). A hit still counts as
//   one, unlike with the NoDamageNoHit of the template. Her hit defence is 10 higher, so nothing staggers her.
// - A hit on her starts the rows of the HitMe chain (0x141bb5900): AfterStun, AfterStunElite, BossSway and AfterStrike
//   on the attacker, AfterStop and AfterShield on her. AfterShield and AfterStrike are 0 before their nodes.
// - AfterStop ends Afterimage 0.02 s later. That hit still finds it. A perfect parry or dodge starts no HitMe chain, so
//   Afterimage waits on.
// - The end of AfterStop starts AfterTwo, the same again for a second hit. AfterTwo needs AfterClock on EVE, which Lua
//   asks with the press once node 5 has all its steps. AfterClock runs as long as Afterimage alone would. Its end ends
//   AfterTwo through AfterEnd.
//
// The looks. fight/classes/looks/shows.lua writes the show of a move into ShowPath (+0x160) of a cast and the show of a
// glow into ActiveShowPath (+0x250) of an effect (fight/classes/looks/list.lua). Here such a field has the show of the
// game that stands there until ours is made. rows/list.lua does not check it.
//
// Every template is a shipped row of build 26123051 or a row added earlier in this batch. What a shipped template
// holds for its own job is written over: flags, shows, delays, end conditions, end chains, its potion upgrade. The
// mending field's rows keep the healing grenade's flag and shows. The BreakerStun, PlateStun and ShockStun rows keep
// what HitStun dispels. The comment behind each patch names its field. No row writes bEnableSave (+0x3f1, 0 in every
// template), so none goes into a save. A stat a row changes for a time comes back at its end (bStatRestore +0x192).
// IDs 9101001 to 9101299 and 9101901 to 9101949 are free in both tables, 9101300 to 9101559 in EffectTable, 9102001 to
// 9102299 in the Burst skills' three, 9102301 in CharacterTable, 9102401 in ProjectileTable. An SB update that takes
// one refuses the batch (Why::id).
//
// Offsets read in Ghidra on build 26123051 from the property params: SBEffectTableProperty (FStructParams 0x146db3b10,
// 0x588 bytes), SBSkillTargetFilterTableProperty (0x146db3b60, 0xb8 bytes), SBSkillTableProperty (0x146db3c50, 0x308
// bytes), SBSkillActiveStepTableProperty (0x146db3c00, 0x390 bytes), SBSkillResultTableProperty (0x146db2530, 0x4b0
// bytes) and SBCharacterTableProperty (0x146db3ca0, 0x548 bytes). Enum values read there too:
// - stats (ESBActorStatType): MaxShieldRate 10, Stamina 12, BetaGauge 14, BurstGauge 18, PhysicAttackPowerRate 28,
//   RangeAttackPowerRate 31, AttackSpeed 36, HitDefenseLevel 37, CriticalPercentage 38, RangeAttackDamageReductionRate 56,
//   FinalHPDamageReduceRate 71, TimeScale 104, MinimumHP 107, HealAdditiveRate 114, AdditiveJustActionTime 119;
// - calculation (ESBEffectCalculationType): Static 0, StaminaDamage 3, MaxHPRate 4, StaticPercent 7, StaticPercentRate 8,
//   HealMaxHPRate 12;
// - ActorState1 (ESBActorState, its entry at 0x145e27490): None 0, NoDamage 4, Immortal 27, DisableTimeScale 36,
//   ActiveWeakPointDamage 64;
// - Overlap: Change 1 (ends the one that runs), Unique 2 (a second one is refused while the first runs). LifeType:
//   SkillDependent 0, IndependentTime 2, Infinite 3 (no case of 0x141bc7f10 ends it by time);
// - ConditionChainType (ESBEffectConditionChainType): HitTarget 1, HitMe 2, DeadTarget 5, DeadMe 6;
// - Action1 (ESBEffectAction): SkillCancel 1, SummonActor 8, AreaTimeScale 11, ItemRefill 22;
// - ExpansionType1 (ESBSkillExpansionType, its entry at 0x145e2d120): JustActionTime 0, as in a row with no upgrade.
//
// How SB runs them (read on the same build):
// - 0x141bc8d40 starts an effect: the targets of ActiveTargetFilterAlias get the rows of ActiveTargetEffectAliasArray
//   with the effect's caster. A row whose filter names enemies holds no stat here, so it changes none of theirs. It
//   starts nothing while StartDelayTime is left (effect +0x128, which 0x141bc5780 takes down), its show included: the
//   after glow's potion shows with its heal.
// - 0x141bc6af0 refuses a Unique row while that same row runs, its StartDelayTime included. A skill whose row is
//   Unique or adds up is not used again while its effect runs (tools/use.lua). With Overlap 0 an OverlapCount (+0x194)
//   under 1 sets no limit: a second heal or after glow ends no other one. A row that stands at a place never comes to
//   this test.
// - 0x141ba7560 (from 0x141bc8d40) runs for a Change row: it ends every other effect on that body with the same ID or
//   the same Flag. A Flag of None matches nothing. The sentry, the barrier and its cover are Change, so a second use
//   replaces the first.
// - 0x141c73660 picks a filter's targets. TargetType 9 (Target_LockOn) keeps only the actor at the caster's +0x630, the
//   one EVE is locked on to (0 with no lock), after the same distance, state and wall tests as TargetType Enemy. The
//   ...Lock rows are the scanner, the long shot and the stasis on that enemy. wheel/lock.h says when they are used.
//   An actor that carries an effect named in CheckActiveNoneEffectAliasArray (+0x78, in easy mode +0x98) is left out
//   before the nearest one is taken.
// - 0x141bcd290 picks an effect's targets and works out what its row takes from or adds to a stat of theirs. The
//   target's FinalHPDamageReduceRate takes its rate off HP damage, held between -5 and 1: the mark's -26 % adds about a
//   quarter. SB adds all rows of that stat up (0x141a64f60) and holds a boss at 90 to 100 % while nothing may hurt it
//   (the Raven Beast's and the Elder's flights, a phase change). The mark would let a quarter through, so it ends once
//   the stat reads 0.445 with its own rate in it. With all its steps the mark takes -0.45: 0.90 - 0.45 is 0.45, so it
//   ends there too. At 70 % (Maelstrom) it stays: 0.70 - 0.26 is 0.44.
//   RangeAttackDamageReductionRate has no upper bound: above 1 in all a shot heals EVE. Her own rows add up: two MK2
//   gears 0.21 and 0.12, two MK2 exospines 0.15 and 0.17, 0.65 in all. The barrier's 0.3 makes 0.95. The story's
//   help after deaths comes on top (StoryEffect_ReduceRangeDamage1 to 3, 0.1 each, EffectVolumePropertyTable), so the
//   barrier ends once the sum is 1. Whether SB lets her wear two versions of one gear was not read.
// - 0x141bd18e0 reads the end conditions at each tick, before the life time. The second wind's says execChainEffect
//   itself (the condition's byte +0x44, JSON key ExecChainEffect, its params 0x145deef50): no shipped row sets the key
//   and its default was not read. Its heal comes only with that end, not when PassiveEnd ends the row: 0x141bcb980
//   starts a condition's chain only at the end by that condition.
// - 0x141ba9560 ends every effect of a body that dies unless its row has bPlayOnDead (+0x3f2, 1 in KillTag alone), so
//   the passives' rows go with EVE and engine.lua asks them again. 0x141baa0b2 and 0x141baa0c2 start the kill's rows,
//   0x141baf7c9 the hit's and 0x141bfdc01 those of a hit taken (each a call of 0x141bb5900).
// - 0x141bec940 gives an actor its speed: TimeScale times the pushes of slow areas (the slow fields, EVE's own slow).
//   With DisableTimeScale held (its slot +0xe0, 0x141ba45f0) the pushes do not count. TimeScale still does.
// - 0x141baf7a0 (a skill of EVE hits) runs 0x141bb5900, which starts the rows of ConditionChainSelfEffectAliasArray on
//   her: the ricochet and the surge. An effect's own hit does not come there, so a ricochet starts no other one.
// - 0x141bc5780 ticks an effect. One on a body runs on that body's clock (+0x27c4 of its state), see kStasisSpeed. One
//   that stands at a place (bUseCreateEffectPosition, the slow fields) runs on its own clock. AreaTimeScale slows the
//   filter's targets and, whatever the JSON says, every effect that stands at a place inside the area, itself
//   included, unless that row has bIgnoreTimeScale (its test at 0x141bc6627). The slow fields set it, or they would
//   last twice as long. bApplyProjectile slows every shot in the area, EVE's own too (0x141ad9690, kind 4, tests the
//   place only), so it is off. bApplyWorldObject is off. The action TimeScale (2) slows the whole world: never here.
//   The area reads its JSON and the distance of the filter it names at each tick (0x141bd4c40, 0x141bcc790).
#pragma once

#include "rows/rows.h"

namespace sbo::lion {

// Stasis: the speed the enemy keeps. Its row runs on the enemy's own clock, which the row itself slows: a life of 0.4
// lasts 4 s. Each life below is therefore the wanted seconds times this speed. Any other slow on the enemy would
// stretch it, so the row also holds DisableTimeScale. The first one or two frames still run at full speed, so the short
// lives lose some of their time, more at 30 fps than at 60. Not measured in the game yet.
constexpr float kStasisSpeed = 0.1f;

constexpr Patch kClassesPatches[] = {
    // SBOClass_Area600
    {0x024, Kind::f32, 600.0f, nullptr}, // FarDistance
    // SBOClass_One1500
    {0x015, Kind::u8, 0, nullptr},        // bMultipleTargets
    {0x024, Kind::f32, 1500.0f, nullptr}, // FarDistance
    // SBOClass_One4000
    {0x024, Kind::f32, 4000.0f, nullptr}, // FarDistance
    // SBOClass_Lock1500
    {0x014, Kind::u8, 9, nullptr}, // TargetType
    // SBOClass_Lock4000
    {0x014, Kind::u8, 9, nullptr}, // TargetType
    // The node steps' filters.
    // SBOClass_ShockFilter
    {0x024, Kind::f32, 600.0f, nullptr}, // FarDistance
    // SBOClass_RicochetFilter
    {0x024, Kind::f32, 600.0f, nullptr}, // FarDistance
    // SBOClass_BreakerFilter
    {0x024, Kind::f32, 600.0f, nullptr}, // FarDistance
    // SBOClass_FieldTarget
    {0x024, Kind::f32, 400.0f, nullptr}, // FarDistance
    // SBOClass_SlowArea
    {0x024, Kind::f32, 900.0f, nullptr}, // FarDistance
    // SBOClass_NextTarget
    {0x078, Kind::names, 0,
     "M_Common_Underground|M_Lurker_UnderGround|Check_NotTargetItem|Check_NotTargetItem_Step|Check_NotTargetItem_Skill|"
     "Check_NotTargetItem_Stance|SBOClass_Picked"}, // CheckActiveNoneEffectAliasArray
    {0x098, Kind::names, 0,
     "M_Common_Underground|M_Lurker_UnderGround|Check_NotTargetItem|Check_NotTargetItem_Step|Check_NotTargetItem_Skill|"
     "Check_NotTargetItem_Stance|SBOClass_Picked"}, // CheckActiveNoneEffectAliasArrayWhenEasyMode
    // SBOClass_HealPulse
    {0x174, Kind::f32, 35.0f, nullptr}, // CalculationValue
    {0x48c, Kind::name, 0, "None"},     // ExpansionFromAcquisitionAlias1
    {0x494, Kind::u8, 0, nullptr},      // ExpansionType1
    {0x498, Kind::string, 0, ""},       // ExpansionValue1
    // SBOClass_SecondWind
    {0x014, Kind::name, 0, "SBOClass_Passive"}, // Flag
    {0x164, Kind::u8, 107, nullptr},            // StatType
    {0x170, Kind::u8, 4, nullptr},              // StatCalculationType
    {0x174, Kind::f32, 5.0f, nullptr},          // CalculationValue
    {0x192, Kind::u8, 1, nullptr},              // bStatRestore
    {0x3a0, Kind::string, 0,
     "{\"checkActorStat\":\"ActorStatType_HP\",\"checkActorStatCompare\":\"LessOrEqual\","
     "\"CheckActorStatMaxRatePercent\":true,\"checkActorStatValue\":6,"
     "\"chainEffectAlias\":\"SBOClass_SecondWindHeal\",\"execChainEffect\":true}"}, // ConditionEnd1
    // SBOClass_SecondWindHeal
    {0x174, Kind::f32, 45.0f, nullptr}, // CalculationValue
    {0x19c, Kind::f32, 0.5f, nullptr},  // LifeTime
    // SBOClass_Sentry
    {0x193, Kind::u8, 1, nullptr},                 // Overlap
    {0x19c, Kind::f32, 12.0f, nullptr},            // LifeTime
    {0x1a4, Kind::f32, 1.0f, nullptr},             // LoopIntervalTime
    {0x1e4, Kind::name, 0, "SBOClass_One1500"},    // LoopTargetFilterAlias
    {0x1f0, Kind::names, 0, "SBOClass_SentryHit"}, // LoopTargetEffectAliasArray
    {0x250, Kind::string, 0, ""},                  // ActiveShowPath
    {0x290, Kind::names, 0, ""},                   // ChainEffectAliasArray
    {0x400, Kind::u8, 0, nullptr},                 // bIgnoreTimeScale
    // SBOClass_SentryHit
    {0x174, Kind::f32, -0.5f, nullptr}, // CalculationValue
    {0x1a0, Kind::f32, 0.0f, nullptr},  // StartDelayTime
    {0x404, Kind::name, 0, "None"},     // TargetDeadType
    // SBOClass_ShieldUp
    {0x174, Kind::f32, 0.5f, nullptr},              // CalculationValue
    {0x19c, Kind::f32, 15.0f, nullptr},             // LifeTime
    {0x1c0, Kind::names, 0, "SBOClass_ShieldFill"}, // ActiveTargetEffectAliasArray
    // SBOClass_ShieldFill
    {0x174, Kind::f32, 100.0f, nullptr}, // CalculationValue
    {0x19c, Kind::f32, 0.1f, nullptr},   // LifeTime
    {0x1a0, Kind::f32, 0.1f, nullptr},   // StartDelayTime
    // SBOClass_Brace
    {0x014, Kind::name, 0, "SBOClass_Brace"}, // Flag
    {0x174, Kind::f32, 35.0f, nullptr},       // CalculationValue
    {0x198, Kind::u8, 2, nullptr},            // LifeType
    {0x19c, Kind::f32, 8.0f, nullptr},        // LifeTime
    // SBOClass_Battery
    {0x014, Kind::name, 0, "None"},      // Flag
    {0x174, Kind::f32, 300.0f, nullptr}, // CalculationValue
    // SBOClass_Barrier
    {0x014, Kind::name, 0, "None"},     // Flag
    {0x174, Kind::f32, 0.3f, nullptr},  // CalculationValue
    {0x193, Kind::u8, 1, nullptr},      // Overlap
    {0x198, Kind::u8, 2, nullptr},      // LifeType
    {0x19c, Kind::f32, 10.0f, nullptr}, // LifeTime
    {0x24a, Kind::u8, 0, nullptr},      // bKeepPlayedShowWhenDeactive
    {0x250, Kind::string, 0, ""},       // ActiveShowPath
    {0x3a0, Kind::string, 0,
     "{\"checkActorStat\":\"ActorStatType_RangeAttackDamageReductionRate\",\"checkActorStatCompare\":"
     "\"GreaterOrEqual\",\"checkActorStatValue\":1}"}, // ConditionEnd1
    // SBOClass_Ricochet
    {0x19c, Kind::f32, 10.0f, nullptr},                                                    // LifeTime
    {0x1a0, Kind::f32, 0.0f, nullptr},                                                     // StartDelayTime
    {0x250, Kind::string, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Burst_MeleeCombatBuffAtk_FX"}, // ActiveShowPath
    {0x418, Kind::names, 0, "SBOClass_RicochetArea|SBOClass_RicochetHeal"}, // ConditionChainSelfEffectAliasArray
    // SBOClass_RicochetArea
    {0x164, Kind::u8, 0, nullptr},                     // StatType
    {0x174, Kind::f32, 0.0f, nullptr},                 // CalculationValue
    {0x192, Kind::u8, 0, nullptr},                     // bStatRestore
    {0x193, Kind::u8, 2, nullptr},                     // Overlap
    {0x19c, Kind::f32, 0.4f, nullptr},                 // LifeTime
    {0x1b8, Kind::name, 0, "SBOClass_RicochetFilter"}, // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0, "SBOClass_RicochetHit"},   // ActiveTargetEffectAliasArray
    {0x250, Kind::string, 0, ""},                      // ActiveShowPath
    // SBOClass_RicochetHit
    {0x174, Kind::f32, -0.35f, nullptr}, // CalculationValue
    // SBOClass_Shockwave
    {0x19c, Kind::f32, 0.1f, nullptr},                        // LifeTime
    {0x1b8, Kind::name, 0, "SBOClass_ShockFilter"},           // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0,
     "SBOClass_ShockwaveHit|SBOClass_ShockStun|SBOClass_ShockStunElite|"
     "SBOClass_BossSway"}, // ActiveTargetEffectAliasArray
    // SBOClass_ShockwaveHit
    {0x174, Kind::f32, -4.5f, nullptr}, // CalculationValue
    // SBOClass_Scan
    {0x1b8, Kind::name, 0, "SBOClass_One1500"},               // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0, "SBOClass_Mark|SBOClass_Picked"}, // ActiveTargetEffectAliasArray
    // SBOClass_Mark
    {0x164, Kind::u8, 71, nullptr},      // StatType
    {0x170, Kind::u8, 7, nullptr},       // StatCalculationType
    {0x174, Kind::f32, -26.0f, nullptr}, // CalculationValue
    {0x192, Kind::u8, 1, nullptr},       // bStatRestore
    {0x19c, Kind::f32, 10.0f, nullptr},  // LifeTime
    {0x3a0, Kind::string, 0,
     "{\"checkActorStat\":\"ActorStatType_FinalHPDamageReduceRate\",\"checkActorStatCompare\":\"GreaterOrEqual\","
     "\"checkActorStatValue\":0.445}"}, // ConditionEnd1
    // SBOClass_LongShot
    {0x1a0, Kind::f32, 1.0f, nullptr},               // StartDelayTime
    {0x1b8, Kind::name, 0, "SBOClass_One4000"},      // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0, "SBOClass_LongShotHit"}, // ActiveTargetEffectAliasArray
    // SBOClass_LongShotHit
    {0x174, Kind::f32, -7.0f, nullptr}, // CalculationValue
    // SBOClass_ScanLock
    {0x1b8, Kind::name, 0, "SBOClass_Lock1500"}, // ActiveTargetFilterAlias
    // SBOClass_LongShotLock
    {0x1b8, Kind::name, 0, "SBOClass_Lock4000"}, // ActiveTargetFilterAlias
    // SBOClass_Counter
    {0x174, Kind::f32, 0.1f, nullptr}, // CalculationValue
    {0x193, Kind::u8, 1, nullptr},     // Overlap
    {0x198, Kind::u8, 2, nullptr},     // LifeType
    {0x19c, Kind::f32, 8.0f, nullptr}, // LifeTime
    // SBOClass_Surge
    {0x164, Kind::u8, 28, nullptr},                                          // StatType
    {0x174, Kind::f32, 0.15f, nullptr},                                      // CalculationValue
    {0x250, Kind::string, 0, "CH_P_EVE_01/Skill/P_Eve_FusionMode_FX"},       // ActiveShowPath
    {0x418, Kind::names, 0, "SBOClass_SurgeHeal"},                           // ConditionChainSelfEffectAliasArray
    // SBOClass_SurgeHeal
    {0x170, Kind::u8, 12, nullptr},    // StatCalculationType
    {0x174, Kind::f32, 1.5f, nullptr}, // CalculationValue
    {0x193, Kind::u8, 2, nullptr},     // Overlap
    {0x19c, Kind::f32, 0.4f, nullptr}, // LifeTime
    {0x250, Kind::string, 0, ""},      // ActiveShowPath
    // SBOClass_StasisA
    {0x1c0, Kind::names, 0,
     "SBOClass_StasisA1|SBOClass_StasisA2|SBOClass_StasisA3|SBOClass_Picked"}, // ActiveTargetEffectAliasArray
    // SBOClass_StasisB
    {0x1c0, Kind::names, 0,
     "SBOClass_StasisB1|SBOClass_StasisB2|SBOClass_StasisB3|SBOClass_Picked"}, // ActiveTargetEffectAliasArray
    // SBOClass_StasisC
    {0x1c0, Kind::names, 0,
     "SBOClass_StasisC1|SBOClass_StasisC2|SBOClass_StasisC3|SBOClass_Picked"}, // ActiveTargetEffectAliasArray
    // SBOClass_StasisALock
    {0x1b8, Kind::name, 0, "SBOClass_Lock1500"}, // ActiveTargetFilterAlias
    // SBOClass_StasisBLock
    {0x1b8, Kind::name, 0, "SBOClass_Lock1500"}, // ActiveTargetFilterAlias
    // SBOClass_StasisCLock
    {0x1b8, Kind::name, 0, "SBOClass_Lock1500"}, // ActiveTargetFilterAlias
    // SBOClass_StasisA1
    {0x014, Kind::name, 0, "SBOClass_Stasis"},                 // Flag
    {0x090, Kind::names, 0, "M_Common_PhaseChangeReady"},      // ConditionActive_CheckNoneEffectAliasArray
    {0x0e0, Kind::names, 0, "Animal|Normal1|Normal2|Normal3"}, // ConditionActive_CheckCharacterRankArray
    {0x164, Kind::u8, 104, nullptr},                           // StatType
    {0x170, Kind::u8, 0, nullptr},                             // StatCalculationType
    {0x174, Kind::f32, kStasisSpeed - 1.0f, nullptr},          // CalculationValue
    {0x198, Kind::u8, 2, nullptr},                             // LifeType
    {0x19c, Kind::f32, 4.0f * kStasisSpeed, nullptr},          // LifeTime
    {0x2c8, Kind::u8, 36, nullptr},                            // ActorState1
    // SBOClass_StasisA2
    {0x0e0, Kind::names, 0, "Elite"},                 // ConditionActive_CheckCharacterRankArray
    {0x19c, Kind::f32, 2.5f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisA3
    {0x0e0, Kind::names, 0, "Boss"},                  // ConditionActive_CheckCharacterRankArray
    {0x19c, Kind::f32, 1.5f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisB1
    {0x19c, Kind::f32, 3.0f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisB2
    {0x19c, Kind::f32, 1.9f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisB3
    {0x19c, Kind::f32, 1.1f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisC1
    {0x19c, Kind::f32, 2.0f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisC2
    {0x19c, Kind::f32, 1.3f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisC3
    {0x19c, Kind::f32, 0.8f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_Breaker
    {0x1b8, Kind::name, 0, "SBOClass_BreakerFilter"},                    // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0, "SBOClass_BreakerHit|SBOClass_BreakerBoss"}, // ActiveTargetEffectAliasArray
    // SBOClass_BreakerHit
    {0x0e0, Kind::names, 0, "Animal|Normal1|Normal2|Normal3|Elite"}, // ConditionActive_CheckCharacterRankArray
    {0x174, Kind::f32, -35.0f, nullptr},                             // CalculationValue
    // SBOClass_BreakerBoss
    {0x174, Kind::f32, -20.0f, nullptr}, // CalculationValue
    // SBOClass_SlowA
    {0x19c, Kind::f32, 8.0f, nullptr},                                          // LifeTime
    {0x250, Kind::string, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Beta_SlowTime_FX"}, // ActiveShowPath
    {0x300, Kind::string, 0,
     "{\"TargetFilterAlias\":\"SBOClass_SlowArea\",\"FadeInTime\":0.2,\"FadeOutTime\":0.2,"
     "\"TimeScaleValue\":-50,\"bApplyProjectile\":false,\"bApplyWorldObject\":false}"}, // ActionValue1
    {0x400, Kind::u8, 1, nullptr},                                                      // bIgnoreTimeScale
    // SBOClass_SlowB
    {0x19c, Kind::f32, 6.0f, nullptr}, // LifeTime
    // SBOClass_SlowC
    {0x19c, Kind::f32, 4.0f, nullptr}, // LifeTime
    // The node steps' rows (fight/classes/progress/skill_nodes.lua).
    // SBOClass_AfterGlow
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    {0x1a0, Kind::f32, 5.0f, nullptr}, // StartDelayTime
    // SBOClass_Cover
    {0x014, Kind::name, 0, "SBOClass_Cover"}, // Flag
    {0x174, Kind::f32, 0.0f, nullptr},        // CalculationValue
    {0x193, Kind::u8, 1, nullptr},            // Overlap
    {0x19c, Kind::f32, 10.0f, nullptr},       // LifeTime
    // SBOClass_PulseShield
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_StrikeShield
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    {0x193, Kind::u8, 2, nullptr},     // Overlap
    {0x19c, Kind::f32, 0.4f, nullptr}, // LifeTime
    // SBOClass_Field
    {0x300, Kind::string, 0,
     "{ \"CharacterAlias\":\"SBOClass_Field\", \"bDamageShareWithOwner\":false, \"SpawnLocationType\":0, "
     "\"bDespawnWithOwner\":false, \"DrawDistance\":10000, \"SpawnLocation\":\"(X=50.000000,Y=0.000000,Z=0.000000)\", "
     "\"SpawnRotationType\":1, \"LimitCount\":3, \"bCheckBlocking\":true, \"bOnGround\":true, "
     "\"CheckGroundStartZOffset\":100, \"CheckGroundEndZOffset\":-350, \"DespawnDistanceToOwner\":10000, "
     "\"bDontDestroy\":TRUE }"}, // ActionValue1
    // SBOClass_FieldSetup
    {0x290, Kind::names, 0, "SBOClass_FieldArea"}, // ChainEffectAliasArray
    // SBOClass_FieldArea
    {0x1e4, Kind::name, 0, "SBOClass_FieldTarget"},                    // LoopTargetFilterAlias
    {0x1f0, Kind::names, 0, "SBOClass_FieldHeal|SBOClass_FieldCover"}, // LoopTargetEffectAliasArray
    // SBOClass_FieldHeal
    {0x174, Kind::f32, 2.5f, nullptr}, // CalculationValue
    {0x193, Kind::u8, 2, nullptr},     // Overlap
    {0x19c, Kind::f32, 0.4f, nullptr}, // LifeTime
    // SBOClass_FieldCover
    {0x014, Kind::name, 0, "SBOClass_FieldCover"}, // Flag
    {0x174, Kind::f32, 0.0f, nullptr},             // CalculationValue
    {0x193, Kind::u8, 1, nullptr},                 // Overlap
    {0x19c, Kind::f32, 0.75f, nullptr},            // LifeTime
    // SBOClass_FieldShield
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_SentryTwo
    {0x19c, Kind::f32, 12.0f, nullptr}, // LifeTime
    {0x1a4, Kind::f32, 1.0f, nullptr},  // LoopIntervalTime
    // SBOClass_ShieldAgain
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    {0x1a0, Kind::f32, 8.0f, nullptr}, // StartDelayTime
    // SBOClass_ShieldFlow
    {0x19c, Kind::f32, 15.0f, nullptr},             // LifeTime
    {0x1e4, Kind::name, 0, "Self"},                 // LoopTargetFilterAlias
    {0x1f0, Kind::names, 0, "SBOClass_ShieldDrip"}, // LoopTargetEffectAliasArray
    // SBOClass_ShieldDrip
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    {0x1a0, Kind::f32, 0.0f, nullptr}, // StartDelayTime
    // SBOClass_BraceShield
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_BraceAttack
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    {0x19c, Kind::f32, 8.0f, nullptr}, // LifeTime
    {0x250, Kind::string, 0, ""},      // ActiveShowPath
    {0x418, Kind::names, 0, ""},       // ConditionChainSelfEffectAliasArray
    // SBOClass_BarrierShield
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_BarrierSlow
    {0x19c, Kind::f32, 10.0f, nullptr}, // LifeTime
    {0x250, Kind::string, 0, ""},       // ActiveShowPath
    {0x300, Kind::string, 0,
     "{\"TargetFilterAlias\":\"SBOClass_Area600\",\"FadeInTime\":0.2,\"FadeOutTime\":0.2,\"TimeScaleValue\":-30,"
     "\"bApplyProjectile\":false,\"bApplyWorldObject\":false}"}, // ActionValue1
    // SBOClass_BatteryHeal
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_BatteryShield
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_ShockAgain
    {0x1a0, Kind::f32, 2.0f, nullptr},                 // StartDelayTime
    {0x1c0, Kind::names, 0, "SBOClass_ShockAgainHit"}, // ActiveTargetEffectAliasArray
    // SBOClass_ShockAgainHit
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_RicochetHeal
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_ScanNext
    {0x1a0, Kind::f32, 0.1f, nullptr},             // StartDelayTime
    {0x1b8, Kind::name, 0, "SBOClass_NextTarget"}, // ActiveTargetFilterAlias
    // SBOClass_SurgeShield
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_StasisBeta
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_StasisNextA
    {0x1a0, Kind::f32, 0.1f, nullptr},             // StartDelayTime
    {0x1b8, Kind::name, 0, "SBOClass_NextTarget"}, // ActiveTargetFilterAlias
    // SBOClass_StasisNextB
    {0x1a0, Kind::f32, 0.1f, nullptr},             // StartDelayTime
    {0x1b8, Kind::name, 0, "SBOClass_NextTarget"}, // ActiveTargetFilterAlias
    // SBOClass_StasisNextC
    {0x1a0, Kind::f32, 0.1f, nullptr},             // StartDelayTime
    {0x1b8, Kind::name, 0, "SBOClass_NextTarget"}, // ActiveTargetFilterAlias
    // SBOClass_BreakerShield
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_BreakerStunArea
    {0x1b8, Kind::name, 0, "SBOClass_BreakerFilter"},                          // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0, "SBOClass_BreakerStun|SBOClass_BreakerStunElite"}, // ActiveTargetEffectAliasArray
    // SBOClass_BreakerStun
    {0x0e0, Kind::names, 0, "Animal|Normal1|Normal2|Normal3"}, // ConditionActive_CheckCharacterRankArray
    {0x19c, Kind::f32, 0.1f, nullptr},                         // LifeTime
    // SBOClass_BreakerStunElite
    {0x0e0, Kind::names, 0, "Elite"},  // ConditionActive_CheckCharacterRankArray
    {0x19c, Kind::f32, 0.1f, nullptr}, // LifeTime
    // SBOClass_SlowHeal
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_Picked
    {0x193, Kind::u8, 1, nullptr},      // Overlap
    {0x19c, Kind::f32, 0.25f, nullptr}, // LifeTime
    {0x1b8, Kind::name, 0, "Self"},     // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0, ""},        // ActiveTargetEffectAliasArray
    // The Burst skills' rows.
    // SBOClass_VitalHeal
    {0x174, Kind::f32, 15.0f, nullptr}, // CalculationValue
    // SBOClass_VitalHit
    {0x018, Kind::string, 0,
     "[{\"Alias\":\"SBOClass_VitalHeal\"}, {\"Alias\":\"SBOClass_StrikeShield\"}]"}, // ResultSelfCommonEffect
    // SBOClass_BurstCast
    {0x018, Kind::f32, 0.7f, nullptr},              // Duration
    {0x034, Kind::name, 0, "SBOClass_BurstFinish"}, // NextStepAlias
    // SBOClass_BurstFinish
    {0x110, Kind::string, 0,
     "[{\"Alias\":\"UseSkill_Step\", \"Time\":0.3}, {\"Alias\":\"BlockMove_Step\", \"Time\":0.3}, "
     "{\"Alias\":\"BlockSkill_Step\", \"Time\":0.3}]"}, // StartSelfEffect
    // SBOClass_VitalCast
    {0x018, Kind::f32, 0.9f, nullptr},                                             // Duration
    {0x034, Kind::name, 0, "SBOClass_VitalBlow"},                                  // NextStepAlias
    {0x138, Kind::names, 0, "P_Eve_Sword_Normal_StrongAttack10_Move1_RM"},         // SelfMoveAliasArray
    {0x160, Kind::name, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Normal_StrongAttack10"}, // ShowPath
    // SBOClass_VitalBlow
    {0x034, Kind::name, 0, "SBOClass_BurstFinish"}, // NextStepAlias
    {0x0cc, Kind::name, 0, "SBOClass_VitalHit"},    // SkillResultAlias
    // SBOClass_Burst1
    {0x058, Kind::names, 0, ""},                  // AchievementTags
    {0x100, Kind::name, 0, "SBOClass_BurstCast"}, // FirstSkillActiveAlias
    {0x17c, Kind::name, 0, "None"},               // AcquisitionSkillAlias
    // SBOClass_Burst2
    {0x058, Kind::names, 0, ""},                  // AchievementTags
    {0x100, Kind::name, 0, "SBOClass_BurstCast"}, // FirstSkillActiveAlias
    {0x17c, Kind::name, 0, "None"},               // AcquisitionSkillAlias
    // SBOClass_Burst3
    {0x058, Kind::names, 0, ""},                  // AchievementTags
    {0x100, Kind::name, 0, "SBOClass_BurstCast"}, // FirstSkillActiveAlias
    {0x17c, Kind::name, 0, "None"},               // AcquisitionSkillAlias
    // SBOClass_Burst4
    {0x058, Kind::names, 0, ""},                  // AchievementTags
    {0x100, Kind::name, 0, "SBOClass_BurstCast"}, // FirstSkillActiveAlias
    {0x17c, Kind::name, 0, "None"},               // AcquisitionSkillAlias
    // SBOClass_VitalStrike
    {0x058, Kind::names, 0, ""},                  // AchievementTags
    {0x100, Kind::name, 0, "SBOClass_VitalCast"}, // FirstSkillActiveAlias
    {0x17c, Kind::name, 0, "None"},               // AcquisitionSkillAlias
    {0x140, Kind::f32, 6.0f, nullptr},            // AttackDamageRate
    {0x144, Kind::f32, 6.0f, nullptr},            // ShieldAttackDamageRate
    {0x18c, Kind::name, 0, "None"},               // ExpansionFromAcquisitionAlias1
    {0x194, Kind::u8, 0, nullptr},                // ExpansionType1
    {0x198, Kind::string, 0, ""},                 // ExpansionValue1
    // SBOClass_Field, the CharacterTable row
    {0x220, Kind::names, 0, "SBOClass_FieldSetup|Off_Hud|Item_Check|DisableRuleMoveBlockArea"}, // DefaultEffectArray
    // Field dressing.
    // SBOClass_Dressing
    {0x19c, Kind::f32, 3.5f, nullptr},                // LifeTime
    {0x1f0, Kind::names, 0, "SBOClass_DressingHeal"}, // LoopTargetEffectAliasArray
    // SBOClass_DressingHeal
    {0x174, Kind::f32, 10.0f, nullptr}, // CalculationValue
    // Long Shot's drone shot.
    // SBOClass_DroneShot
    {0x1c0, Kind::names, 0, ""},                     // ActiveTargetEffectAliasArray
    {0x54c, Kind::name, 0, "SBOClass_One4000"},      // ActiveProjectileTargetFilterAlias
    {0x554, Kind::name, 0, "SBOClass_DroneMissile"}, // ActiveProjectileAlias
    // SBOClass_DroneShotLock
    {0x1b8, Kind::name, 0, "SBOClass_Lock4000"}, // ActiveTargetFilterAlias
    {0x54c, Kind::name, 0, "SBOClass_Lock4000"}, // ActiveProjectileTargetFilterAlias
    // SBOClass_DroneShotHit
    {0x018, Kind::string, 0, ""}, // ResultSelfCommonEffect
    {0x028, Kind::string, 0,
     "[{\"Alias\":\"SBOClass_LongShotHit\"}, "
     "{\"Alias\":\"M_Common_HitProjectileCheck\"}]"}, // ResultTargetCommonEffect
    {0x298, Kind::string, 0, ""}, // ResultSelfWeakpointHitEffect
    // SBOClass_DroneMissile
    {0x0cc, Kind::name, 0, "SBOClass_DroneShotHit"}, // SkillResultAliasWhenProjectileHit
    // The passives.
    // SBOClass_OnKill
    {0x014, Kind::name, 0, "SBOClass_Passive"}, // Flag
    {0x1a0, Kind::f32, 0.0f, nullptr},          // StartDelayTime
    {0x414, Kind::u8, 5, nullptr},              // ConditionChainType
    {0x418, Kind::names, 0, ""},                 // ConditionChainSelfEffectAliasArray
    {0x428, Kind::names, 0, "SBOClass_KillTag"}, // ConditionChainTargetEffectAliasArray
    // SBOClass_Killed
    {0x193, Kind::u8, 0, nullptr},     // Overlap
    {0x19c, Kind::f32, 0.5f, nullptr}, // LifeTime
    // SBOClass_OnHit
    {0x414, Kind::u8, 1, nullptr},                // ConditionChainType
    {0x418, Kind::names, 0, "SBOClass_Struck"},   // ConditionChainSelfEffectAliasArray
    {0x428, Kind::names, 0, "SBOClass_EliteTag"}, // ConditionChainTargetEffectAliasArray
    // SBOClass_Struck
    {0x193, Kind::u8, 2, nullptr},     // Overlap
    {0x19c, Kind::f32, 0.4f, nullptr}, // LifeTime
    // SBOClass_OnHurt
    {0x414, Kind::u8, 2, nullptr},            // ConditionChainType
    {0x418, Kind::names, 0, "SBOClass_Hurt"}, // ConditionChainSelfEffectAliasArray
    {0x428, Kind::names, 0, ""},              // ConditionChainTargetEffectAliasArray
    // SBOClass_Hurt
    {0x193, Kind::u8, 2, nullptr},     // Overlap
    {0x19c, Kind::f32, 0.4f, nullptr}, // LifeTime
    // SBOClass_GiveHeal
    {0x174, Kind::f32, 1.0f, nullptr}, // CalculationValue
    {0x193, Kind::u8, 0, nullptr},     // Overlap
    {0x19c, Kind::f32, 0.1f, nullptr}, // LifeTime
    // SBOClass_GiveShield
    {0x174, Kind::f32, 1.0f, nullptr}, // CalculationValue
    {0x1a0, Kind::f32, 0.0f, nullptr}, // StartDelayTime
    // SBOClass_GiveBurst
    {0x174, Kind::f32, 1.0f, nullptr}, // CalculationValue
    // SBOClass_GiveBeta
    {0x174, Kind::f32, 1.0f, nullptr}, // CalculationValue
    // SBOClass_Guard
    {0x014, Kind::name, 0, "SBOClass_Guard"}, // Flag
    {0x174, Kind::f32, 0.0f, nullptr},        // CalculationValue
    {0x193, Kind::u8, 1, nullptr},            // Overlap
    // SBOClass_Power
    {0x014, Kind::name, 0, "SBOClass_Power"}, // Flag
    {0x174, Kind::f32, 0.0f, nullptr},        // CalculationValue
    {0x193, Kind::u8, 1, nullptr},            // Overlap
    // SBOClass_PowerGun
    {0x014, Kind::name, 0, "SBOClass_PowerGun"}, // Flag
    {0x174, Kind::f32, 0.0f, nullptr},           // CalculationValue
    {0x193, Kind::u8, 1, nullptr},               // Overlap
    // SBOClass_Speed
    {0x014, Kind::name, 0, "SBOClass_Speed"}, // Flag
    {0x174, Kind::f32, 0.0f, nullptr},        // CalculationValue
    {0x198, Kind::u8, 3, nullptr},            // LifeType
    {0x19c, Kind::f32, 0.0f, nullptr},        // LifeTime
    // SBOClass_EliteTag
    {0x0e0, Kind::names, 0, "Elite|Boss"},           // ConditionActive_CheckCharacterRankArray
    {0x193, Kind::u8, 2, nullptr},                   // Overlap
    {0x19c, Kind::f32, 60.0f, nullptr},              // LifeTime
    {0x414, Kind::u8, 6, nullptr},                   // ConditionChainType
    {0x428, Kind::names, 0, "SBOClass_KilledElite"}, // ConditionChainTargetEffectAliasArray
    // SBOClass_KillTag
    {0x0e0, Kind::names, 0, "Animal|Normal1|Normal2|Normal3|Elite|Boss"}, // ConditionActive_CheckCharacterRankArray
    {0x193, Kind::u8, 0, nullptr},                                        // Overlap
    {0x19c, Kind::f32, 0.5f, nullptr},                                    // LifeTime
    {0x3f2, Kind::u8, 1, nullptr},                                        // bPlayOnDead
    {0x414, Kind::u8, 6, nullptr},                                        // ConditionChainType
    {0x428, Kind::names, 0, "SBOClass_Killed"},                           // ConditionChainTargetEffectAliasArray
    // SBOClass_KilledElite
    {0x193, Kind::u8, 0, nullptr},     // Overlap
    {0x19c, Kind::f32, 0.5f, nullptr}, // LifeTime
    // SBOClass_PassiveEnd
    {0x020, Kind::names, 0,
     "SBOClass_Passive|SBOClass_Guard|SBOClass_Power|SBOClass_PowerGun|SBOClass_Speed|"
     "SBOClass_HealUp"}, // DispelFlagsArray
    // Heal Pulse's rows.
    // SBOClass_Lifeline
    {0x014, Kind::name, 0, "SBOClass_Lifeline"},      // Flag
    {0x090, Kind::names, 0, "SBOClass_LifelineRest"}, // ConditionActive_CheckNoneEffectAliasArray
    {0x19c, Kind::f32, 5.0f, nullptr},                // LifeTime
    {0x1c0, Kind::names, 0, "SBOClass_LifelineRest"}, // ActiveTargetEffectAliasArray
    // SBOClass_LifelineRest
    {0x193, Kind::u8, 2, nullptr},      // Overlap
    {0x19c, Kind::f32, 60.0f, nullptr}, // LifeTime
    // SBOClass_PulseCast
    {0x160, Kind::name, 0, "Test/T_Eve_Sword_Normal_TestBuff"}, // ShowPath
    // Purge's rows.
    // SBOClass_Purge
    {0x014, Kind::name, 0, "SBOClass_Purge"}, // Flag
    {0x020, Kind::names, 0,
     "SBOClass_HarmEnergy|SBOClass_HarmShield|SBOClass_HarmBroken|"
     "SBOClass_HarmHunch|SBOClass_HarmStun"}, // DispelFlagsArray
    {0x174, Kind::f32, 25.0f, nullptr}, // CalculationValue
    {0x193, Kind::u8, 1, nullptr},      // Overlap
    {0x19c, Kind::f32, 6.0f, nullptr},  // LifeTime
    // SBOClass_PurgeHeal
    {0x174, Kind::f32, 0.0f, nullptr},                   // CalculationValue
    {0x24a, Kind::u8, 1, nullptr},                       // bKeepPlayedShowWhenDeactive
    {0x250, Kind::string, 0, "Item/P_Item_Heal_Effect"}, // ActiveShowPath
    // SBOClass_PurgeGuard
    {0x014, Kind::name, 0, "SBOClass_PurgeGuard"}, // Flag
    {0x164, Kind::u8, 37, nullptr},                // StatType
    {0x174, Kind::f32, 3.0f, nullptr},             // CalculationValue
    {0x192, Kind::u8, 1, nullptr},                 // bStatRestore
    {0x193, Kind::u8, 1, nullptr},                 // Overlap
    {0x19c, Kind::f32, 0.0f, nullptr},             // LifeTime
    // SBOClass_PurgeCast
    {0x110, Kind::string, 0,
     "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}, {\"Alias\":\"AddHitDefense_BNSkill\", "
     "\"CalculationValue\":2, \"Time\":0.7}, {\"Alias\":\"Check_LinkIgnore_Step\"}, {\"Alias\":\"FastGetup\", "
     "\"Time\":0.7}, {\"Alias\":\"P_Eve_FastGetup_Dispel\"}, {\"Alias\":\"SBOClass_Purge\"}]"}, // StartSelfEffect
    {0x160, Kind::name, 0, "CH_P_EVE_01/Basic/P_EVE_SWORD_USE_Buff"}, // ShowPath
    // SBOClass_PurgePrice
    {0x174, Kind::f32, -400.0f, nullptr}, // CalculationValue
    // Revive's rows.
    // SBOClass_Revive
    {0x19c, Kind::f32, 6.9f, nullptr},              // LifeTime
    {0x1a4, Kind::f32, 1.0f, nullptr},              // LoopIntervalTime
    {0x1f0, Kind::names, 0, "SBOClass_ReviveHeal"}, // LoopTargetEffectAliasArray
    // SBOClass_ReviveHeal
    {0x174, Kind::f32, 13.333333f, nullptr}, // CalculationValue
    // SBOClass_ReviveNow
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_ReviveCover
    {0x014, Kind::name, 0, "SBOClass_ReviveCover"}, // Flag
    {0x19c, Kind::f32, 6.0f, nullptr},              // LifeTime
    // SBOClass_ReviveCast
    {0x160, Kind::name, 0, "CH_P_EVE_01/Basic/P_Eve_Sword_Use_HealGrenade"}, // ShowPath
    // Triage's row. The rate is the 0 of its template.
    // SBOClass_HealUp
    {0x014, Kind::name, 0, "SBOClass_HealUp"}, // Flag
    {0x164, Kind::u8, 114, nullptr},           // StatType
    {0x170, Kind::u8, 0, nullptr},             // StatCalculationType
    // Field Medic's rows.
    // SBOClass_Cleanse
    {0x020, Kind::names, 0,
     "SBOClass_HarmEnergy|SBOClass_HarmShield|SBOClass_HarmBroken|"
     "SBOClass_HarmHunch|SBOClass_HarmStun"}, // DispelFlagsArray
    // SBOClass_PotionBack
    {0x19c, Kind::f32, 0.1f, nullptr}, // LifeTime
    {0x300, Kind::string, 0, "{\"ItemAlias\":\"HP_Potion\", \"RefillTime\":0, \"AddCount\":1}"}, // ActionValue1
    // SBOClass_SmallBack
    {0x300, Kind::string, 0,
     "{\"ItemAlias\":\"HP_Potion_Small\", \"RefillTime\":0, \"AddCount\":1}"}, // ActionValue1
    // SBOClass_TumblerBack
    {0x300, Kind::string, 0,
     "{\"ItemAlias\":\"Recovery_HP_Potion\", \"RefillTime\":0, \"AddCount\":1}"}, // ActionValue1
    // Shield Boost's cast.
    // SBOClass_ShieldBoostCast
    {0x160, Kind::name, 0, "Test/T_Eve_Sword_Normal_TestBuff"}, // ShowPath
    // Brace's cast and the steady stand of its mastery.
    // SBOClass_BraceCast
    {0x018, Kind::f32, 0.6f, nullptr},                                     // Duration
    {0x160, Kind::name, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Normal_Guard1"}, // ShowPath
    // SBOClass_BraceSteady
    {0x014, Kind::name, 0, "SBOClass_BraceSteady"}, // Flag
    {0x198, Kind::u8, 2, nullptr},                  // LifeType
    {0x19c, Kind::f32, 8.0f, nullptr},              // LifeTime
    {0x380, Kind::names, 0,
     "Airborne|Down|Groggy|KnockBack|KnockDown|WallHit|Stun|HitAir"}, // ImmuneEffectGroupArray
    // Challenge's rows.
    // SBOClass_DareFilter
    {0x024, Kind::f32, 1200.0f, nullptr}, // FarDistance
    // SBOClass_Dare
    {0x014, Kind::name, 0, "SBOClass_Dare"}, // Flag
    {0x193, Kind::u8, 1, nullptr},           // Overlap
    {0x19c, Kind::f32, 6.0f, nullptr},       // LifeTime
    {0x401, Kind::u8, 1, nullptr},           // bAggroToConstructorActor
    // SBOClass_DareGuard
    {0x014, Kind::name, 0, "SBOClass_DareGuard"}, // Flag
    {0x174, Kind::f32, 10.0f, nullptr},           // CalculationValue
    {0x193, Kind::u8, 1, nullptr},                // Overlap
    {0x19c, Kind::f32, 6.0f, nullptr},            // LifeTime
    // SBOClass_DareFill
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    {0x1a0, Kind::f32, 0.0f, nullptr}, // StartDelayTime
    // SBOClass_DareMark
    {0x014, Kind::name, 0, "SBOClass_Marked"}, // Flag
    {0x174, Kind::f32, 0.0f, nullptr},         // CalculationValue
    {0x19c, Kind::f32, 6.0f, nullptr},         // LifeTime
    {0x2c8, Kind::u8, 0, nullptr},             // ActorState1
    // SBOClass_DareCast
    {0x034, Kind::name, 0, "SBOClass_DareBlow"},             // NextStepAlias
    {0x160, Kind::name, 0, "CH_P_EVE_01/Basic/Eve_Drawing"}, // ShowPath
    // SBOClass_DareBlow
    {0x0cc, Kind::name, 0, "SBOClass_DareHit"},    // SkillResultAlias
    {0x1b4, Kind::name, 0, "SBOClass_DareFilter"}, // OverrideTargetFilterAlias
    // SBOClass_DareHit
    {0x018, Kind::string, 0,
     "[{\"Alias\":\"SBOClass_DareGuard\"}, {\"Alias\":\"SBOClass_DareFill\"}]"}, // ResultSelfCommonEffect
    {0x028, Kind::string, 0,
     "[{\"Alias\":\"SBOClass_Dare\"}, {\"Alias\":\"SBOClass_DareMark\"}]"}, // ResultTargetCommonEffect
    // SBOClass_Challenge
    {0x100, Kind::name, 0, "SBOClass_DareCast"}, // FirstSkillActiveAlias
    // Guard Slam's rows.
    // SBOClass_SlamFilter
    {0x024, Kind::f32, 500.0f, nullptr}, // FarDistance
    // SBOClass_Slam1
    {0x174, Kind::f32, 15.0f, nullptr}, // CalculationValue
    // SBOClass_Slam2
    {0x080, Kind::names, 0, "SBOClass_Slam1"}, // ConditionActive_CheckEffectAliasArray
    // SBOClass_Slam3
    {0x080, Kind::names, 0, "SBOClass_Slam2"}, // ConditionActive_CheckEffectAliasArray
    // SBOClass_Slam4
    {0x080, Kind::names, 0, "SBOClass_Slam3"}, // ConditionActive_CheckEffectAliasArray
    // SBOClass_SlamBalance
    {0x174, Kind::f32, 0.0f, nullptr},  // CalculationValue
    {0x19c, Kind::f32, 10.0f, nullptr}, // LifeTime
    {0x1c0, Kind::names, 0, ""},        // ActiveTargetEffectAliasArray
    // SBOClass_SlamCast
    {0x018, Kind::f32, 0.25f, nullptr},                                              // Duration
    {0x034, Kind::name, 0, "SBOClass_SlamBlow"},                                     // NextStepAlias
    {0x138, Kind::names, 0, "P_Eve_Sword_Normal_StrongAttack1_Move1_RM"},            // SelfMoveAliasArray
    {0x160, Kind::name, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Normal_StrongAttack1_Lfront"}, // ShowPath
    // SBOClass_SlamBlow
    {0x0cc, Kind::name, 0, "SBOClass_SlamHit"},    // SkillResultAlias
    {0x1b4, Kind::name, 0, "SBOClass_SlamFilter"}, // OverrideTargetFilterAlias
    // SBOClass_SlamHit
    {0x018, Kind::string, 0,
     "[{\"Alias\":\"SBOClass_Slam4\"}, {\"Alias\":\"SBOClass_Slam3\"}, {\"Alias\":\"SBOClass_Slam2\"}, "
     "{\"Alias\":\"SBOClass_Slam1\"}]"}, // ResultSelfCommonEffect
    {0x028, Kind::string, 0,
     "[{\"Alias\":\"DisableDeadSkill_Lurker\"}, {\"Alias\":\"SkillDamage_Eve\"}, "
     "{\"Alias\":\"SBOClass_SlamBalance\"}]"}, // ResultTargetCommonEffect
    {0x038, Kind::string, 0,
     "[{\"Alias\":\"HitStun\", \"Time\":1}, {\"Alias\":\"KnockDownBackward\", \"startDelayTime\":0.05}, "
     "{\"Alias\":\"KnockDownForward\", \"startDelayTime\":0.05}]"}, // HitLevelResultTargetCommonEffect
    // SBOClass_GuardSlam
    {0x100, Kind::name, 0, "SBOClass_SlamCast"}, // FirstSkillActiveAlias
    // Counter Plate's rows.
    // SBOClass_Riposte
    {0x014, Kind::name, 0, "SBOClass_Riposte"},     // Flag
    {0x174, Kind::f32, 0.0f, nullptr},              // CalculationValue
    {0x193, Kind::u8, 1, nullptr},                  // Overlap
    {0x19c, Kind::f32, 5.0f, nullptr},              // LifeTime
    {0x414, Kind::u8, 2, nullptr},                  // ConditionChainType
    {0x418, Kind::names, 0, "SBOClass_RiposteEnd"}, // ConditionChainSelfEffectAliasArray
    // SBOClass_RiposteEnd
    {0x020, Kind::names, 0, "SBOClass_Riposte"}, // DispelFlagsArray
    {0x193, Kind::u8, 2, nullptr},               // Overlap
    {0x1a0, Kind::f32, 0.1f, nullptr},           // StartDelayTime
    // Last Plate's rows.
    // SBOClass_PlateBlast
    {0x1b8, Kind::name, 0, "SBOClass_Area600"}, // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0,
     "Item_GrenadeAreaEffect_BlockSkill_ForKnockBack|Item_P_GrenadeAreaKnockBack"}, // ActiveTargetEffectAliasArray
    // SBOClass_PlateStunArea
    {0x1b8, Kind::name, 0, "SBOClass_Area600"}, // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0,
     "SBOClass_PlateStun|SBOClass_PlateStunElite|SBOClass_PlateBoss"}, // ActiveTargetEffectAliasArray
    // SBOClass_PlateStun
    {0x19c, Kind::f32, 0.1f, nullptr}, // LifeTime
    // SBOClass_PlateStunElite
    {0x19c, Kind::f32, 0.1f, nullptr}, // LifeTime
    // SBOClass_PlateBoss
    {0x090, Kind::names, 0, "SBOClass_SlamBalance"}, // ConditionActive_CheckNoneEffectAliasArray
    {0x0e0, Kind::names, 0, "Boss"},                 // ConditionActive_CheckCharacterRankArray
    {0x19c, Kind::f32, 0.1f, nullptr},               // LifeTime
    // Shockwave's rows.
    // SBOClass_BossSway
    {0x0e0, Kind::names, 0, "Boss"},    // ConditionActive_CheckCharacterRankArray
    {0x174, Kind::f32, -1.0f, nullptr}, // CalculationValue
    {0x193, Kind::u8, 2, nullptr},      // Overlap
    {0x19c, Kind::f32, 5.0f, nullptr},  // LifeTime
    {0x401, Kind::u8, 0, nullptr},      // bAggroToConstructorActor
    // SBOClass_ShockStun
    {0x19c, Kind::f32, 1.5f, nullptr}, // LifeTime
    // SBOClass_ShockStunElite
    {0x19c, Kind::f32, 0.75f, nullptr}, // LifeTime
    // SBOClass_CataclysmSway
    {0x174, Kind::f32, -2.0f, nullptr}, // CalculationValue
    {0x193, Kind::u8, 2, nullptr},      // Overlap
    {0x401, Kind::u8, 0, nullptr},      // bAggroToConstructorActor
    // SBOClass_Cataclysm
    {0x1c0, Kind::names, 0, "SBOClass_ShockwaveHit|SBOClass_CataclysmSway"}, // ActiveTargetEffectAliasArray
    // SBOClass_ShockwaveCast
    {0x160, Kind::name, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Beta_ChargeSlash1"}, // ShowPath
    // Ricochet's rows.
    // SBOClass_RicochetStorm
    {0x250, Kind::string, 0, ""}, // ActiveShowPath
    {0x418, Kind::names, 0, "SBOClass_RicochetAgain|SBOClass_RicochetAgainHeal"}, // ConditionChainSelfEffectAliasArray
    // SBOClass_RicochetAgain
    {0x19c, Kind::f32, 0.2f, nullptr}, // LifeTime
    {0x1a0, Kind::f32, 0.2f, nullptr}, // StartDelayTime
    // SBOClass_RicochetAgainHeal
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_RicochetCast
    {0x160, Kind::name, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Beta_ChargeSlash1_Charge"}, // ShowPath
    // Drop Strike's rows.
    // SBOClass_DropNear
    {0x024, Kind::f32, 1000.0f, nullptr}, // FarDistance
    // SBOClass_DropLock
    {0x024, Kind::f32, 1000.0f, nullptr}, // FarDistance
    // SBOClass_DropArea
    {0x024, Kind::f32, 300.0f, nullptr}, // FarDistance
    // SBOClass_DropBreak
    {0x174, Kind::f32, -30.0f, nullptr}, // CalculationValue
    // SBOClass_DropBreakBoss
    {0x174, Kind::f32, -15.0f, nullptr}, // CalculationValue
    // SBOClass_DropStun
    {0x19c, Kind::f32, 0.1f, nullptr}, // LifeTime
    // SBOClass_DropStunElite
    {0x19c, Kind::f32, 0.1f, nullptr}, // LifeTime
    // SBOClass_DropStunning
    {0x19c, Kind::f32, 1.2f, nullptr}, // LifeTime
    {0x414, Kind::u8, 1, nullptr},     // ConditionChainType
    {0x428, Kind::names, 0,
     "SBOClass_DropStun|SBOClass_DropStunElite|SBOClass_BossSway"}, // ConditionChainTargetEffectAliasArray
    // SBOClass_MeteorHit
    {0x0e0, Kind::names, 0, "Elite|Boss"}, // ConditionActive_CheckCharacterRankArray
    {0x174, Kind::f32, 0.0f, nullptr},     // CalculationValue
    // SBOClass_DropMeteor
    {0x428, Kind::names, 0, "SBOClass_MeteorHit"}, // ConditionChainTargetEffectAliasArray
    // SBOClass_DropGlow
    {0x19c, Kind::f32, 0.6f, nullptr}, // LifeTime
    // SBOClass_DropRise
    {0x018, Kind::f32, 0.57f, nullptr},                                                // Duration
    {0x034, Kind::name, 0, "SBOClass_DropDive"},                                       // NextStepAlias
    {0x138, Kind::names, 0, "P_Eve_Sword_Burst_FinishAttack1_1_Move1"},                // SelfMoveAliasArray
    {0x160, Kind::name, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Air_GuardBreakAttack1_S"},   // ShowPath
    // SBOClass_DropDive
    {0x018, Kind::f32, 0.2f, nullptr},           // Duration
    {0x034, Kind::name, 0, "SBOClass_DropBlow"}, // NextStepAlias
    // SBOClass_DropBlow
    {0x034, Kind::name, 0, "SBOClass_BurstFinish"},                                  // NextStepAlias
    {0x0cc, Kind::name, 0, "SBOClass_DropHit"},                                      // SkillResultAlias
    {0x160, Kind::name, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Air_GuardBreakAttack1_E"}, // ShowPath
    {0x1b4, Kind::name, 0, "SBOClass_DropArea"},                                     // OverrideTargetFilterAlias
    // SBOClass_DropHit
    {0x018, Kind::string, 0, ""}, // ResultSelfCommonEffect
    {0x028, Kind::string, 0,
     "[{\"Alias\":\"SBOClass_DropBreak\"}, {\"Alias\":\"SBOClass_DropBreakBoss\"}, "
     "{\"Alias\":\"SkillDamage_Eve\"}]"}, // ResultTargetCommonEffect
    {0x258, Kind::string, 0, ""},         // ResultSelfCriticalEffect
    // SBOClass_DropStrike
    {0x088, Kind::u8, 1, nullptr},                // bCheckTargetExists
    {0x0b4, Kind::name, 0, "SBOClass_DropNear"},  // TargetFilterAlias
    {0x0bc, Kind::name, 0, "SBOClass_DropLock"},  // LockOnOverrideTargetFilterAlias
    {0x100, Kind::name, 0, "SBOClass_DropRise"},  // FirstSkillActiveAlias
    {0x140, Kind::f32, 8.0f, nullptr},            // AttackDamageRate
    {0x144, Kind::f32, 8.0f, nullptr},            // ShieldAttackDamageRate
    // Frenzy's rows.
    // SBOClass_FrenzyStack
    {0x014, Kind::name, 0, "SBOClass_FrenzyStack"}, // Flag
    {0x174, Kind::f32, 0.02f, nullptr},             // CalculationValue
    {0x194, Kind::i32, 10, nullptr},                // OverlapCount
    {0x198, Kind::u8, 2, nullptr},                  // LifeType
    {0x19c, Kind::f32, 10.0f, nullptr},             // LifeTime
    // SBOClass_FrenzyHeal
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_FrenzyHit
    {0x193, Kind::u8, 2, nullptr},                                       // Overlap
    {0x19c, Kind::f32, 0.4f, nullptr},                                   // LifeTime
    {0x1c0, Kind::names, 0, "SBOClass_FrenzyStack|SBOClass_FrenzyHeal"}, // ActiveTargetEffectAliasArray
    // SBOClass_FrenzyEnd
    {0x020, Kind::names, 0, "SBOClass_FrenzyStack"}, // DispelFlagsArray
    // SBOClass_Frenzy
    {0x014, Kind::name, 0, "SBOClass_Frenzy"}, // Flag
    {0x174, Kind::f32, 0.0f, nullptr},         // CalculationValue
    {0x19c, Kind::f32, 8.0f, nullptr},         // LifeTime
    {0x250, Kind::string, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Burst_MeleeCombatBuffAtk_FX"}, // ActiveShowPath
    {0x290, Kind::names, 0, "SBOClass_FrenzyEnd"}, // ChainEffectAliasArray
    {0x414, Kind::u8, 1, nullptr},                 // ConditionChainType
    {0x418, Kind::names, 0, "SBOClass_FrenzyHit"}, // ConditionChainSelfEffectAliasArray
    // SBOClass_FrenzyMore
    {0x250, Kind::string, 0, ""}, // ActiveShowPath
    // SBOClass_FrenzyCast
    {0x034, Kind::name, 0, "SBOClass_FrenzyRise"},              // NextStepAlias
    {0x160, Kind::name, 0, "Test/T_Eve_Sword_Normal_TestBuff"}, // ShowPath
    // SBOClass_FrenzyRise
    {0x018, Kind::f32, 1.0f, nullptr}, // Duration
    // Executioner's rows.
    // SBOClass_ExecutionerMark
    {0x014, Kind::name, 0, "SBOClass_Marked"}, // Flag
    {0x06b, Kind::u8, 1, nullptr},             // ConditionActive_ActorStat1
    {0x06c, Kind::u8, 2, nullptr},             // ConditionActive_ActorStatCheck1
    {0x070, Kind::i32, 30, nullptr},           // ConditionActive_ActorStatCheckValue1
    {0x090, Kind::names, 0,
     "M_Common_PhaseChangeReady|FinalHPDamageReduceRate090_Skill|FinalHPDamageReduceRate090_Step|"
     "FinalHPDamageReduceRate090_Infinite|FinalHPDamageReduceRate100_Skill|FinalHPDamageReduceRate100_Step|"
     "FinalHPDamageReduceRate100_Infinite|M_Crawler_DamageReduceHP|"
     "M_Tachy_DamageReduceHP"},          // ConditionActive_CheckNoneEffectAliasArray
    {0x174, Kind::f32, -20.0f, nullptr}, // CalculationValue
    {0x19c, Kind::f32, 0.5f, nullptr},   // LifeTime
    {0x2c8, Kind::u8, 0, nullptr},       // ActorState1
    // SBOClass_Executioner
    {0x418, Kind::names, 0, ""},                         // ConditionChainSelfEffectAliasArray
    {0x428, Kind::names, 0, "SBOClass_ExecutionerMark"}, // ConditionChainTargetEffectAliasArray
    // Momentum's rows.
    // SBOClass_MomentumSpent
    {0x020, Kind::names, 0, "SBOClass_Momentum"}, // DispelFlagsArray
    {0x193, Kind::u8, 2, nullptr},                // Overlap
    {0x1a0, Kind::f32, 0.1f, nullptr},            // StartDelayTime
    // SBOClass_Momentum
    {0x014, Kind::name, 0, "SBOClass_Momentum"},       // Flag
    {0x174, Kind::f32, 0.5f, nullptr},                 // CalculationValue
    {0x193, Kind::u8, 1, nullptr},                     // Overlap
    {0x198, Kind::u8, 2, nullptr},                     // LifeType
    {0x19c, Kind::f32, 10.0f, nullptr},                // LifeTime
    {0x414, Kind::u8, 1, nullptr},                     // ConditionChainType
    {0x418, Kind::names, 0, "SBOClass_MomentumSpent"}, // ConditionChainSelfEffectAliasArray
    // SBOClass_MomentumNext
    {0x020, Kind::names, 0, "SBOClass_MomentumTwo"}, // DispelFlagsArray
    {0x1c0, Kind::names, 0, "SBOClass_Momentum"},    // ActiveTargetEffectAliasArray
    // SBOClass_MomentumTwo
    {0x014, Kind::name, 0, "SBOClass_MomentumTwo"},   // Flag
    {0x020, Kind::names, 0, "SBOClass_Momentum"},     // DispelFlagsArray
    {0x418, Kind::names, 0, "SBOClass_MomentumNext"}, // ConditionChainSelfEffectAliasArray
    // Counter Window's rows.
    // SBOClass_AfterStrike
    {0x174, Kind::f32, 0.0f, nullptr},                                         // CalculationValue
    {0x193, Kind::u8, 2, nullptr},                                             // Overlap
    {0x19c, Kind::f32, 0.4f, nullptr},                                         // LifeTime
    {0x250, Kind::string, 0, "Hit/Result_Hit_Stand_Sword_StrongAttack_NoAnim"}, // ActiveShowPath
    // SBOClass_CounterBalance
    {0x174, Kind::f32, -1.0f, nullptr}, // CalculationValue
    // SBOClass_CounterStrike
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_ParryResult
    {0x028, Kind::string, 0,
     "[{\"Alias\":\"P_Eve_SkillTree_JustParry_StaminaDamage\", \"CalculationValue\":-1}, "
     "{\"Alias\":\"SBOClass_CounterBalance\"}, {\"Alias\":\"SBOClass_CounterStrike\"}]"}, // ResultTargetCommonEffect
    // SBOClass_DodgeResult
    {0x028, Kind::string, 0,
     "[{\"Alias\":\"P_Eve_SkillTree_JustParry_StaminaDamage\", \"CalculationValue\":-1}]"}, // ResultTargetCommonEffect
    // SBOClass_CounterCast
    {0x160, Kind::name, 0, "CH_P_EVE_01/Skill/P_Eve_Tachy_Skill_ParrySlash1_Parry"}, // ShowPath
    // Surge's rows.
    // SBOClass_SurgeSpeed
    {0x014, Kind::name, 0, "SBOClass_SurgeSpeed"}, // Flag
    {0x174, Kind::f32, 0.0f, nullptr},             // CalculationValue
    {0x19c, Kind::f32, 10.0f, nullptr},            // LifeTime
    // SBOClass_SurgeCast
    {0x160, Kind::name, 0, "Test/T_Eve_Sword_Normal_TestBuff"}, // ShowPath
    // Blink Strike's rows.
    // SBOClass_BlinkFilter
    {0x024, Kind::f32, 1500.0f, nullptr}, // FarDistance
    // SBOClass_BlinkLock
    {0x024, Kind::f32, 1500.0f, nullptr}, // FarDistance
    // SBOClass_BlinkNext
    {0x024, Kind::f32, 1500.0f, nullptr}, // FarDistance
    {0x078, Kind::names, 0,
     "M_Common_Underground|M_Lurker_UnderGround|Check_NotTargetItem|Check_NotTargetItem_Step|Check_NotTargetItem_Skill|"
     "Check_NotTargetItem_Stance|SBOClass_BlinkMark"}, // CheckActiveNoneEffectAliasArray
    {0x098, Kind::names, 0,
     "M_Common_Underground|M_Lurker_UnderGround|Check_NotTargetItem|Check_NotTargetItem_Step|Check_NotTargetItem_Skill|"
     "Check_NotTargetItem_Stance|SBOClass_BlinkMark"}, // CheckActiveNoneEffectAliasArrayWhenEasyMode
    // SBOClass_BlinkLone
    {0x024, Kind::f32, 500.0f, nullptr},           // FarDistance
    {0x068, Kind::names, 0, "SBOClass_BlinkMark"}, // CheckActiveEffectAliasArray
    {0x088, Kind::names, 0, "SBOClass_BlinkMark"}, // CheckActiveEffectAliasArrayWhenEasyMode
    // SBOClass_BlinkMark
    {0x19c, Kind::f32, 1.5f, nullptr}, // LifeTime
    // SBOClass_BlinkCrit
    {0x164, Kind::u8, 38, nullptr},    // StatType
    {0x174, Kind::f32, 0.0f, nullptr}, // CalculationValue
    // SBOClass_BlinkCast
    {0x034, Kind::name, 0, "SBOClass_BlinkHit"}, // NextStepAlias
    {0x110, Kind::string, 0,
     "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}, "
     "{\"Alias\":\"AddHitDefense_BNSkill\", \"CalculationValue\":2, \"Time\":0.9}, "
     "{\"Alias\":\"SBOClass_BlinkCrit\"}]"}, // StartSelfEffect
    {0x120, Kind::string, 0, "[{\"Alias\":\"Check_EveSkill\"}, {\"Alias\":\"SBOClass_BlinkMark\"}]"}, // StartTargetEffect
    {0x240, Kind::u8, 0, nullptr}, // CanCutoff
    // SBOClass_BlinkVanish
    {0x018, Kind::f32, 0.3f, nullptr},              // Duration
    {0x034, Kind::name, 0, "SBOClass_BlinkBehind"}, // NextStepAlias
    {0x110, Kind::string, 0,
     "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}, "
     "{\"Alias\":\"DisableLockOnControl_Skill\"}, "
     "{\"Alias\":\"AddHitDefense_BNSkill\", \"CalculationValue\":2, \"Time\":0.9}, "
     "{\"Alias\":\"SBOClass_BlinkCrit\"}]"}, // StartSelfEffect
    {0x138, Kind::names, 0, ""}, // SelfMoveAliasArray
    // SBOClass_BlinkBehind
    {0x018, Kind::f32, 0.45f, nullptr},                                     // Duration
    {0x034, Kind::name, 0, "SBOClass_BlinkHit"},                            // NextStepAlias
    {0x138, Kind::names, 0, "P_Eve_Sword_Normal_FlashBehindAttack1_Move2"}, // SelfMoveAliasArray
    {0x160, Kind::name, 0, "None"},                                         // ShowPath
    // SBOClass_BlinkHit
    {0x034, Kind::name, 0, "SBOClass_BurstFinish"}, // NextStepAlias
    {0x0b8, Kind::string, 0,
     "[{\"Effect\":\"SBOClass_BlinkMark\",\"NextStepAlias\":\"SBOClass_BlinkNext2\",\"bCheckTarget\":0,\"bHit\":1,"
     "\"bParry\":0,\"bJustParry\":0}]"}, // NextStepCheckEffectArray
    {0x0cc, Kind::name, 0, "SBOClass_BlinkResult"}, // SkillResultAlias
    // SBOClass_BlinkNext2
    {0x034, Kind::name, 0, "SBOClass_BlinkHit2"},  // NextStepAlias
    {0x09c, Kind::name, 0, "SBOClass_BlinkLone2"}, // NextStepAliasWhenNoTarget
    {0x110, Kind::string, 0,
     "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}, "
     "{\"Alias\":\"AddHitDefense_BNSkill\", \"CalculationValue\":2, \"Time\":0.9}, "
     "{\"Alias\":\"SBOClass_BlinkCrit\"}]"}, // StartSelfEffect
    {0x1b4, Kind::name, 0, "SBOClass_BlinkNext"}, // OverrideTargetFilterAlias
    {0x248, Kind::string, 0, ""},                 // ConditionEnd1
    // SBOClass_BlinkHit2
    {0x034, Kind::name, 0, "SBOClass_BlinkNext3"}, // NextStepAlias
    {0x0b8, Kind::string, 0, ""},                  // NextStepCheckEffectArray
    {0x1b4, Kind::name, 0, "SBOClass_BlinkNext"},  // OverrideTargetFilterAlias
    // SBOClass_BlinkNext3
    {0x034, Kind::name, 0, "SBOClass_BlinkHit3"},   // NextStepAlias
    {0x09c, Kind::name, 0, "SBOClass_BurstFinish"}, // NextStepAliasWhenNoTarget
    // SBOClass_BlinkHit3
    {0x034, Kind::name, 0, "SBOClass_BurstFinish"}, // NextStepAlias
    // SBOClass_BlinkLone2
    {0x034, Kind::name, 0, "SBOClass_BlinkLoneHit2"}, // NextStepAlias
    {0x09c, Kind::name, 0, "SBOClass_BurstFinish"},   // NextStepAliasWhenNoTarget
    {0x110, Kind::string, 0,
     "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}, "
     "{\"Alias\":\"AddHitDefense_BNSkill\", \"CalculationValue\":2, \"Time\":0.9}, "
     "{\"Alias\":\"SBOClass_BlinkCrit\"}]"}, // StartSelfEffect
    {0x1b4, Kind::name, 0, "SBOClass_BlinkLone"}, // OverrideTargetFilterAlias
    {0x240, Kind::u8, 0, nullptr},                // CanCutoff
    // SBOClass_BlinkLoneHit2
    {0x018, Kind::f32, 0.35f, nullptr},               // Duration
    {0x020, Kind::f32, 0.5f, nullptr},                // SkillAttackDamageRate
    {0x024, Kind::f32, 0.5f, nullptr},                // SkillShieldAttackDamageRate
    {0x034, Kind::name, 0, "SBOClass_BlinkLoneHit3"}, // NextStepAlias
    {0x1b4, Kind::name, 0, "SBOClass_BlinkLone"},     // OverrideTargetFilterAlias
    // SBOClass_BlinkLoneHit3
    {0x018, Kind::f32, 0.1f, nullptr},              // Duration
    {0x034, Kind::name, 0, "SBOClass_BurstFinish"}, // NextStepAlias
    // SBOClass_BlinkResult
    {0x018, Kind::string, 0, ""}, // ResultSelfCommonEffect
    {0x028, Kind::string, 0,
     "[{\"Alias\":\"SkillDamage_Eve\"}, {\"Alias\":\"SkillCancel\"}, {\"Alias\":\"BlockSkill\", \"Time\":0.2}, "
     "{\"Alias\":\"SBOClass_BlinkMark\"}]"}, // ResultTargetCommonEffect
    {0x258, Kind::string, 0, ""}, // ResultSelfCriticalEffect
    // SBOClass_BlinkStrike
    {0x058, Kind::names, 0, ""},                    // AchievementTags
    {0x088, Kind::u8, 1, nullptr},                  // bCheckTargetExists
    {0x0b4, Kind::name, 0, "SBOClass_BlinkFilter"}, // TargetFilterAlias
    {0x0bc, Kind::name, 0, "SBOClass_BlinkLock"},   // LockOnOverrideTargetFilterAlias
    {0x100, Kind::name, 0, "SBOClass_BlinkCast"},   // FirstSkillActiveAlias
    {0x140, Kind::f32, 5.0f, nullptr},              // AttackDamageRate
    {0x144, Kind::f32, 5.0f, nullptr},              // ShieldAttackDamageRate
    {0x17c, Kind::name, 0, "None"},                 // AcquisitionSkillAlias
    // Afterimage's rows.
    // SBOClass_Afterimage
    {0x014, Kind::name, 0, "SBOClass_Afterimage"}, // Flag
    {0x164, Kind::u8, 37, nullptr},                // StatType
    {0x174, Kind::f32, 10.0f, nullptr},            // CalculationValue
    {0x192, Kind::u8, 1, nullptr},                 // bStatRestore
    {0x193, Kind::u8, 1, nullptr},                 // Overlap
    {0x19c, Kind::f32, 6.0f, nullptr},             // LifeTime
    {0x2c8, Kind::u8, 4, nullptr},                 // ActorState1
    {0x2c9, Kind::u8, 0, nullptr},                 // ActorState2
    {0x2ca, Kind::u8, 0, nullptr},                 // ActorState3
    {0x414, Kind::u8, 2, nullptr},                 // ConditionChainType
    {0x418, Kind::names, 0, "SBOClass_AfterStop|SBOClass_AfterShield"}, // ConditionChainSelfEffectAliasArray
    {0x428, Kind::names, 0,
     "SBOClass_AfterStun|SBOClass_AfterStunElite|SBOClass_BossSway|"
     "SBOClass_AfterStrike"}, // ConditionChainTargetEffectAliasArray
    // SBOClass_AfterStop
    {0x020, Kind::names, 0, "SBOClass_Afterimage"}, // DispelFlagsArray
    {0x19c, Kind::f32, 0.0f, nullptr},              // LifeTime
    {0x1a0, Kind::f32, 0.02f, nullptr},             // StartDelayTime
    {0x290, Kind::names, 0, "SBOClass_AfterTwo"},   // ChainEffectAliasArray
    // SBOClass_AfterTwo
    {0x014, Kind::name, 0, "SBOClass_AfterTwo"},                       // Flag
    {0x080, Kind::names, 0, "SBOClass_AfterClock"},                    // ConditionActive_CheckEffectAliasArray
    {0x418, Kind::names, 0, "SBOClass_AfterEnd|SBOClass_AfterShield"}, // ConditionChainSelfEffectAliasArray
    // SBOClass_AfterClock
    {0x19c, Kind::f32, 6.0f, nullptr},            // LifeTime
    {0x290, Kind::names, 0, "SBOClass_AfterEnd"}, // ChainEffectAliasArray
    // SBOClass_AfterEnd
    {0x020, Kind::names, 0, "SBOClass_AfterTwo"}, // DispelFlagsArray
    {0x290, Kind::names, 0, ""},                  // ChainEffectAliasArray
    // SBOClass_AfterStun
    {0x19c, Kind::f32, 2.0f, nullptr},                        // LifeTime
    {0x250, Kind::string, 0, "Condition/Result_State_Stun"}, // ActiveShowPath
    // SBOClass_AfterStunElite
    {0x19c, Kind::f32, 1.0f, nullptr},                        // LifeTime
    {0x250, Kind::string, 0, "Condition/Result_State_Stun"}, // ActiveShowPath
    // SBOClass_AfterShield
    {0x1a0, Kind::f32, 0.0f, nullptr}, // StartDelayTime
    // SBOClass_AfterCast
    {0x018, Kind::f32, 0.5f, nullptr}, // Duration
    {0x110, Kind::string, 0,
     "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}, "
     "{\"Alias\":\"AddHitDefense_BNSkill\", \"CalculationValue\":2, \"Time\":0.7}, "
     "{\"Alias\":\"Check_LinkIgnore_Step\"}, {\"Alias\":\"SBOClass_Afterimage\"}]"}, // StartSelfEffect
    {0x138, Kind::names, 0, "M_Scarlet_CounterMove_Move1"},                      // SelfMoveAliasArray
    {0x160, Kind::name, 0, "CH_M_NA_961_Scarlet/Skill/M_Scarlet_CounterMove"}, // ShowPath
    {0x1f9, Kind::u8, 0, nullptr},                                               // bLookAtTarget
};
constexpr Row kClassesRecipe[] = {
    {Table::filter, "SBOClass_Area600", "Item_P_GrenadeArea_Target", 9101901u, 0, 1},
    {Table::filter, "SBOClass_One1500", "SBOClass_Area600", 9101902u, 1, 2},
    {Table::filter, "SBOClass_One4000", "SBOClass_One1500", 9101903u, 3, 1},
    {Table::filter, "SBOClass_Lock1500", "SBOClass_One1500", 9101904u, 4, 1},
    {Table::filter, "SBOClass_Lock4000", "SBOClass_One4000", 9101905u, 5, 1},
    {Table::filter, "SBOClass_ShockFilter", "Item_P_GrenadeArea_Target", 9101911u, 6, 1},
    {Table::filter, "SBOClass_RicochetFilter", "Item_P_GrenadeArea_Target", 9101912u, 7, 1},
    {Table::filter, "SBOClass_BreakerFilter", "Item_P_GrenadeArea_Target", 9101913u, 8, 1},
    {Table::filter, "SBOClass_FieldTarget", "Item_Heal_GrenadeArea_Target", 9101914u, 9, 1},
    {Table::filter, "SBOClass_SlowArea", "Enemy_3DCircle", 9101915u, 10, 1},
    {Table::filter, "SBOClass_NextTarget", "SBOClass_One1500", 9101916u, 11, 2},
    {Table::effect, "SBOClass_HealPulse", "Item_HP_Recovery", 9101001u, 13, 4},
    {Table::effect, "SBOClass_SecondWind", "CheckHP_ATL_A", 9101002u, 17, 6},
    {Table::effect, "SBOClass_SecondWindHeal", "SBOClass_HealPulse", 9101003u, 23, 2},
    {Table::effect, "SBOClass_Sentry", "Item_Heal_Grenade_Area", 9101011u, 25, 8},
    {Table::effect, "SBOClass_SentryHit", "Item_Trap_Grenade_Explode_Damage_Fixed", 9101012u, 33, 3},
    {Table::effect, "SBOClass_ShieldUp", "Item_Buff_Defensive_MaxShield", 9101021u, 36, 3},
    {Table::effect, "SBOClass_ShieldFill", "ShieldRecover_PC", 9101022u, 39, 3},
    {Table::effect, "SBOClass_Brace", "FinalHPDamageReduceRate030_Infinite", 9101023u, 42, 4},
    {Table::effect, "SBOClass_Battery", "Test_BetaGaugeFull", 9101031u, 46, 2},
    {Table::effect, "SBOClass_Barrier", "M_Cocoon_Barrier", 9101032u, 48, 8},
    {Table::effect, "SBOClass_Ricochet", "P_Eve_Buff_HPRecoverWhenAttack", 9101041u, 56, 4},
    {Table::effect, "SBOClass_RicochetArea", "Item_Buff_Defensive_MaxShield", 9101042u, 60, 8},
    {Table::effect, "SBOClass_RicochetHit", "SBOClass_SentryHit", 9101043u, 68, 1},
    {Table::effect, "SBOClass_Shockwave", "SBOClass_RicochetArea", 9101044u, 69, 3},
    {Table::effect, "SBOClass_ShockwaveHit", "SBOClass_SentryHit", 9101045u, 72, 1},
    {Table::effect, "SBOClass_Scan", "SBOClass_Shockwave", 9101051u, 73, 2},
    {Table::effect, "SBOClass_Mark", "T_WeakPointDamage", 9101052u, 75, 6},
    {Table::effect, "SBOClass_LongShot", "SBOClass_Scan", 9101053u, 81, 3},
    {Table::effect, "SBOClass_LongShotHit", "SBOClass_SentryHit", 9101054u, 84, 1},
    {Table::effect, "SBOClass_ScanLock", "SBOClass_Scan", 9101055u, 85, 1},
    {Table::effect, "SBOClass_LongShotLock", "SBOClass_LongShot", 9101056u, 86, 1},
    {Table::effect, "SBOClass_Counter", "StoryEffect_IncreaseJustTime1", 9101061u, 87, 4},
    {Table::effect, "SBOClass_Surge", "SBOClass_Ricochet", 9101062u, 91, 4},
    {Table::effect, "SBOClass_SurgeHeal", "P_Eve_Buff_HPRecoverWhenAttack_GainHP", 9101063u, 95, 5},
    {Table::effect, "SBOClass_StasisA", "SBOClass_Scan", 9101071u, 100, 1},
    {Table::effect, "SBOClass_StasisB", "SBOClass_StasisA", 9101072u, 101, 1},
    {Table::effect, "SBOClass_StasisC", "SBOClass_StasisA", 9101073u, 102, 1},
    {Table::effect, "SBOClass_StasisALock", "SBOClass_StasisA", 9101074u, 103, 1},
    {Table::effect, "SBOClass_StasisBLock", "SBOClass_StasisB", 9101075u, 104, 1},
    {Table::effect, "SBOClass_StasisCLock", "SBOClass_StasisC", 9101076u, 105, 1},
    {Table::effect, "SBOClass_StasisA1", "MinimumHP_5p", 9101081u, 106, 9},
    {Table::effect, "SBOClass_StasisA2", "SBOClass_StasisA1", 9101082u, 115, 2},
    {Table::effect, "SBOClass_StasisA3", "SBOClass_StasisA1", 9101083u, 117, 2},
    {Table::effect, "SBOClass_StasisB1", "SBOClass_StasisA1", 9101084u, 119, 1},
    {Table::effect, "SBOClass_StasisB2", "SBOClass_StasisA2", 9101085u, 120, 1},
    {Table::effect, "SBOClass_StasisB3", "SBOClass_StasisA3", 9101086u, 121, 1},
    {Table::effect, "SBOClass_StasisC1", "SBOClass_StasisA1", 9101087u, 122, 1},
    {Table::effect, "SBOClass_StasisC2", "SBOClass_StasisA2", 9101088u, 123, 1},
    {Table::effect, "SBOClass_StasisC3", "SBOClass_StasisA3", 9101089u, 124, 1},
    {Table::effect, "SBOClass_Breaker", "SBOClass_Shockwave", 9101091u, 125, 2},
    {Table::effect, "SBOClass_BreakerHit", "Item_P_GrenadeAreaEffect_Percentage", 9101092u, 127, 2},
    {Table::effect, "SBOClass_BreakerBoss", "Item_P_GrenadeAreaEffect_Percentage_Boss", 9101093u, 129, 1},
    {Table::effect, "SBOClass_SlowA", "TestTimeSlow", 9101094u, 130, 4},
    {Table::effect, "SBOClass_SlowB", "SBOClass_SlowA", 9101095u, 134, 1},
    {Table::effect, "SBOClass_SlowC", "SBOClass_SlowA", 9101096u, 135, 1},
    {Table::effect, "SBOClass_AfterGlow", "SBOClass_HealPulse", 9101112u, 136, 2},
    {Table::effect, "SBOClass_Cover", "SBOClass_Brace", 9101143u, 138, 4},
    {Table::effect, "SBOClass_PulseShield", "SBOClass_ShieldFill", 9101201u, 142, 1},
    {Table::effect, "SBOClass_StrikeShield", "SBOClass_ShieldFill", 9101202u, 143, 3},
    {Table::effect, "SBOClass_Field", "Item_Heal_Grenade", 9101203u, 146, 1},
    {Table::effect, "SBOClass_FieldSetup", "Item_Heal_Grenade_Setup", 9101204u, 147, 1},
    {Table::effect, "SBOClass_FieldArea", "Item_Heal_Grenade_Area", 9101205u, 148, 2},
    {Table::effect, "SBOClass_FieldHeal", "Item_Heal_Grenade_Heal", 9101206u, 150, 3},
    {Table::effect, "SBOClass_FieldCover", "SBOClass_Brace", 9101207u, 153, 4},
    {Table::effect, "SBOClass_FieldShield", "SBOClass_ShieldFill", 9101208u, 157, 1},
    {Table::effect, "SBOClass_SentryTwo", "SBOClass_Sentry", 9101209u, 158, 2},
    {Table::effect, "SBOClass_ShieldAgain", "SBOClass_ShieldFill", 9101210u, 160, 2},
    {Table::effect, "SBOClass_ShieldFlow", "SBOClass_Sentry", 9101211u, 162, 3},
    {Table::effect, "SBOClass_ShieldDrip", "SBOClass_ShieldFill", 9101212u, 165, 2},
    {Table::effect, "SBOClass_BraceShield", "SBOClass_ShieldFill", 9101213u, 167, 1},
    {Table::effect, "SBOClass_BraceAttack", "SBOClass_Surge", 9101214u, 168, 4},
    {Table::effect, "SBOClass_BarrierShield", "SBOClass_ShieldFill", 9101215u, 172, 1},
    {Table::effect, "SBOClass_BarrierSlow", "SBOClass_SlowA", 9101216u, 173, 3},
    {Table::effect, "SBOClass_BatteryHeal", "SBOClass_HealPulse", 9101217u, 176, 1},
    {Table::effect, "SBOClass_BatteryShield", "SBOClass_ShieldFill", 9101218u, 177, 1},
    {Table::effect, "SBOClass_ShockAgain", "SBOClass_Shockwave", 9101219u, 178, 2},
    {Table::effect, "SBOClass_ShockAgainHit", "SBOClass_ShockwaveHit", 9101220u, 180, 1},
    {Table::effect, "SBOClass_RicochetHeal", "SBOClass_SurgeHeal", 9101221u, 181, 1},
    {Table::effect, "SBOClass_ScanNext", "SBOClass_Scan", 9101222u, 182, 2},
    {Table::effect, "SBOClass_SurgeShield", "SBOClass_ShieldFill", 9101223u, 184, 1},
    {Table::effect, "SBOClass_StasisBeta", "SBOClass_Battery", 9101224u, 185, 1},
    {Table::effect, "SBOClass_StasisNextA", "SBOClass_StasisA", 9101225u, 186, 2},
    {Table::effect, "SBOClass_StasisNextB", "SBOClass_StasisB", 9101226u, 188, 2},
    {Table::effect, "SBOClass_StasisNextC", "SBOClass_StasisC", 9101227u, 190, 2},
    {Table::effect, "SBOClass_BreakerShield", "SBOClass_ShieldFill", 9101228u, 192, 1},
    {Table::effect, "SBOClass_BreakerStunArea", "SBOClass_Shockwave", 9101229u, 193, 2},
    {Table::effect, "SBOClass_BreakerStun", "HitStun", 9101230u, 195, 2},
    {Table::effect, "SBOClass_BreakerStunElite", "HitStun", 9101231u, 197, 2},
    {Table::effect, "SBOClass_SlowHeal", "SBOClass_HealPulse", 9101232u, 199, 1},
    {Table::effect, "SBOClass_Picked", "SBOClass_RicochetArea", 9101233u, 200, 4},
    {Table::effect, "SBOClass_VitalHeal", "SBOClass_SurgeHeal", 9101195u, 204, 1},
    {Table::result, "SBOClass_VitalHit", "P_Eve_Sword_Burst_MeleeCombatBuff1_1_Hit1", 9102201u, 205, 1},
    {Table::step, "SBOClass_BurstCast", "P_Eve_Sword_Burst_MeleeCombatBuff1_1_Cast1", 9102101u, 206, 2},
    {Table::step, "SBOClass_BurstFinish", "P_Eve_Sword_Burst_MeleeCombatBuff1_1_Finish1", 9102102u, 208, 1},
    {Table::step, "SBOClass_VitalCast", "P_Eve_Sword_Burst_FinishAttack1_1_Cast1", 9102103u, 209, 4},
    {Table::step, "SBOClass_VitalBlow", "P_Eve_Sword_Burst_FinishAttack1_1_Hit1", 9102104u, 213, 2},
    {Table::skill, "SBOClass_Burst1", "P_Eve_Sword_Burst_MeleeCombatBuff1_1", 9102001u, 215, 3},
    {Table::skill, "SBOClass_Burst2", "P_Eve_Sword_Burst_MeleeCombatBuff1_1", 9102002u, 218, 3},
    {Table::skill, "SBOClass_Burst3", "P_Eve_Sword_Burst_MeleeCombatBuff1_1", 9102003u, 221, 3},
    {Table::skill, "SBOClass_Burst4", "P_Eve_Sword_Burst_MeleeCombatBuff1_1", 9102004u, 224, 3},
    {Table::skill, "SBOClass_VitalStrike", "P_Eve_Sword_Burst_FinishAttack1_1", 9102005u, 227, 8},
    {Table::character, "SBOClass_Field", "Item_HealGrenade", 9102301u, 235, 1},
    {Table::effect, "SBOClass_Dressing", "SBOClass_ShieldFlow", 9101234u, 236, 2},
    {Table::effect, "SBOClass_DressingHeal", "SBOClass_SurgeHeal", 9101235u, 238, 1},
    {Table::effect, "SBOClass_DroneShot", "SBOClass_LongShot", 9101236u, 239, 3},
    {Table::effect, "SBOClass_DroneShotLock", "SBOClass_DroneShot", 9101237u, 242, 2},
    {Table::result, "SBOClass_DroneShotHit", "P_Eve_Gun_ShootMissile1_Projectile1_Hit1", 9102202u, 244, 3},
    {Table::projectile, "SBOClass_DroneMissile", "P_Eve_Gun_ShootMissile1_Projectile1", 9102401u, 247, 1},
    {Table::effect, "SBOClass_OnKill", "BlockShieldRegenWhenHit_PC", 9101300u, 248, 5},
    {Table::effect, "SBOClass_Killed", "SBOClass_Picked", 9101301u, 253, 2},
    {Table::effect, "SBOClass_OnHit", "SBOClass_OnKill", 9101302u, 255, 3},
    {Table::effect, "SBOClass_Struck", "SBOClass_Picked", 9101303u, 258, 2},
    {Table::effect, "SBOClass_OnHurt", "SBOClass_OnKill", 9101304u, 260, 3},
    {Table::effect, "SBOClass_Hurt", "SBOClass_Picked", 9101305u, 263, 2},
    {Table::effect, "SBOClass_GiveHeal", "SBOClass_SurgeHeal", 9101306u, 265, 3},
    {Table::effect, "SBOClass_GiveShield", "SBOClass_ShieldFill", 9101307u, 268, 2},
    {Table::effect, "SBOClass_GiveBurst", "Item_HP2Burst_Potion_GainBurstGauge", 9101308u, 270, 1},
    {Table::effect, "SBOClass_GiveBeta", "SBOClass_Battery", 9101309u, 271, 1},
    {Table::effect, "SBOClass_Guard", "FinalHPDamageReduceRate030_Infinite", 9101310u, 272, 3},
    {Table::effect, "SBOClass_Power", "StoryEffect_IncreaseDamage1", 9101311u, 275, 3},
    {Table::effect, "SBOClass_PowerGun", "StoryEffect_IncreaseRangeDamage1", 9101312u, 278, 3},
    {Table::effect, "SBOClass_Speed", "P_Eve_AttackSpeed", 9101313u, 281, 4},
    {Table::effect, "SBOClass_EliteTag", "SBOClass_Picked", 9101314u, 285, 5},
    {Table::effect, "SBOClass_KillTag", "SBOClass_Picked", 9101319u, 290, 6},
    {Table::effect, "SBOClass_KilledElite", "SBOClass_Picked", 9101315u, 296, 2},
    {Table::effect, "SBOClass_PassiveEnd", "T_Buff_Dispel", 9101316u, 298, 1},
    {Table::effect, "SBOClass_Lifeline", "Immortal", 9101320u, 299, 4},
    {Table::effect, "SBOClass_LifelineRest", "SBOClass_Picked", 9101321u, 303, 2},
    {Table::step, "SBOClass_PulseCast", "SBOClass_BurstCast", 9102110u, 305, 1},
    {Table::effect, "SBOClass_Purge", "SBOClass_Brace", 9101324u, 306, 5},
    {Table::effect, "SBOClass_PurgeHeal", "SBOClass_DressingHeal", 9101325u, 311, 3},
    {Table::effect, "SBOClass_PurgeGuard", "ImmuneAbnormal", 9101326u, 314, 6},
    {Table::step, "SBOClass_PurgeCast", "SBOClass_BurstCast", 9102111u, 320, 2},
    {Table::effect, "SBOClass_PurgePrice", "Item_HP2Burst_Potion_GainBurstGauge", 9101327u, 322, 1},
    {Table::effect, "SBOClass_Revive", "SBOClass_Dressing", 9101328u, 323, 3},
    {Table::effect, "SBOClass_ReviveHeal", "SBOClass_PurgeHeal", 9101329u, 326, 1},
    {Table::effect, "SBOClass_ReviveNow", "SBOClass_PurgeHeal", 9101330u, 327, 1},
    {Table::effect, "SBOClass_ReviveCover", "SBOClass_Cover", 9101331u, 328, 2},
    {Table::step, "SBOClass_ReviveCast", "SBOClass_BurstCast", 9102112u, 330, 1},
    {Table::effect, "SBOClass_HealUp", "SBOClass_Guard", 9101323u, 331, 3},
    {Table::effect, "SBOClass_Cleanse", "T_Buff_Dispel", 9101322u, 334, 1},
    {Table::effect, "SBOClass_PotionBack", "P_Eve_Bullet1_Refill", 9101332u, 335, 2},
    {Table::effect, "SBOClass_SmallBack", "SBOClass_PotionBack", 9101333u, 337, 1},
    {Table::effect, "SBOClass_TumblerBack", "SBOClass_PotionBack", 9101334u, 338, 1},
    {Table::step, "SBOClass_ShieldBoostCast", "SBOClass_BurstCast", 9102120u, 339, 1},
    {Table::step, "SBOClass_BraceCast", "SBOClass_BurstCast", 9102121u, 340, 2},
    {Table::effect, "SBOClass_BraceSteady", "AddHitDefense3_Infinite", 9101389u, 342, 4},
    {Table::filter, "SBOClass_DareFilter", "Item_P_GrenadeArea_Target", 9101925u, 346, 1},
    {Table::effect, "SBOClass_Dare", "KeepDetectTarget_10s", 9101380u, 347, 4},
    {Table::effect, "SBOClass_DareGuard", "SBOClass_Brace", 9101381u, 351, 4},
    {Table::effect, "SBOClass_DareFill", "SBOClass_ShieldFill", 9101382u, 355, 2},
    {Table::effect, "SBOClass_DareMark", "SBOClass_Mark", 9101383u, 357, 4},
    {Table::step, "SBOClass_DareCast", "SBOClass_BurstCast", 9102122u, 361, 2},
    {Table::step, "SBOClass_DareBlow", "SBOClass_VitalBlow", 9102123u, 363, 2},
    {Table::result, "SBOClass_DareHit", "P_Eve_Tachy_Normal_Guard1_1_Guard1", 9102220u, 365, 2},
    {Table::skill, "SBOClass_Challenge", "SBOClass_VitalStrike", 9102020u, 367, 1},
    {Table::filter, "SBOClass_SlamFilter", "Item_P_GrenadeArea_Target", 9101926u, 368, 1},
    {Table::effect, "SBOClass_Slam1", "SBOClass_StrikeShield", 9101384u, 369, 1},
    {Table::effect, "SBOClass_Slam2", "SBOClass_Slam1", 9101385u, 370, 1},
    {Table::effect, "SBOClass_Slam3", "SBOClass_Slam1", 9101386u, 371, 1},
    {Table::effect, "SBOClass_Slam4", "SBOClass_Slam1", 9101387u, 372, 1},
    {Table::effect, "SBOClass_SlamBalance", "Item_Flash_GrenadeAreaEffect2", 9101388u, 373, 3},
    {Table::step, "SBOClass_SlamCast", "SBOClass_VitalCast", 9102124u, 376, 4},
    {Table::step, "SBOClass_SlamBlow", "SBOClass_VitalBlow", 9102125u, 380, 2},
    {Table::result, "SBOClass_SlamHit", "SBOClass_VitalHit", 9102221u, 382, 3},
    {Table::skill, "SBOClass_GuardSlam", "SBOClass_VitalStrike", 9102021u, 385, 1},
    {Table::effect, "SBOClass_Riposte", "SBOClass_Brace", 9101390u, 386, 6},
    {Table::effect, "SBOClass_RiposteEnd", "T_Buff_Dispel", 9101391u, 392, 3},
    {Table::effect, "SBOClass_PlateBlast", "SBOClass_Shockwave", 9101392u, 395, 2},
    {Table::effect, "SBOClass_PlateStunArea", "SBOClass_Shockwave", 9101393u, 397, 2},
    {Table::effect, "SBOClass_PlateStun", "SBOClass_BreakerStun", 9101394u, 399, 1},
    {Table::effect, "SBOClass_PlateStunElite", "SBOClass_BreakerStunElite", 9101395u, 400, 1},
    {Table::effect, "SBOClass_PlateBoss", "SBOClass_SlamBalance", 9101396u, 401, 3},
    {Table::effect, "SBOClass_BossSway", "SBOClass_SlamBalance", 9101318u, 404, 5},
    {Table::effect, "SBOClass_ShockStun", "SBOClass_BreakerStun", 9101440u, 409, 1},
    {Table::effect, "SBOClass_ShockStunElite", "SBOClass_BreakerStunElite", 9101441u, 410, 1},
    {Table::effect, "SBOClass_CataclysmSway", "SBOClass_SlamBalance", 9101442u, 411, 3},
    {Table::effect, "SBOClass_Cataclysm", "SBOClass_Shockwave", 9101443u, 414, 1},
    {Table::step, "SBOClass_ShockwaveCast", "SBOClass_BurstCast", 9102150u, 415, 1},
    {Table::effect, "SBOClass_RicochetStorm", "SBOClass_Ricochet", 9101444u, 416, 2},
    {Table::effect, "SBOClass_RicochetAgain", "SBOClass_RicochetArea", 9101445u, 418, 2},
    {Table::effect, "SBOClass_RicochetAgainHeal", "SBOClass_SurgeHeal", 9101446u, 420, 1},
    {Table::step, "SBOClass_RicochetCast", "SBOClass_BurstCast", 9102151u, 421, 1},
    {Table::filter, "SBOClass_DropNear", "SBOClass_One1500", 9101931u, 422, 1},
    {Table::filter, "SBOClass_DropLock", "SBOClass_Lock1500", 9101932u, 423, 1},
    {Table::filter, "SBOClass_DropArea", "P_Eve_Sword_Burst_FinishAttack1_1_HitArea", 9101933u, 424, 1},
    {Table::effect, "SBOClass_DropBreak", "SBOClass_BreakerHit", 9101447u, 425, 1},
    {Table::effect, "SBOClass_DropBreakBoss", "SBOClass_BreakerBoss", 9101448u, 426, 1},
    {Table::effect, "SBOClass_DropStun", "SBOClass_BreakerStun", 9101449u, 427, 1},
    {Table::effect, "SBOClass_DropStunElite", "SBOClass_BreakerStunElite", 9101450u, 428, 1},
    {Table::effect, "SBOClass_DropStunning", "SBOClass_Picked", 9101451u, 429, 3},
    {Table::effect, "SBOClass_MeteorHit", "SBOClass_ShockwaveHit", 9101452u, 432, 2},
    {Table::effect, "SBOClass_DropMeteor", "SBOClass_DropStunning", 9101453u, 434, 1},
    {Table::effect, "SBOClass_DropGlow", "SBOClass_Picked", 9101466u, 435, 1},
    {Table::step, "SBOClass_DropRise", "P_Eve_Sword_Burst_FinishAttack1_1_Cast1", 9102153u, 436, 4},
    {Table::step, "SBOClass_DropDive", "P_Eve_Sword_Air_GuardBreakAttack1_1_Cast2", 9102154u, 440, 2},
    {Table::step, "SBOClass_DropBlow", "P_Eve_Sword_Air_GuardBreakAttack1_1_Hit1", 9102155u, 442, 4},
    {Table::result, "SBOClass_DropHit", "P_Eve_Sword_Air_GuardBreakAttack1_1_Hit1", 9102250u, 446, 3},
    {Table::skill, "SBOClass_DropStrike", "SBOClass_VitalStrike", 9102050u, 449, 6},
    {Table::effect, "SBOClass_FrenzyStack", "StoryEffect_IncreaseDamage1", 9101454u, 455, 5},
    {Table::effect, "SBOClass_FrenzyHeal", "SBOClass_SurgeHeal", 9101455u, 460, 1},
    {Table::effect, "SBOClass_FrenzyHit", "SBOClass_Picked", 9101456u, 461, 3},
    {Table::effect, "SBOClass_FrenzyEnd", "T_Buff_Dispel", 9101457u, 464, 1},
    {Table::effect, "SBOClass_Frenzy", "P_Eve_AttackSpeed", 9101458u, 465, 7},
    {Table::effect, "SBOClass_FrenzyMore", "SBOClass_Frenzy", 9101459u, 472, 1},
    {Table::step, "SBOClass_FrenzyCast", "SBOClass_BurstCast", 9102152u, 473, 2},
    {Table::step, "SBOClass_FrenzyRise", "SBOClass_BurstFinish", 9102156u, 475, 1},
    {Table::effect, "SBOClass_ExecutionerMark", "SBOClass_Mark", 9101460u, 476, 8},
    {Table::effect, "SBOClass_Executioner", "SBOClass_OnHit", 9101461u, 484, 2},
    {Table::effect, "SBOClass_MomentumSpent", "T_Buff_Dispel", 9101462u, 486, 3},
    {Table::effect, "SBOClass_Momentum", "StoryEffect_IncreaseDamage1", 9101463u, 489, 7},
    {Table::effect, "SBOClass_MomentumNext", "SBOClass_MomentumSpent", 9101464u, 496, 2},
    {Table::effect, "SBOClass_MomentumTwo", "SBOClass_Momentum", 9101465u, 498, 3},
    {Table::effect, "SBOClass_AfterStrike", "SBOClass_SentryHit", 9101508u, 501, 4},
    {Table::effect, "SBOClass_CounterBalance", "P_Eve_SkillTree_JustParry_StaminaDamage", 9101511u, 505, 1},
    {Table::effect, "SBOClass_CounterStrike", "SBOClass_AfterStrike", 9101512u, 506, 1},
    {Table::result, "SBOClass_ParryResult", "P_Eve_Sword_Normal_Guard2_1_JustParry1", 9102240u, 507, 1},
    {Table::result, "SBOClass_DodgeResult", "P_Eve_Tachy_Normal_Guard1_1_Guard1", 9102241u, 508, 1},
    {Table::step, "SBOClass_CounterCast", "SBOClass_BurstCast", 9102160u, 509, 1},
    {Table::effect, "SBOClass_SurgeSpeed", "P_Eve_AttackSpeed", 9101513u, 510, 3},
    {Table::step, "SBOClass_SurgeCast", "SBOClass_BurstCast", 9102161u, 513, 1},
    {Table::filter, "SBOClass_BlinkFilter", "SBOClass_One1500", 9101940u, 514, 1},
    {Table::filter, "SBOClass_BlinkLock", "SBOClass_Lock1500", 9101941u, 515, 1},
    {Table::filter, "SBOClass_BlinkNext", "SBOClass_One1500", 9101942u, 516, 3},
    {Table::filter, "SBOClass_BlinkLone", "SBOClass_One1500", 9101943u, 519, 3},
    {Table::effect, "SBOClass_BlinkMark", "SBOClass_Picked", 9101509u, 522, 1},
    {Table::effect, "SBOClass_BlinkCrit", "AddHitDefense_Skill", 9101510u, 523, 2},
    {Table::step, "SBOClass_BlinkCast", "P_Eve_Tachy_Normal_DashAttackCombo1_1_Cast1", 9102163u, 525, 4},
    {Table::step, "SBOClass_BlinkVanish", "SBOClass_BlinkCast", 9102164u, 529, 4},
    {Table::step, "SBOClass_BlinkBehind", "P_Eve_Sword_Normal_FlashBehindAttack1_1_Cast2", 9102165u, 533, 4},
    {Table::step, "SBOClass_BlinkHit", "P_Eve_Sword_Normal_FlashBehindAttack1_1_Hit1", 9102166u, 537, 3},
    {Table::step, "SBOClass_BlinkNext2", "P_Eve_Sword_JustEvade_DashAttack1_1_Cast1", 9102167u, 540, 5},
    {Table::step, "SBOClass_BlinkHit2", "SBOClass_BlinkHit", 9102168u, 545, 3},
    {Table::step, "SBOClass_BlinkNext3", "SBOClass_BlinkNext2", 9102169u, 548, 2},
    {Table::step, "SBOClass_BlinkHit3", "SBOClass_BlinkHit2", 9102170u, 550, 1},
    {Table::step, "SBOClass_BlinkLone2", "P_Eve_Sword_Normal_LightAttack6_1_Cast1", 9102171u, 551, 5},
    {Table::step, "SBOClass_BlinkLoneHit2", "SBOClass_BlinkHit2", 9102172u, 556, 5},
    {Table::step, "SBOClass_BlinkLoneHit3", "SBOClass_BlinkLoneHit2", 9102173u, 561, 2},
    {Table::result, "SBOClass_BlinkResult", "P_Eve_Sword_Normal_FlashBehindAttack1_1_Hit1", 9102242u, 563, 3},
    {Table::skill, "SBOClass_BlinkStrike", "P_Eve_Sword_Burst_MeleeCombatBuff1_1", 9102040u, 566, 8},
    {Table::effect, "SBOClass_Afterimage", "NoDamageNoHitImmuneAbnormal", 9101500u, 574, 12},
    {Table::effect, "SBOClass_AfterStop", "T_Buff_Dispel", 9101501u, 586, 4},
    {Table::effect, "SBOClass_AfterTwo", "SBOClass_Afterimage", 9101502u, 590, 3},
    {Table::effect, "SBOClass_AfterClock", "SBOClass_Picked", 9101503u, 593, 2},
    {Table::effect, "SBOClass_AfterEnd", "SBOClass_AfterStop", 9101504u, 595, 2},
    {Table::effect, "SBOClass_AfterStun", "SBOClass_BreakerStun", 9101505u, 597, 2},
    {Table::effect, "SBOClass_AfterStunElite", "SBOClass_BreakerStunElite", 9101506u, 599, 2},
    {Table::effect, "SBOClass_AfterShield", "SBOClass_StrikeShield", 9101507u, 601, 1},
    {Table::step, "SBOClass_AfterCast", "SBOClass_BurstCast", 9102162u, 602, 5},
};
constexpr size_t kClassesRows = sizeof kClassesRecipe / sizeof kClassesRecipe[0];
static_assert(kClassesRows < 256, "a row index fits a byte");
constexpr Batch kClasses{"classes", kClassesRecipe, kClassesRows, kClassesPatches};

} // namespace sbo::lion
