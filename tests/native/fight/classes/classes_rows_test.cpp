// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The class tools' rows (fight/classes/classes_rows.h) as the game would hold them: each row starts with what its
// shipped template holds in the game's table (build 26123051), or with the finished row it
// copies, then takes its patches. Checked on the result: IDs and names free and unique, every template and every row a
// row starts known, nothing of a template's own job left (flag, end chain, end condition, potion upgrade, show, delay,
// death kind), no effect without an end, none in a save, no slowing of the whole world, the stats that come
// back, the damage and barrier bounds, the stasis lives on the slowed clock, the bands of control, the slow field, what
// each row of the node steps changes of the row it copies, the heals that count once in 0.4 s.
// For the Burst skills: the two chains of steps, no upgrade, tag or acquisition of EVE's left, the blow's rate, its
// heal, no row that writes a cooldown or a cost. For the mending field: what its effect makes and that actor's effects.
// For the passives: the rows that stay have a flag that the ending row dispels, each trigger starts its own marker.
#include "fight/classes/classes_rows.h"

#include <algorithm>
#include <cassert>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <map>
#include <set>
#include <string>
#include <vector>

using namespace sbo::lion;

namespace {

// The fields read here, by their offset (read in Ghidra, see classes_rows.h).
enum Field : uint16_t {
  flag = 0x14, dispel = 0x20, check_stat = 0x6b, check_kind = 0x6c, check_value = 0x70,
  check_effects = 0x80, check_none = 0x90, ranks = 0xe0,
  stat_type = 0x164, calc = 0x170, value = 0x174, restore = 0x192,
  overlap = 0x193, overlap_count = 0x194, life_type = 0x198, life = 0x19c, delay = 0x1a0, loop = 0x1a4, filter = 0x1b8,
  children = 0x1c0, loop_filter = 0x1e4, loop_children = 0x1f0, keep_show = 0x24a, show = 0x250, chain = 0x290,
  state1 = 0x2c8, state2 = 0x2c9, state3 = 0x2ca, action1 = 0x2fc, action_value1 = 0x300, immune = 0x380,
  end1 = 0x3a0, save = 0x3f1, on_dead = 0x3f2,
  ignore_time = 0x400, aggro = 0x401, dead_type = 0x404, chain_type = 0x414, hit_chain = 0x418, target_chain = 0x428,
  at_place = 0x438, upgrade = 0x48c, upgrade_type = 0x494, upgrade_value = 0x498, shot_filter = 0x54c, shot = 0x554,
  // TargetFilterTable's:
  target = 0x14, many = 0x15, far = 0x24, with = 0x68, without = 0x78, easy_with = 0x88,
  easy_without = 0x98,
  // SkillTable's:
  tags = 0x58, check_target = 0x88, target_filter = 0xb4, lock_filter = 0xbc,
  first_step = 0x100, cool_time = 0x124, cost = 0x130, hurt = 0x140, shield_hurt = 0x144,
  acquire = 0x17c, upgrade1 = 0x18c, upgrade1_type = 0x194, upgrade1_value = 0x198,
  // SkillActiveStepTable's:
  step_type = 0x14, duration = 0x18, step_rate = 0x20, step_shield_rate = 0x24, next_step = 0x34,
  no_target_step = 0x9c, next_check = 0xb8, step_result = 0xcc, start_self = 0x110, start_other = 0x120,
  self_move = 0x138, step_show = 0x160, step_filter = 0x1b4, look_at = 0x1f9, critical = 0x238,
  cutoff = 0x240, step_end = 0x248,
  // SkillResultTable's:
  self_effects = 0x18, target_effects = 0x28, hit_effects = 0x38, critical_self = 0x258, weak_self = 0x298,
  // ProjectileTable's:
  on_hit = 0xcc,
  // CharacterTable's:
  default_effects = 0x220
};
struct Value {
  float f = 0;
  std::string s;
  Value(float number = 0) : f(number) {}
  Value(const char *words) : s(words) {}
};
using Fields = std::map<uint16_t, Value>; // A field left out is 0, None or empty.

// The effects that keep an enemy out of EVE's grenades.
const char *const kNoTarget = "M_Common_Underground|M_Lurker_UnderGround|Check_NotTargetItem|Check_NotTargetItem_Step|"
                              "Check_NotTargetItem_Skill|Check_NotTargetItem_Stance";
// What the healing grenade makes, with the CharacterTable row it names left open.
std::string summon(const std::string &character) {
  return "{ \"CharacterAlias\":\"" + character +
         "\", \"bDamageShareWithOwner\":false, \"SpawnLocationType\":0, \"bDespawnWithOwner\":false, "
         "\"DrawDistance\":10000, \"SpawnLocation\":\"(X=50.000000,Y=0.000000,Z=0.000000)\", "
         "\"SpawnRotationType\":1, \"LimitCount\":3, \"bCheckBlocking\":true, \"bOnGround\":true, "
         "\"CheckGroundStartZOffset\":100, \"CheckGroundEndZOffset\":-350, \"DespawnDistanceToOwner\":10000, "
         "\"bDontDestroy\":TRUE }";
}
// What each shipped template holds in those fields.
const std::map<std::string, Fields> kShipped = {
    {"Item_P_GrenadeArea_Target", {{target, 1}, {many, 1}, {far, 325}, {without, kNoTarget},
      {easy_without, kNoTarget}}},
    {"Item_Heal_GrenadeArea_Target", {{target, 4}, {many, 1}, {far, 400}}},
    {"Enemy_3DCircle", {{target, 1}, {many, 1}, {far, 900}}},
    {"Item_HP_Recovery", {{stat_type, 1}, {calc, 12}, {value, 40}, {life_type, 2}, {life, 0.1f}, {filter, "Self"},
      {show, "Item/P_Item_Potion_Common"}, {upgrade, "RecoveryEnhancement1"}, {upgrade_type, 1},
      {upgrade_value, "10"}}},
    {"CheckHP_ATL_A", {{overlap, 2}, {life_type, 3}, {filter, "Self"}, {end1, "75 %"}}},
    {"Item_Heal_Grenade", {{flag, "Summon"}, {overlap, 2}, {life_type, 2}, {life, 0.1f}, {filter, "Self"},
      {action1, 8}, {action_value1, summon("Item_HealGrenade").c_str()}}},
    {"Item_Heal_Grenade_Setup", {{overlap, 2}, {life_type, 2}, {life, 1}, {show, "Item/P_Item_Heal_Setup"},
      {chain, "Item_Heal_Grenade_Area"}}},
    {"Item_Heal_Grenade_Heal", {{stat_type, 1}, {calc, 12}, {value, 2.5f}, {life_type, 2}, {life, 0.1f},
      {filter, "Self"}, {keep_show, 1}, {show, "Item/P_Item_Heal_Effect"}}},
    {"HitStun", {{dispel, "BlockIntgerForAction"}, {life_type, 2}, {life, 0.1f}, {filter, "Self"}, {state1, 1},
      {action1, 1}}},
    {"Item_Heal_Grenade_Area", {{overlap, 2}, {life_type, 2}, {life, 15}, {loop, 0.5f},
      {loop_filter, "Item_Heal_GrenadeArea_Target"}, {loop_children, "Item_Heal_Grenade_Heal"},
      {show, "Item/P_Item_Heal_Idle"}, {chain, "Item_Heal_Grenade_Suicide"}, {ignore_time, 1}}},
    {"Item_Trap_Grenade_Explode_Damage_Fixed", {{stat_type, 1}, {calc, 1}, {value, -3}, {life_type, 2},
      {life, 0.1f}, {delay, 0.01f}, {filter, "Self"}, {dead_type, "Explosion1"}}},
    {"Item_Buff_Defensive_MaxShield", {{stat_type, 10}, {value, 3}, {restore, 1}, {overlap, 1}, {life_type, 2},
      {life, 10}, {filter, "Self"}, {show, "Item/P_Item_Potion_Common"}}},
    {"ShieldRecover_PC", {{stat_type, 7}, {calc, 10}, {value, 20}, {life_type, 2}, {filter, "Self"}}},
    {"FinalHPDamageReduceRate030_Infinite", {{flag, "HPDamageReduce"}, {stat_type, 71}, {calc, 7}, {value, 30},
      {restore, 1}, {overlap, 2}, {life_type, 3}, {filter, "Self"}}},
    {"Test_BetaGaugeFull", {{flag, "TestEffect"}, {stat_type, 14}, {value, 10000}, {life_type, 2},
      {filter, "Self"}}},
    {"M_Cocoon_Barrier", {{flag, "Barrier"}, {stat_type, 56}, {value, 1}, {restore, 1}, {overlap, 2},
      {life_type, 3}, {filter, "Self"}, {keep_show, 1}, {show, "CH_M_NA_57_Cocoon/Basic/M_Cocoon_Barrier"},
      {end1, "not 100 %"}}},
    {"P_Eve_Buff_HPRecoverWhenAttack", {{restore, 1}, {overlap, 1}, {life_type, 2}, {life, 30}, {delay, 0.1f},
      {filter, "Self"}, {show, "Test/T_Eve_Buff_HPRecoverWhenAttack"}, {chain_type, 1},
      {hit_chain, "P_Eve_Buff_HPRecoverWhenAttack_GainHP"}}},
    {"P_Eve_Buff_HPRecoverWhenAttack_GainHP", {{stat_type, 1}, {value, 20}, {overlap, 1}, {life_type, 2},
      {life, 0.1f}, {filter, "Self"}, {show, "CH_P_EVE_01/Basic/P_EVE_SWORD_USE_POTION"}}},
    {"T_WeakPointDamage", {{overlap, 1}, {life_type, 2}, {life, 5}, {filter, "Self"}, {state1, 64}}},
    {"StoryEffect_IncreaseJustTime1", {{stat_type, 119}, {value, 0.05f}, {restore, 1}, {life_type, 3},
      {filter, "Self"}}},
    {"MinimumHP_5p", {{flag, "MinimumHP"}, {stat_type, 107}, {calc, 4}, {value, 5}, {restore, 1}, {overlap, 1},
      {life_type, 3}, {filter, "Self"}}},
    {"Item_P_GrenadeAreaEffect_Percentage", {{ranks, "Animal|Normal1|Normal2|Normal3"}, {stat_type, 7}, {calc, 10},
      {value, -12}, {life_type, 2}, {life, 0.1f}, {filter, "Self"}}},
    {"Item_P_GrenadeAreaEffect_Percentage_Boss", {{ranks, "Boss"}, {stat_type, 7}, {calc, 10}, {value, -12},
      {life_type, 2}, {life, 0.1f}, {filter, "Self"}}},
    {"TestTimeSlow", {{overlap, 2}, {life_type, 2}, {life, 50}, {action1, 11}, {action_value1, "all"},
      {at_place, 1}}},
    {"BlockShieldRegenWhenHit_PC", {{restore, 1}, {overlap, 2}, {life_type, 3}, {delay, 0.1f}, {filter, "Self"},
      {chain_type, 7}, {hit_chain, "BlockShieldRegen_PC"}}},
    {"Item_HP2Burst_Potion_GainBurstGauge", {{stat_type, 18}, {value, 600}, {life_type, 2}, {life, 0.1f},
      {filter, "Self"}}},
    {"StoryEffect_IncreaseDamage1", {{stat_type, 28}, {value, 0.1f}, {restore, 1}, {life_type, 3},
      {filter, "Self"}}},
    {"StoryEffect_IncreaseRangeDamage1", {{stat_type, 31}, {value, 0.1f}, {restore, 1}, {life_type, 3},
      {filter, "Self"}}},
    {"P_Eve_AttackSpeed", {{flag, "P_Eve_AttackSpeed"}, {stat_type, 36}, {calc, 8}, {value, 30}, {restore, 1},
      {overlap, 1}, {life_type, 2}, {life, 10}, {filter, "Self"}}},
    {"P_Eve_Bullet1_Refill", {{life_type, 2}, {life, 0.5f}, {filter, "Self"}, {action1, 22},
      {action_value1, "{\"ItemAlias\":\"Bullet_Normal\", \"RefillTime\":0.01, \"AddCount\":1}"}}},
    {"T_Buff_Dispel", {{dispel, "TestBuff"}, {overlap, 1}, {life_type, 2}, {life, 0.1f}, {filter, "Self"}}},
    {"Immortal", {{flag, "Immortal"}, {life_type, 2}, {life, 0.1f}, {filter, "Self"}, {state1, 27}}},
    {"ImmuneAbnormal", {{life_type, 2}, {life, 0.1f}, {filter, "Self"},
      {immune, "Airborne|Down|Groggy|KnockBack|KnockDown|WallHit|ShieldZero|StaminaDamage"}}},
    {"AddHitDefense3_Infinite", {{flag, "HitDefense"}, {stat_type, 37}, {value, 3}, {restore, 1}, {overlap, 1},
      {life_type, 3}, {filter, "Self"}}},
    {"Item_Flash_GrenadeAreaEffect2", {{stat_type, 12}, {value, -2}, {life_type, 2}, {life, 0.1f}, {filter, "Self"},
      {children, "M_Hydra_InvisibleOff"}, {aggro, 1}}},
    {"KeepDetectTarget_10s", {{flag, "KeepDetect"}, {life_type, 2}, {life, 10}, {filter, "Self"}, {state1, 44}}},
    {"P_Eve_SkillTree_JustParry_StaminaDamage", {{check_none, "NoJustParryStaminaDamage_Infinite"}, {stat_type, 12},
      {calc, 3}, {value, -1}, {life_type, 2}, {filter, "Self"}}},
    {"AddHitDefense_Skill", {{stat_type, 37}, {value, 1}, {restore, 1}, {overlap, 1}, {filter, "Self"}}},
    {"NoDamageNoHitImmuneAbnormal", {{flag, "NoDamageNoHitImmuneAbnormal"}, {life_type, 2}, {life, 0.1f},
      {filter, "Self"}, {state1, 3}, {state2, 83}, {state3, 84},
      {immune, "Airborne|Down|Groggy|KnockBack|KnockDown|WallHit|ShieldZero|StaminaDamage"}}},
    {"T_Buff_Dispel", {{dispel, "TestBuff"}, {overlap, 1}, {life_type, 2}, {life, 0.1f}, {filter, "Self"}}},
    // SkillTable. Its two rows have no second upgrade.
    {"P_Eve_Sword_Burst_MeleeCombatBuff1_1", {{tags, "BurstSkill"},
      {first_step, "P_Eve_Sword_Burst_MeleeCombatBuff1_1_Cast1"}, {cool_time, 1}, {cost, 600}, {hurt, 3},
      {shield_hurt, 3}, {acquire, "MeleeAttackBuff1"}}},
    {"P_Eve_Sword_Burst_FinishAttack1_1", {{tags, "BurstSkill"},
      {target_filter, "P_Eve_Sword_0500_360_500_Target"},
      {first_step, "P_Eve_Sword_Burst_FinishAttack1_1_Cast1"}, {cool_time, 1}, {cost, 600}, {hurt, 8},
      {shield_hurt, 8}, {acquire, "BurstFinishAttack1"}, {upgrade1, "BurstFinishAttack1Upgrade3_1"},
      {upgrade1_type, 4}, {upgrade1_value, "20"}}},
    // SkillActiveStepTable.
    {"P_Eve_Sword_Burst_MeleeCombatBuff1_1_Cast1", {{duration, 0.2f}, {look_at, 1},
      {step_show, "CH_P_EVE_01/Skill/P_Eve_Sword_Burst_MeleeCombatBuff1"},
      {next_step, "P_Eve_Sword_Burst_MeleeCombatBuff1_1_Hit1"},
      {start_self, "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}, "
       "{\"Alias\":\"AddHitDefense_BNSkill\", \"CalculationValue\":2, \"Time\":0.7}, "
       "{\"Alias\":\"Check_LinkIgnore_Step\"}]"}}},
    {"P_Eve_Sword_Burst_MeleeCombatBuff1_1_Finish1", {{duration, 1.3f},
      {start_self, "[{\"Alias\":\"UseSkill_Step\", \"Time\":0.3}, {\"Alias\":\"BlockMove_Step\", \"Time\":0.3}, "
       "{\"Alias\":\"BlockSkill_Step\", \"Time\":0.3}, {\"Alias\":\"P_Eve_MeleeCombatBuff_FX\", \"Time\":10}, "
       "{\"Alias\":\"P_Eve_MeleeCombatBuff_PhysicAttackPower\"}, "
       "{\"Alias\":\"P_Eve_MeleeCombatBuff_AttackSpeed\"}]"}}},
    {"P_Eve_Sword_Burst_FinishAttack1_1_Cast1", {{duration, 0.85f},
      {step_show, "CH_P_EVE_01/Skill/P_Eve_Sword_Burst_FinishAttack1"},
      {self_move, "P_Eve_Sword_Burst_FinishAttack1_1_Move1|P_Eve_Sword_Burst_FinishAttack1_1_Move2"},
      {next_step, "P_Eve_Sword_Burst_FinishAttack1_1_Hit1"},
      {start_self, "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}, "
       "{\"Alias\":\"BlockHuddleUpAction_Skill\"}, {\"Alias\":\"AddHitDefense_BNSkill\", \"CalculationValue\":2, "
       "\"Time\":1}, {\"Alias\":\"Check_LinkIgnore_Step\"}]"}}},
    {"P_Eve_Sword_Burst_FinishAttack1_1_Hit1", {{step_type, 1}, {duration, 0.15f},
      {next_step, "P_Eve_Sword_Burst_FinishAttack1_1_Cast2"}, {step_result, "P_Eve_Sword_Burst_FinishAttack1_1_Hit1"},
      {step_filter, "P_Eve_Sword_Burst_FinishAttack1_1_HitArea"},
      {start_self, "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}, "
       "{\"Alias\":\"Check_LinkIgnore_Step\"}]"}}},
    {"P_Eve_Sword_Air_GuardBreakAttack1_1_Cast2", {{duration, 0.1f},
      {step_show, "CH_P_EVE_01/Skill/P_Eve_Sword_Air_GuardBreakAttack1_L"},
      {self_move, "P_Eve_Sword_Air_GuardBreakAttack1_Move2"},
      {next_step, "P_Eve_Sword_Air_GuardBreakAttack1_1_Cast3"},
      {start_self, "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}]"}}},
    {"P_Eve_Sword_Air_GuardBreakAttack1_1_Hit1", {{step_type, 1}, {duration, 0.06f},
      {next_step, "P_Eve_Sword_Air_GuardBreakAttack1_1_Cast4"},
      {step_result, "P_Eve_Sword_Air_GuardBreakAttack1_1_Hit1"},
      {step_filter, "P_Eve_Sword_Air_GuardBreakAttack1_2_HitArea"},
      {start_self, "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}]"}}},
    {"P_Eve_Tachy_Normal_DashAttackCombo1_1_Cast1", {{duration, 0.75f},
      {step_show, "CH_P_EVE_01/Skill/P_Eve_Tachy_Normal_DashAttackCombo1"},
      {self_move, "P_Eve_Tachy_Normal_DashAttackCombo1_Move1"}, {cutoff, 1},
      {next_step, "P_Eve_Tachy_Normal_DashAttackCombo1_1_Hit1"},
      {start_self, "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockMove_Step\"}]"}}},
    {"P_Eve_Sword_Normal_FlashBehindAttack1_1_Cast2", {{duration, 0.7f},
      {step_show, "CH_P_EVE_01/Skill/P_Eve_Sword_Normal_FlashBehindAttack_E"},
      {self_move, "P_Eve_Sword_Normal_FlashBehindAttack1_Move2|P_Eve_Sword_Normal_FlashBehindAttack1_Move3"},
      {next_step, "P_Eve_Sword_Normal_FlashBehindAttack1_1_Hit1"},
      {start_self, "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}]"}}},
    {"P_Eve_Sword_Normal_FlashBehindAttack1_1_Hit1", {{step_type, 1}, {duration, 0.1f}, {step_rate, 1},
      {step_shield_rate, 1}, {critical, 1}, {next_step, "P_Eve_Sword_Normal_FlashBehindAttack1_1_Finish1"},
      {step_result, "P_Eve_Sword_Normal_FlashBehindAttack1_1_Hit1"},
      {start_self, "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}]"}}},
    {"P_Eve_Sword_JustEvade_DashAttack1_1_Cast1", {{duration, 0.42f},
      {step_show, "CH_P_EVE_01/Skill/P_Eve_Sword_JustEvade_DashAttack1"},
      {self_move, "P_Eve_Sword_Normal_DashAttack1_Move1"}, {step_end, "{\"IsGround\":1}"},
      {next_step, "P_Eve_Sword_JustEvade_DashAttack1_1_Hit1"},
      {start_self, "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockAction_Step\"}]"}}},
    {"P_Eve_Sword_Normal_LightAttack6_1_Cast1", {{duration, 0.25f},
      {step_show, "CH_P_EVE_01/Skill/P_Eve_Sword_Normal_LightAttack6"},
      {self_move, "P_Eve_Sword_Normal_LightAttack6_Move1_RM"}, {cutoff, 1},
      {next_step, "P_Eve_Sword_Normal_LightAttack6_1_Hit1"},
      {start_self, "[{\"Alias\":\"UseSkill_Step\"}, {\"Alias\":\"BlockMove_Step\"}, "
       "{\"Alias\":\"P_Protector_Combo3\"}, {\"Alias\":\"P_Protector_Combo3_MK2\"}]"}}},
    // TargetFilterTable: the area of EVE's Burst finisher.
    {"P_Eve_Sword_Burst_FinishAttack1_1_HitArea", {{target, 1}, {many, 1}, {far, 250}}},
    // SkillResultTable (a step has the same name).
    {"P_Eve_Sword_Burst_MeleeCombatBuff1_1_Hit1", {
      {target_effects, "[{\"Alias\":\"DisableDeadSkill_Lurker\"}, {\"Alias\":\"SkillDamage_Eve\"}]"},
      {hit_effects, "[{\"Alias\":\"HitStun\", \"Time\":1}]"}}},
    {"P_Eve_Tachy_Normal_Guard1_1_Guard1", {}}, // No effect, no show, no move.
    // The hit of EVE's strike from behind. Its step stands above with the same name.
    {"SkillResultTable P_Eve_Sword_Normal_FlashBehindAttack1_1_Hit1", {
      {self_effects, "[{\"Alias\":\"BurstGauge\", \"CalculationValue\":600}]"},
      {target_effects, "[{\"Alias\":\"SkillDamage_Eve\"}, {\"Alias\":\"SkillCancel\"}, {\"Alias\":\"Stun\"}, "
                       "{\"Alias\":\"BlockSkill\", \"Time\":0.2}]"},
      {critical_self, "[{\"Alias\":\"BetaGauge\", \"CalculationValue\":50}]"}}},
    // EVE's perfect parry. Its step has the same name.
    {"SkillResultTable P_Eve_Sword_Normal_Guard2_1_JustParry1", {
      {self_effects, "[{\"Alias\":\"BlockMove_Step\", \"Time\":0.2}, {\"Alias\":\"P_Eve_ResetCoolTime_Guard\"}, "
                     "{\"Alias\":\"BetaGauge\", \"CalculationValue\":65}, "
                     "{\"Alias\":\"P_Eve_SkillTree_JustParry_BetaGauge1\", \"CalculationValue\":5}, "
                     "{\"Alias\":\"P_Eve_SkillTree_JustParry_BetaGauge2\", \"CalculationValue\":10}, "
                     "{\"Alias\":\"P_Protector_Survive3_Parry\"}, {\"Alias\":\"P_Protector_Survive3_MK2_Parry\"}]"},
      {target_effects, "[{\"Alias\":\"P_Eve_SkillTree_JustParry_StaminaDamage\", \"CalculationValue\":-1}]"}}},
    // The hit of EVE's plunge, whose step stands above with the same name.
    {"SkillResultTable P_Eve_Sword_Air_GuardBreakAttack1_1_Hit1", {
      {self_effects, "[{\"Alias\":\"BetaGauge\", \"CalculationValue\":15}, "
                     "{\"Alias\":\"Gear_AdditiveFixedDamage_1_Damage\"}, "
                     "{\"Alias\":\"Gear_AdditiveFixedDamage_2_Damage\"}, "
                     "{\"Alias\":\"Gear_AdditiveFixedDamage_3_Damage\"}, "
                     "{\"Alias\":\"Gear_AdditiveFixedDamage_1_MK2_Damage\"}, "
                     "{\"Alias\":\"Gear_AdditiveFixedDamage_2_MK2_Damage\"}, "
                     "{\"Alias\":\"Gear_AdditiveFixedDamage_3_MK2_Damage\"}]"},
      {target_effects, "[{\"Alias\":\"SkillDamage_Eve\"}]"},
      {hit_effects, "[{\"Alias\":\"HitStun\", \"Time\":0.5}]"},
      {critical_self, "[{\"Alias\":\"BetaGauge\", \"CalculationValue\":4}]"}}},
    // The missile of EVE's drone gun and its hit (ProjectileTable, SkillResultTable).
    {"P_Eve_Gun_ShootMissile1_Projectile1", {{on_hit, "P_Eve_Gun_ShootMissile1_Projectile1_Hit1"}}},
    {"P_Eve_Gun_ShootMissile1_Projectile1_Hit1", {
      {self_effects,
       "[{\"Alias\":\"P_Protector_Shoot3_2_ForTest\"}, {\"Alias\":\"P_Protector_Shoot3_MK2_2_ForTest\"}]"},
      {target_effects, "[{\"Alias\":\"Check_Dialogue\"}, {\"Alias\":\"SkillDamage_EveRange\"}, "
                       "{\"Alias\":\"M_Common_HitProjectileCheck\"}]"},
      {hit_effects, "[{\"Alias\":\"HitStun\", \"Time\":0.2}]"},
      {weak_self, "[{\"Alias\":\"P_Protector_Shoot3_2\"}, {\"Alias\":\"P_Protector_Shoot3_MK2_2\"}]"}}},
    // CharacterTable.
    {"Item_HealGrenade", {{default_effects, "Item_Heal_Grenade_Setup|Off_Hud|Item_Check|DisableRuleMoveBlockArea"}}},
};

// The patches that say what the template holds already. Each of these fields is Lua's to write
// (progress/skill_nodes.lua), so the header gives its value before any step.
const std::set<std::pair<std::string, uint16_t>> kLive = {
    {"SBOClass_FieldTarget", far},  {"SBOClass_SlowArea", far},         {"SBOClass_FieldHeal", value},
    {"SBOClass_BreakerStun", life}, {"SBOClass_BreakerStunElite", life}, {"SBOClass_SentryTwo", life},
    {"SBOClass_SentryTwo", loop},   {"SBOClass_Revive", loop},         {"SBOClass_ReviveNow", value},
    {"SBOClass_PlateStun", life},   {"SBOClass_PlateStunElite", life}, {"SBOClass_DropStun", life},
    {"SBOClass_DropStunElite", life}, {"SBOClass_CounterBalance", value}, {"SBOClass_CounterStrike", value},
    {"SBOClass_SurgeSpeed", life},       {"SBOClass_BlinkFilter", far},
    {"SBOClass_BlinkLock", far},        {"SBOClass_BlinkNext", far}};

std::map<std::string, Fields> build() {
  std::map<std::string, Fields> rows;
  for (size_t i = 0; i < kClassesRows; ++i) {
    const Row &r = kClassesRecipe[i];
    // An earlier row of the batch, or a shipped row read above: at() throws on any other.
    const std::string twin = std::string("SkillResultTable ") + r.donor; // A step has the same name.
    Fields fields = rows.count(r.donor)                                  ? rows.at(r.donor)
                    : r.table == Table::result && kShipped.count(twin) ? kShipped.at(twin)
                                                                         : kShipped.at(r.donor);
    for (size_t p = r.first; p < size_t(r.first) + r.count; ++p) {
      const Patch &patch = kClassesPatches[p];
      const std::string text = patch.text ? patch.text : "";
      const bool none = patch.kind == Kind::name && text == "None";
      Value now(patch.f);
      now.s = none ? "" : text;
      // Any other patch that says what the row holds already is a mistake or a template read wrong.
      const bool same = now.f == fields[patch.at].f && now.s == fields[patch.at].s;
      assert(same == (kLive.count({r.name, patch.at}) == 1));
      fields[patch.at] = now;
    }
    // The mending field's actor has the name of the effect that makes it, in a table of its own.
    assert(rows.emplace(r.table == Table::character ? std::string("CharacterTable ") + r.name : r.name, fields).second);
  }
  return rows;
}

float num(const Fields &f, Field at) {
  const auto i = f.find(at);
  return i == f.end() ? 0 : i->second.f;
}
std::string text(const Fields &f, Field at) {
  const auto i = f.find(at);
  return i == f.end() ? "" : i->second.s;
}
std::set<std::string> list(const std::string &names) {
  std::set<std::string> out;
  for (size_t at = 0; at < names.size();) {
    const size_t end = std::min(names.find('|', at), names.size());
    out.insert(names.substr(at, end - at)), at = end + 1;
  }
  return out;
}
// Whether a stat that reads now ends a row: 0x141bd18e0 at GreaterOrEqual.
bool ends(const std::string &condition, float now) {
  const std::string key = "\"checkActorStatValue\":";
  assert(condition.find("\"checkActorStatCompare\":\"GreaterOrEqual\"") != std::string::npos);
  return now >= std::stof(condition.substr(condition.find(key) + key.size()));
}
bool near(float a, float b) { return std::fabs(a - b) < 1e-5f; }

} // namespace

int main() {
  const auto rows = build();
  const auto row = [&](const std::string &name) -> const Fields & { return rows.at("SBOClass_" + name); };

  // IDs and names: 11 filters, then the 80 effects of the skills and the node steps in ID order, then the Burst skills'
  // 11 rows, then the only CharacterTable row, then Field dressing's two effects, then Long Shot's drone shot, then the
  // passives' 17 effects, then the rows of the starter classes' skills. Every one unique and every patch of one row.
  assert(kClassesRows == 250 && !std::strcmp(kClasses.word, "classes"));
  const struct {
    Table table;
    const char *name;
    uint32_t id;
  } rest[] = {{Table::effect, "VitalHeal", 9101195},  {Table::result, "VitalHit", 9102201},
               {Table::step, "BurstCast", 9102101},    {Table::step, "BurstFinish", 9102102},
               {Table::step, "VitalCast", 9102103},    {Table::step, "VitalBlow", 9102104},
               {Table::skill, "Burst1", 9102001},      {Table::skill, "Burst2", 9102002},
               {Table::skill, "Burst3", 9102003},      {Table::skill, "Burst4", 9102004},
               {Table::skill, "VitalStrike", 9102005}, {Table::character, "Field", 9102301},
               {Table::effect, "Dressing", 9101234},   {Table::effect, "DressingHeal", 9101235},
               {Table::effect, "DroneShot", 9101236},  {Table::effect, "DroneShotLock", 9101237},
               {Table::result, "DroneShotHit", 9102202}, {Table::projectile, "DroneMissile", 9102401},
               {Table::effect, "OnKill", 9101300},     {Table::effect, "Killed", 9101301},
               {Table::effect, "OnHit", 9101302},      {Table::effect, "Struck", 9101303},
               {Table::effect, "OnHurt", 9101304},     {Table::effect, "Hurt", 9101305},
               {Table::effect, "GiveHeal", 9101306},   {Table::effect, "GiveShield", 9101307},
               {Table::effect, "GiveBurst", 9101308},  {Table::effect, "GiveBeta", 9101309},
               {Table::effect, "Guard", 9101310},      {Table::effect, "Power", 9101311},
               {Table::effect, "PowerGun", 9101312},   {Table::effect, "Speed", 9101313},
               {Table::effect, "EliteTag", 9101314},   {Table::effect, "KillTag", 9101319},
               {Table::effect, "KilledElite", 9101315},
               {Table::effect, "PassiveEnd", 9101316}, {Table::effect, "Lifeline", 9101320},
               {Table::effect, "LifelineRest", 9101321}, {Table::step, "PulseCast", 9102110},
               {Table::effect, "Purge", 9101324},      {Table::effect, "PurgeHeal", 9101325},
               {Table::effect, "PurgeGuard", 9101326}, {Table::step, "PurgeCast", 9102111},
               {Table::effect, "PurgePrice", 9101327}, {Table::effect, "Revive", 9101328},
               {Table::effect, "ReviveHeal", 9101329}, {Table::effect, "ReviveNow", 9101330},
               {Table::effect, "ReviveCover", 9101331}, {Table::step, "ReviveCast", 9102112},
               {Table::effect, "HealUp", 9101323},     {Table::effect, "Cleanse", 9101322},
               {Table::effect, "PotionBack", 9101332}, {Table::effect, "SmallBack", 9101333},
               {Table::effect, "TumblerBack", 9101334},
               {Table::step, "ShieldBoostCast", 9102120},
               {Table::step, "BraceCast", 9102121},    {Table::effect, "BraceSteady", 9101389},
               {Table::filter, "DareFilter", 9101925}, {Table::effect, "Dare", 9101380},
               {Table::effect, "DareGuard", 9101381},  {Table::effect, "DareFill", 9101382},
               {Table::effect, "DareMark", 9101383},   {Table::step, "DareCast", 9102122},
               {Table::step, "DareBlow", 9102123},     {Table::result, "DareHit", 9102220},
               {Table::skill, "Challenge", 9102020},
               {Table::filter, "SlamFilter", 9101926}, {Table::effect, "Slam1", 9101384},
               {Table::effect, "Slam2", 9101385},      {Table::effect, "Slam3", 9101386},
               {Table::effect, "Slam4", 9101387},      {Table::effect, "SlamBalance", 9101388},
               {Table::step, "SlamCast", 9102124},     {Table::step, "SlamBlow", 9102125},
               {Table::result, "SlamHit", 9102221},    {Table::skill, "GuardSlam", 9102021},
               {Table::effect, "Riposte", 9101390},    {Table::effect, "RiposteEnd", 9101391},
               {Table::effect, "PlateBlast", 9101392}, {Table::effect, "PlateStunArea", 9101393},
               {Table::effect, "PlateStun", 9101394},  {Table::effect, "PlateStunElite", 9101395},
               {Table::effect, "PlateBoss", 9101396},  {Table::effect, "BossSway", 9101318},
               {Table::effect, "ShockStun", 9101440},  {Table::effect, "ShockStunElite", 9101441},
               {Table::effect, "CataclysmSway", 9101442}, {Table::effect, "Cataclysm", 9101443},
               {Table::step, "ShockwaveCast", 9102150}, {Table::effect, "RicochetStorm", 9101444},
               {Table::effect, "RicochetAgain", 9101445}, {Table::effect, "RicochetAgainHeal", 9101446},
               {Table::step, "RicochetCast", 9102151},
               {Table::filter, "DropNear", 9101931},   {Table::filter, "DropLock", 9101932},
               {Table::filter, "DropArea", 9101933},   {Table::effect, "DropBreak", 9101447},
               {Table::effect, "DropBreakBoss", 9101448}, {Table::effect, "DropStun", 9101449},
               {Table::effect, "DropStunElite", 9101450}, {Table::effect, "DropStunning", 9101451},
               {Table::effect, "MeteorHit", 9101452},  {Table::effect, "DropMeteor", 9101453},
               {Table::effect, "DropGlow", 9101466},   {Table::step, "DropRise", 9102153},
               {Table::step, "DropDive", 9102154},     {Table::step, "DropBlow", 9102155},
               {Table::result, "DropHit", 9102250},    {Table::skill, "DropStrike", 9102050},
               {Table::effect, "FrenzyStack", 9101454}, {Table::effect, "FrenzyHeal", 9101455},
               {Table::effect, "FrenzyHit", 9101456},  {Table::effect, "FrenzyEnd", 9101457},
               {Table::effect, "Frenzy", 9101458},     {Table::effect, "FrenzyMore", 9101459},
               {Table::step, "FrenzyCast", 9102152},   {Table::step, "FrenzyRise", 9102156},
               {Table::effect, "ExecutionerMark", 9101460}, {Table::effect, "Executioner", 9101461},
               {Table::effect, "MomentumSpent", 9101462}, {Table::effect, "Momentum", 9101463},
               {Table::effect, "MomentumNext", 9101464}, {Table::effect, "MomentumTwo", 9101465},
               {Table::effect, "AfterStrike", 9101508}, {Table::effect, "CounterBalance", 9101511},
               {Table::effect, "CounterStrike", 9101512}, {Table::result, "ParryResult", 9102240},
               {Table::result, "DodgeResult", 9102241}, {Table::step, "CounterCast", 9102160},
               {Table::effect, "SurgeSpeed", 9101513}, {Table::step, "SurgeCast", 9102161},
               {Table::filter, "BlinkFilter", 9101940}, {Table::filter, "BlinkLock", 9101941},
               {Table::filter, "BlinkNext", 9101942},  {Table::filter, "BlinkLone", 9101943},
               {Table::effect, "BlinkMark", 9101509},  {Table::effect, "BlinkCrit", 9101510},
               {Table::step, "BlinkCast", 9102163},    {Table::step, "BlinkVanish", 9102164},
               {Table::step, "BlinkBehind", 9102165},  {Table::step, "BlinkHit", 9102166},
               {Table::step, "BlinkNext2", 9102167},   {Table::step, "BlinkHit2", 9102168},
               {Table::step, "BlinkNext3", 9102169},   {Table::step, "BlinkHit3", 9102170},
               {Table::step, "BlinkLone2", 9102171},   {Table::step, "BlinkLoneHit2", 9102172},
               {Table::step, "BlinkLoneHit3", 9102173}, {Table::result, "BlinkResult", 9102242},
               {Table::skill, "BlinkStrike", 9102040},
               {Table::effect, "Afterimage", 9101500}, {Table::effect, "AfterStop", 9101501},
               {Table::effect, "AfterTwo", 9101502},   {Table::effect, "AfterClock", 9101503},
               {Table::effect, "AfterEnd", 9101504},   {Table::effect, "AfterStun", 9101505},
               {Table::effect, "AfterStunElite", 9101506}, {Table::effect, "AfterShield", 9101507},
               {Table::step, "AfterCast", 9102162}};
  constexpr size_t kTools = 91; // The rows before them.
  assert(sizeof rest / sizeof rest[0] == kClassesRows - kTools);
  size_t filters = 0, patches = 0;
  std::set<uint32_t> ids;
  uint32_t last = 9101000;
  for (size_t i = 0; i < kClassesRows; ++i) {
    const Row &r = kClassesRecipe[i];
    assert(!std::strncmp(r.name, "SBOClass_", 9) && ids.insert(r.id).second && r.count > 0);
    assert(r.first == patches);
    patches += r.count;
    if (i >= kTools) {
      const auto &b = rest[i - kTools];
      assert(r.table == b.table && r.name == std::string("SBOClass_") + b.name && r.id == b.id);
      continue;
    }
    if (r.table == Table::filter) {
      assert(filters++ == i && r.id == (filters <= 5 ? 9101900 : 9101905) + filters);
      continue;
    }
    const size_t step = i - (kTools - 33); // The node steps' effects: 9101201 to 9101233, none left out.
    assert(r.table == Table::effect && r.id > last && (i < kTools - 33 ? r.id <= 9101143 : r.id == 9101201 + step));
    last = r.id;
  }
  assert(filters == 11 && patches == sizeof kClassesPatches / sizeof kClassesPatches[0]);

  // The rows a row may start and the filters it may name: ours, or these shipped ones.
  const std::set<std::string> effects_ok = {"HitStun", "Item_GrenadeAreaEffect_BlockSkill_ForKnockBack",
                                            "Item_P_GrenadeAreaKnockBack"},
                              filters_ok = {"Self"};
  // Those that wait, those that end early, EVE's damage reduction by Flag (the rows of one Flag never run together).
  const std::map<std::string, float> waits = {{"MomentumSpent", 0.1f}, {"MomentumNext", 0.1f},
      {"ShieldFill", 0.1f}, {"LongShot", 1}, {"LongShotLock", 1}, {"DroneShot", 1}, {"DroneShotLock", 1},
      {"AfterGlow", 5},
      {"PulseShield", 0.1f}, {"StrikeShield", 0.1f}, {"FieldShield", 0.1f}, {"BraceShield", 0.1f},
      {"BarrierShield", 0.1f}, {"BatteryShield", 0.1f}, {"SurgeShield", 0.1f}, {"BreakerShield", 0.1f},
      {"Slam1", 0.1f}, {"Slam2", 0.1f}, {"Slam3", 0.1f}, {"Slam4", 0.1f},
      {"ScanNext", 0.1f}, {"StasisNextA", 0.1f}, {"StasisNextB", 0.1f}, {"StasisNextC", 0.1f},
      {"ShockAgain", 2}, {"ShieldAgain", 8}, {"RiposteEnd", 0.1f}, {"RicochetAgain", 0.2f},
      {"AfterStop", 0.02f}, {"AfterEnd", 0.02f}};
  const std::set<std::string> early = {"SecondWind", "Mark", "DareMark", "ExecutionerMark", "Barrier"};
  // What a few of the node steps' rows keep of their template's job: the field's actor sets up, heals and dies, the
  // stun ends an enemy's skill.
  const std::map<std::string, std::string> chains = {{"FieldSetup", "SBOClass_FieldArea"},
                                                     {"FieldArea", "Item_Heal_Grenade_Suicide"},
                                                     {"Frenzy", "SBOClass_FrenzyEnd"},
                                                     {"FrenzyMore", "SBOClass_FrenzyEnd"},
                                                     {"AfterStop", "SBOClass_AfterTwo"},
                                                     {"AfterClock", "SBOClass_AfterEnd"}},
      dispels = {{"BreakerStun", "BlockIntgerForAction"}, {"BreakerStunElite", "BlockIntgerForAction"},
                 {"PassiveEnd", "SBOClass_Passive|SBOClass_Guard|SBOClass_Power|SBOClass_PowerGun|SBOClass_Speed|"
                                "SBOClass_HealUp"},
                 {"Purge", "SBOClass_HarmEnergy|SBOClass_HarmShield|SBOClass_HarmBroken|SBOClass_HarmHunch|"
                           "SBOClass_HarmStun"},
                 {"Cleanse", "SBOClass_HarmEnergy|SBOClass_HarmShield|SBOClass_HarmBroken|SBOClass_HarmHunch|"
                             "SBOClass_HarmStun"},
                 {"RiposteEnd", "SBOClass_Riposte"}, {"PlateStun", "BlockIntgerForAction"},
                 {"PlateStunElite", "BlockIntgerForAction"}, {"ShockStun", "BlockIntgerForAction"},
                 {"ShockStunElite", "BlockIntgerForAction"}, {"DropStun", "BlockIntgerForAction"},
                 {"DropStunElite", "BlockIntgerForAction"}, {"FrenzyEnd", "SBOClass_FrenzyStack"},
                 {"MomentumSpent", "SBOClass_Momentum"}, {"MomentumNext", "SBOClass_MomentumTwo"},
                 {"MomentumTwo", "SBOClass_Momentum"}, {"AfterStop", "SBOClass_Afterimage"},
                 {"AfterEnd", "SBOClass_AfterTwo"}, {"AfterStun", "BlockIntgerForAction"},
                 {"AfterStunElite", "BlockIntgerForAction"}},
      flags = {{"FieldCover", "SBOClass_FieldCover"}, {"Field", "Summon"}, {"SecondWind", "SBOClass_Passive"},
               {"OnKill", "SBOClass_Passive"}, {"OnHit", "SBOClass_Passive"}, {"OnHurt", "SBOClass_Passive"},
               {"Guard", "SBOClass_Guard"}, {"Power", "SBOClass_Power"}, {"PowerGun", "SBOClass_PowerGun"},
               {"Speed", "SBOClass_Speed"}, {"Lifeline", "SBOClass_Lifeline"}, {"Purge", "SBOClass_Purge"},
               {"PurgeGuard", "SBOClass_PurgeGuard"}, {"BraceSteady", "SBOClass_BraceSteady"},
               {"ReviveCover", "SBOClass_ReviveCover"},
               {"Dare", "SBOClass_Dare"}, {"DareGuard", "SBOClass_DareGuard"}, {"DareMark", "SBOClass_Marked"},
               {"HealUp", "SBOClass_HealUp"}, {"Riposte", "SBOClass_Riposte"},
               {"FrenzyStack", "SBOClass_FrenzyStack"}, {"Frenzy", "SBOClass_Frenzy"},
               {"FrenzyMore", "SBOClass_Frenzy"}, {"ExecutionerMark", "SBOClass_Marked"},
               {"Executioner", "SBOClass_Passive"}, {"Momentum", "SBOClass_Momentum"},
               {"MomentumTwo", "SBOClass_MomentumTwo"}, {"Afterimage", "SBOClass_Afterimage"},
               {"AfterTwo", "SBOClass_AfterTwo"}},
      shows = {{"FieldSetup", "Item/P_Item_Heal_Setup"}, {"FieldArea", "Item/P_Item_Heal_Idle"},
               {"FieldHeal", "Item/P_Item_Heal_Effect"}, {"PurgeHeal", "Item/P_Item_Heal_Effect"},
               {"ReviveHeal", "Item/P_Item_Heal_Effect"}, {"ReviveNow", "Item/P_Item_Heal_Effect"},
               {"AfterStrike", "Hit/Result_Hit_Stand_Sword_StrongAttack_NoAnim"},
               {"CounterStrike", "Hit/Result_Hit_Stand_Sword_StrongAttack_NoAnim"},
               {"AfterStun", "Condition/Result_State_Stun"}, {"AfterStunElite", "Condition/Result_State_Stun"}};
  const std::map<std::string, float> actions = {{"Field", 8}, {"BreakerStun", 1}, {"BreakerStunElite", 1},
                                                {"PotionBack", 22}, {"SmallBack", 22}, {"TumblerBack", 22},
                                                {"PlateStun", 1}, {"PlateStunElite", 1},
                                                {"ShockStun", 1}, {"ShockStunElite", 1},
                                                {"DropStun", 1}, {"DropStunElite", 1},
                                                {"AfterStun", 1}, {"AfterStunElite", 1}};
  // The passives' rows that stay on EVE without an end (LifeType Infinite), all others end by themselves.
  const std::set<std::string> stays = {"SecondWind", "OnKill", "OnHit",    "OnHurt",
                                       "Guard",      "Power",  "PowerGun", "Speed",
                                       "HealUp",     "Executioner"};
  std::set<std::string> stay_flags;
  std::map<std::string, float> reduce;
  for (size_t i = filters; i < kClassesRows; ++i) {
    if (kClassesRecipe[i].table != Table::effect)
      continue;
    const std::string name = kClassesRecipe[i].name;
    const Fields &f = rows.at(name);
    for (const Field at : {children, loop_children, hit_chain, target_chain})
      for (const std::string &child : list(text(f, at)))
        assert(effects_ok.count(child) || (rows.count(child) && rows.at(child).count(many) == 0));
    for (const Field at : {filter, loop_filter})
      if (const std::string named = text(f, at); !named.empty())
        assert(filters_ok.count(named) || rows.at(named).count(many) == 1);
    const std::string bare = name.substr(9);
    const auto kept = [&bare](const std::map<std::string, std::string> &of) {
      const auto k = of.find(bare);
      return k == of.end() ? std::string() : k->second;
    };
    // Nothing else left of a template's own job.
    assert(text(f, chain) == kept(chains) && text(f, dispel) == kept(dispels) && text(f, upgrade).empty() &&
           text(f, upgrade_value).empty() && num(f, upgrade_type) == 0 && text(f, dead_type).empty());
    assert(num(f, keep_show) == (kept(shows) == "Item/P_Item_Heal_Effect") && num(f, save) == 0);
    const std::string own = text(f, flag), effect = text(f, show);
    if (flags.count(bare))
      assert(own == kept(flags));
    else
      assert(own.empty() || own == "SBOClass_Brace" || own == "SBOClass_Cover" || own == "SBOClass_Stasis" ||
             own == "SBOClass_SurgeSpeed");
    if (shows.count(bare))
      assert(effect == kept(shows));
    else
      assert(effect.empty() || effect == "Item/P_Item_Potion_Common" || effect.rfind("CH_P_EVE_01/Skill/", 0) == 0);
    const auto wait = waits.find(bare);
    assert(near(num(f, delay), wait == waits.end() ? 0 : wait->second));
    assert(text(f, end1).empty() == (early.count(bare) == 0));
    // A row that starts others by a trigger names the trigger.
    assert((text(f, hit_chain) + text(f, target_chain)).empty() || num(f, chain_type) > 0);
    // Each ends by itself, on an independent time, or it is one of the passives' that PassiveEnd ends by its flag. No
    // row slows the whole world (action 2, TimeScale).
    if (stays.count(bare))
      assert(num(f, life_type) == 3 && num(f, life) == 0 && !own.empty()), stay_flags.insert(own);
    else if (bare == "BlinkCrit") // It ends with the skill (LifeType SkillDependent).
      assert(num(f, life_type) == 0 && num(f, life) == 0);
    else
      assert(num(f, life_type) == 2 && num(f, life) >= 0 && num(f, life) <= 120);
    if (const auto action = actions.find(bare); action != actions.end())
      assert(num(f, action1) == action->second && num(f, at_place) == 0);
    else
      assert(num(f, action1) == 0 || (num(f, action1) == 11 && num(f, at_place) == 1));
    // A stat changed for a time comes back. HP, shield, balance, Beta and Burst are spent or gained, never restored.
    const float s = num(f, stat_type);
    const bool spent = s == 1 || s == 7 || s == 12 || s == 14 || s == 18;
    assert((s == 0 && num(f, value) == 0) || num(f, restore) == !spent);
    if (s == 71 && num(f, value) > 0)
      reduce[own] = std::max(reduce[own], num(f, value) / 100);
  }
  // Only Brace, Purge and Challenge cut the damage EVE takes before any step. tests/lua/.../progress/steps_test.lua has
  // the highest sum.
  assert(reduce.size() == 3 && near(reduce["SBOClass_Brace"], 0.35f) && near(reduce["SBOClass_Purge"], 0.25f) &&
         near(reduce["SBOClass_DareGuard"], 0.1f));
  // The barrier: above 1 with her own rows a shot would heal her. It stays under that with the best gears and
  // exospines (Gear_RangeAttackDamageReductionRate_3_MK2, Gear_MeleeRangeDamageReductionRate_3_MK2_Range,
  // P_Protector_Survive1_MK2_2, P_Protector_Recovery2_MK2_Effect_RangeDmgReduce). With the three
  // StoryEffect_ReduceRangeDamage rows too it ends.
  const float barrier = num(row("Barrier"), value), hers = 0.21f + 0.12f + 0.15f + 0.17f;
  const std::string full = text(row("Barrier"), end1);
  assert(num(row("Barrier"), stat_type) == 56 && near(barrier, 0.3f) && num(row("Barrier"), life) == 10);
  assert(full.find("\"checkActorStat\":\"ActorStatType_RangeAttackDamageReductionRate\"") != std::string::npos);
  assert(hers + barrier < 1 && !ends(full, hers + barrier) && ends(full, hers + 3 * 0.1f + barrier) && ends(full, 1));
  assert(num(row("Brace"), life) == 8 && near(num(row("Counter"), value), 0.1f) && num(row("Surge"), stat_type) == 28);
  // The mark raises the damage the enemy takes, on the enemy alone.
  assert(num(row("Mark"), stat_type) == 71 && num(row("Mark"), value) == -26 && text(row("Mark"), filter) == "Self");
  // It ends at once on an enemy that shipped rows hold at 90 % or more (FinalHPDamageReduceRate090_*, 100_*,
  // M_Common_PhaseChangeReady) and stays on one at 70 % (M_Maelstrom) or less. One threshold for the mark before any
  // step and with all of them (progress/skill_nodes.lua: 26 to 45 %).
  const std::string mark = text(row("Mark"), end1);
  assert(mark.find("\"checkActorStat\":\"ActorStatType_FinalHPDamageReduceRate\"") != std::string::npos);
  for (const float taken : {num(row("Mark"), value), -45.0f})
    for (const float shipped : {90.0f, 99.0f, 100.0f, 70.0f, 30.0f, 0.0f})
      assert(ends(mark, (shipped + taken) / 100) == (shipped >= 90));

  // The second wind: EVE's HP stops at 5 %, at 6 % or less it ends in its heal. That heal stays 0.5 s, long enough for
  // the reader of passives/ to see it.
  const std::string wind = text(row("SecondWind"), end1);
  assert(num(row("SecondWind"), value) == 5 && near(num(row("SecondWindHeal"), life), 0.5f));
  assert(wind.find("\"checkActorStatValue\":6,") != std::string::npos &&
         wind.find("\"chainEffectAlias\":\"SBOClass_SecondWindHeal\"") != std::string::npos &&
         wind.find("\"execChainEffect\":true") != std::string::npos);
  assert(num(row("SecondWindHeal"), value) == 45 && num(row("SecondWindHeal"), calc) == 12);

  // Heal Pulse's last step: for 5 s EVE cannot go down, ActorState1 Immortal. It starts the rest that refuses it, so it
  // comes once in 60 s: the rest changes nothing and a second one is refused while it runs.
  const Fields &lifeline = row("Lifeline"), &rest_of_it = row("LifelineRest");
  assert(num(lifeline, state1) == 27 && num(lifeline, life) == 5 && num(lifeline, stat_type) == 0 &&
         text(lifeline, filter) == "Self" && text(lifeline, children) == "SBOClass_LifelineRest" &&
         text(lifeline, check_none) == "SBOClass_LifelineRest");
  assert(num(rest_of_it, life) == 60 && num(rest_of_it, overlap) == 2 && num(rest_of_it, stat_type) == 0 &&
         num(rest_of_it, state1) == 0 && text(rest_of_it, filter) == "Self" && text(rest_of_it, children).empty() &&
         text(rest_of_it, flag).empty() && text(rest_of_it, show).empty());

  // Purge: a second one replaces the first. Its guard makes EVE's hit defence 4, where an enemy's hit has 3 at most,
  // and refuses the effects that throw her. Lua gives both their seconds. The guard has none before its node.
  const Fields &purge = row("Purge"), &guard = row("PurgeGuard"), &purge_heal = row("PurgeHeal");
  assert(num(purge, stat_type) == 71 && num(purge, value) == 25 && num(purge, life) == 6 && num(purge, overlap) == 1 &&
         text(purge, filter) == "Self" && text(purge, show).empty());
  assert(num(guard, stat_type) == 37 && num(guard, calc) == 0 && num(guard, value) == 3 && num(guard, life) == 0 &&
         num(guard, overlap) == 1 && text(guard, filter) == "Self" &&
         list(text(guard, immune)).count("KnockDown") == 1 && list(text(guard, immune)).count("Airborne") == 1);
  // The steady stand of Brace's mastery: the same guard for Brace's time, with a flag of its own, so it runs beside
  // Purge's. No knock-down, throw or stun starts on her. LinkDown is not refused: a boss's grab goes its way.
  const Fields &steady = row("BraceSteady");
  assert(num(steady, stat_type) == 37 && num(steady, calc) == 0 && num(steady, value) == 3 &&
         num(steady, life) == num(row("Brace"), life) && num(steady, overlap) == 1 && text(steady, filter) == "Self" &&
         text(steady, show).empty());
  assert((list(text(steady, immune)) == std::set<std::string>{"Airborne", "Down", "Groggy", "KnockBack", "KnockDown",
                                                              "WallHit", "Stun", "HitAir"}));
  // What a Purge that cost nothing takes afterwards: 400 of the Burst gauge, once.
  const Fields &price = row("PurgePrice");
  assert(num(price, stat_type) == 18 && num(price, calc) == 0 && num(price, value) == -400 && !num(price, restore) &&
         near(num(price, life), 0.1f) && num(price, life_type) == 2 && text(price, filter) == "Self");
  assert(num(purge_heal, stat_type) == 1 && num(purge_heal, calc) == 12 && num(purge_heal, value) == 0 &&
         text(purge_heal, filter) == "Self");

  // Stasis runs on the clock it slows: its life is the wanted time times the speed left. A normal, an elite and a boss
  // each have their row, three rows a tier band, and none reaches an enemy during its phase change.
  const struct {
    const char *name, *rank;
    float seconds;
  } stasis[] = {
      {"StasisA1", "Animal|Normal1|Normal2|Normal3", 4}, {"StasisA2", "Elite", 2.5f}, {"StasisA3", "Boss", 1.5f},
      {"StasisB1", "Animal|Normal1|Normal2|Normal3", 3}, {"StasisB2", "Elite", 1.9f}, {"StasisB3", "Boss", 1.1f},
      {"StasisC1", "Animal|Normal1|Normal2|Normal3", 2}, {"StasisC2", "Elite", 1.3f}, {"StasisC3", "Boss", 0.8f}};
  for (const auto &s : stasis) {
    const Fields &f = row(s.name);
    assert(num(f, stat_type) == 104 && num(f, calc) == 0 && near(1 + num(f, value), 0.1f));
    assert(near(num(f, life), s.seconds * 0.1f) && text(f, ranks) == s.rank);
    assert(num(f, state1) == 36); // DisableTimeScale: a slow field on the same enemy would stretch the life.
    assert(text(f, check_none) == "M_Common_PhaseChangeReady" && text(f, flag) == "SBOClass_Stasis");
    const std::string parent = std::string("Stasis") + s.name[6];
    assert(list(text(row(parent), children)).count(std::string("SBOClass_") + s.name) == 1);
    assert(list(text(row(parent), children)).count("SBOClass_Picked") == 1); // The second cast takes another enemy.
    assert(list(text(row(parent), children)).size() == 4 && text(row(parent), filter) == "SBOClass_One1500");
  }
  // The shield breaker: one row of the two for each rank.
  assert(text(row("BreakerHit"), ranks) == "Animal|Normal1|Normal2|Normal3|Elite" &&
         text(row("BreakerBoss"), ranks) == "Boss" && num(row("BreakerHit"), value) == -35 &&
         num(row("BreakerBoss"), value) == -20);

  // The slow fields: enemies only, at half speed, never EVE's shots, the world's objects or the field's own clock. The
  // barrier's slows by 30 %.
  const struct {
    const char *name;
    float seconds;
    const char *filter = "SBOClass_SlowArea", *slow = "-50";
  } fields[] = {{"SlowA", 8}, {"SlowB", 6}, {"SlowC", 4}, {"BarrierSlow", 10, "SBOClass_Area600", "-30"}};
  for (const auto &s : fields) {
    const std::string area = text(row(s.name), action_value1);
    assert(num(row(s.name), life) == s.seconds && num(row(s.name), ignore_time) == 1);
    assert(area.find(std::string("\"TargetFilterAlias\":\"") + s.filter + "\"") != std::string::npos &&
           area.find(std::string("\"TimeScaleValue\":") + s.slow + ",") != std::string::npos &&
           area.find("\"bApplyProjectile\":false") != std::string::npos &&
           area.find("\"bApplyWorldObject\":false") != std::string::npos);
  }

  // The areas, and the ricochet: one burst in 0.4 s at most, which starts no ricochet itself.
  assert(num(row("Area600"), far) == 600 && num(row("Area600"), many) == 1);
  assert(num(row("One1500"), far) == 1500 && num(row("One1500"), many) == 0);
  assert(num(row("One4000"), far) == 4000 && num(row("One4000"), many) == 0);
  // Each area whose reach the steps change has a filter of its own.
  assert(text(row("Shockwave"), filter) == "SBOClass_ShockFilter" &&
         text(row("ShockAgain"), filter) == "SBOClass_ShockFilter" &&
         text(row("RicochetArea"), filter) == "SBOClass_RicochetFilter" &&
         text(row("Breaker"), filter) == "SBOClass_BreakerFilter");
  assert(text(row("Ricochet"), hit_chain) == "SBOClass_RicochetArea|SBOClass_RicochetHeal" &&
         text(row("Surge"), hit_chain) == "SBOClass_SurgeHeal");
  // The scanner and its second cast say which enemy they took.
  for (const char *name : {"Scan", "ScanLock", "ScanNext"})
    assert(text(row(name), children) == "SBOClass_Mark|SBOClass_Picked");
  assert(num(row("RicochetArea"), overlap) == 2 && near(num(row("RicochetArea"), life), 0.4f) &&
         text(row("RicochetArea"), hit_chain).empty() && text(row("RicochetHit"), hit_chain).empty());
  // The same tool on the enemy EVE is locked on to: TargetType 9 (Target_LockOn, 0x141c73660) and nothing else
  // changed, so it takes what the nearest one's row takes, at the same range.
  const struct {
    const char *nearest, *lock, *filter;
  } locks[] = {{"Scan", "ScanLock", "Lock1500"}, {"LongShot", "LongShotLock", "Lock4000"},
               {"DroneShot", "DroneShotLock", "Lock4000"},
               {"StasisA", "StasisALock", "Lock1500"}, {"StasisB", "StasisBLock", "Lock1500"},
               {"StasisC", "StasisCLock", "Lock1500"}, {"One1500", "Lock1500", nullptr},
               {"One4000", "Lock4000", nullptr}};
  for (const auto &l : locks) {
    Fields same = row(l.nearest);
    if (l.filter) {
      same[filter] = Value((std::string("SBOClass_") + l.filter).c_str());
      if (same.count(shot_filter)) // The drone shot's missile goes to the enemy its filter takes.
        same[shot_filter] = same[filter];
    } else
      same[target] = Value(9);
    const Fields &f = row(l.lock);
    assert(f.size() == same.size());
    for (const auto &[at, v] : same)
      assert(num(f, Field(at)) == v.f && text(f, Field(at)) == v.s);
  }
  // The damage rows: PhysicDamage on the enemy, as a multiple of EVE's attack power.
  const struct {
    const char *name;
    float times;
  } hits[] = {{"SentryHit", 0.5f}, {"RicochetHit", 0.35f}, {"ShockwaveHit", 4.5f}, {"LongShotHit", 7}};
  for (const auto &h : hits)
    assert(num(row(h.name), stat_type) == 1 && num(row(h.name), calc) == 1 && near(num(row(h.name), value), -h.times));
  // Long Shot's drone shot: Long Shot's rows, which put nothing on the target themselves. Each sends the drone missile
  // to the one enemy its filter takes, at Long Shot's range. The missile's hit puts Long Shot's damage on it, with SB's
  // projectile count. The gun's damage and EVE's exospine effects are left out.
  for (const char *name : {"DroneShot", "DroneShotLock"}) {
    Fields same = row(name);
    const std::string missile = text(same, shot);
    assert(missile == "SBOClass_DroneMissile" && text(same, children).empty());
    assert(text(same, shot_filter) == text(same, filter) && num(row(text(same, filter).substr(9)), far) == 4000);
    same.erase(shot), same.erase(shot_filter);
    same[children] = Value("SBOClass_LongShotHit");
    Fields shot_row = row(std::string(name) == "DroneShot" ? "LongShot" : "LongShotLock");
    assert(same.size() == shot_row.size());
    for (const auto &[at, v] : shot_row)
      assert(num(same, Field(at)) == v.f && text(same, Field(at)) == v.s);
  }
  const Fields &drone_hit = row("DroneShotHit");
  assert(text(row("DroneMissile"), on_hit) == "SBOClass_DroneShotHit" && row("DroneMissile").size() == 1);
  assert(text(drone_hit, target_effects) ==
             "[{\"Alias\":\"SBOClass_LongShotHit\"}, {\"Alias\":\"M_Common_HitProjectileCheck\"}]" &&
         text(drone_hit, self_effects).empty() && text(drone_hit, weak_self).empty() &&
         text(drone_hit, hit_effects) == "[{\"Alias\":\"HitStun\", \"Time\":0.2}]");
  // The sentry: 12 s, one hit a second, a hit's filter of one enemy, and its end ends no grenade.
  assert(num(row("Sentry"), life) == 12 && num(row("Sentry"), loop) == 1 && num(row("Sentry"), ignore_time) == 0 &&
         text(row("Sentry"), loop_filter) == "SBOClass_One1500");

  // The node steps' rows (progress/skill_nodes.lua): each is its template with these fields changed and no other. What
  // Lua writes starts at the value before any step: 0 for an effect that a node adds.
  std::string barrier_slow = text(row("SlowA"), action_value1);
  barrier_slow.replace(barrier_slow.find("SBOClass_SlowArea"), 17, "SBOClass_Area600");
  barrier_slow.replace(barrier_slow.find("-50"), 3, "-30");
  const std::string next = std::string(kNoTarget) + "|SBOClass_Picked", field = summon("SBOClass_Field");
  const struct {
    const char *name, *of; // of: a shipped row, or one of ours without SBOClass_.
    Fields changed;
  } steps[] = {
      {"ShockFilter", "Item_P_GrenadeArea_Target", {{far, 600}}},
      {"RicochetFilter", "Item_P_GrenadeArea_Target", {{far, 600}}},
      {"BreakerFilter", "Item_P_GrenadeArea_Target", {{far, 600}}},
      {"FieldTarget", "Item_Heal_GrenadeArea_Target", {{far, 400}}},
      {"SlowArea", "Enemy_3DCircle", {{far, 900}}},
      {"NextTarget", "One1500", {{without, next.c_str()}, {easy_without, next.c_str()}}},
      {"AfterGlow", "HealPulse", {{value, 0}, {delay, 5}}},
      {"Cover", "Brace", {{flag, "SBOClass_Cover"}, {value, 0}, {life, 10}, {overlap, 1}}},
      {"PulseShield", "ShieldFill", {{value, 0}}},
      {"StrikeShield", "ShieldFill", {{value, 0}, {overlap, 2}, {life, 0.4f}}},
      {"Field", "Item_Heal_Grenade", {{action_value1, field.c_str()}}},
      {"FieldSetup", "Item_Heal_Grenade_Setup", {{chain, "SBOClass_FieldArea"}}},
      {"FieldArea", "Item_Heal_Grenade_Area",
       {{loop_filter, "SBOClass_FieldTarget"}, {loop_children, "SBOClass_FieldHeal|SBOClass_FieldCover"}}},
      {"FieldHeal", "Item_Heal_Grenade_Heal", {{value, 2.5f}, {overlap, 2}, {life, 0.4f}}},
      {"FieldCover", "Brace", {{flag, "SBOClass_FieldCover"}, {value, 0}, {overlap, 1}, {life, 0.75f}}},
      {"FieldShield", "ShieldFill", {{value, 0}}},
      {"SentryTwo", "Sentry", {{life, 12}, {loop, 1}}},
      {"ShieldAgain", "ShieldFill", {{value, 0}, {delay, 8}}},
      {"ShieldFlow", "Sentry", {{life, 15}, {loop_filter, "Self"}, {loop_children, "SBOClass_ShieldDrip"}}},
      {"ShieldDrip", "ShieldFill", {{value, 0}, {delay, 0}}},
      {"BraceShield", "ShieldFill", {{value, 0}}},
      {"BraceAttack", "Surge", {{value, 0}, {life, 8}, {show, ""}, {hit_chain, ""}}},
      {"BarrierShield", "ShieldFill", {{value, 0}}},
      {"BarrierSlow", "SlowA", {{life, 10}, {show, ""}, {action_value1, barrier_slow.c_str()}}},
      {"BatteryHeal", "HealPulse", {{value, 0}}},
      {"BatteryShield", "ShieldFill", {{value, 0}}},
      {"ShockAgain", "Shockwave", {{delay, 2}, {children, "SBOClass_ShockAgainHit"}}},
      {"ShockAgainHit", "ShockwaveHit", {{value, 0}}},
      {"RicochetHeal", "SurgeHeal", {{value, 0}}},
      {"ScanNext", "Scan", {{delay, 0.1f}, {filter, "SBOClass_NextTarget"}}},
      {"SurgeShield", "ShieldFill", {{value, 0}}},
      {"StasisBeta", "Battery", {{value, 0}}},
      {"StasisNextA", "StasisA", {{delay, 0.1f}, {filter, "SBOClass_NextTarget"}}},
      {"StasisNextB", "StasisB", {{delay, 0.1f}, {filter, "SBOClass_NextTarget"}}},
      {"StasisNextC", "StasisC", {{delay, 0.1f}, {filter, "SBOClass_NextTarget"}}},
      {"BreakerShield", "ShieldFill", {{value, 0}}},
      {"BreakerStunArea", "Shockwave",
       {{filter, "SBOClass_BreakerFilter"}, {children, "SBOClass_BreakerStun|SBOClass_BreakerStunElite"}}},
      {"BreakerStun", "HitStun", {{ranks, "Animal|Normal1|Normal2|Normal3"}, {life, 0.1f}}},
      {"BreakerStunElite", "HitStun", {{ranks, "Elite"}, {life, 0.1f}}},
      {"SlowHeal", "HealPulse", {{value, 0}}},
      {"Picked", "RicochetArea", {{overlap, 1}, {life, 0.25f}, {filter, "Self"}, {children, ""}}},
  };
  assert(sizeof steps / sizeof steps[0] == 41); // All that only a node starts, but for the CharacterTable row.
  for (const auto &t : steps) {
    Fields want = kShipped.count(t.of) ? kShipped.at(t.of) : row(t.of);
    for (const auto &[at, v] : t.changed)
      want[at] = v;
    const Fields &f = row(t.name);
    assert(f.size() == want.size());
    for (const auto &[at, v] : want)
      assert(num(f, Field(at)) == v.f && text(f, Field(at)) == v.s);
  }
  // The mending field's actor sets our field up and stays hidden from the HUD as the shipped one.
  assert(text(rows.at("CharacterTable SBOClass_Field"), default_effects) ==
         "SBOClass_FieldSetup|Off_Hud|Item_Check|DisableRuleMoveBlockArea");
  // Started by a row and not by Lua, so they run before their node is bought: nothing to see and nothing changed.
  for (const char *name : {"StrikeShield", "FieldCover", "RicochetHeal", "RicochetAgainHeal"})
    assert(num(row(name), value) == 0 && text(row(name), show).empty());
  // A heal for each hit, or from a field that stands in another one, counts once in 0.4 s.
  for (const char *name : {"FieldHeal", "SurgeHeal", "RicochetHeal", "RicochetAgainHeal", "VitalHeal"})
    assert(num(row(name), overlap) == 2 && near(num(row(name), life), 0.4f));
  // A recast replaces what runs: Change (1) ends the row with the same ID or the same Flag (0x141ba7560, None never
  // counts). So the two sentries have no Flag and run side by side. No other row has the cover's.
  for (const char *name : {"Sentry", "SentryTwo", "Barrier", "Cover", "ShieldFlow"})
    assert(num(row(name), overlap) == 1 &&
           text(row(name), flag) == (name == std::string("Cover") ? "SBOClass_Cover" : ""));
  size_t covers = 0;
  for (const auto &[name, f] : rows)
    covers += text(f, flag) == "SBOClass_Cover";
  assert(covers == 1);

  // The passives. What stays on EVE is what PassiveEnd ends: every flag of those rows and no other.
  assert(list(text(row("PassiveEnd"), dispel)) == stay_flags && stay_flags.size() == 6);
  for (const auto &[name, f] : rows)
    assert(stay_flags.count(text(f, flag)) == stays.count(name.substr(9)));
  assert(num(row("PassiveEnd"), overlap) == 1 && near(num(row("PassiveEnd"), life), 0.1f));
  // The triggers: each starts one marker on EVE and changes nothing. EVE's hit also tags the elite or the boss it
  // hits, whose death then puts KilledElite on her: ConditionChainTargetEffectAliasArray reaches the other one.
  const struct {
    const char *name;
    float type;
    const char *self, *target;
  } triggers[] = {{"OnKill", 5, "", "SBOClass_KillTag"},
                  {"OnHit", 1, "SBOClass_Struck", "SBOClass_EliteTag"},
                  {"OnHurt", 2, "SBOClass_Hurt", ""},
                  {"EliteTag", 6, "", "SBOClass_KilledElite"}};
  for (const auto &t : triggers) {
    const Fields &f = row(t.name);
    assert(num(f, chain_type) == t.type && text(f, hit_chain) == t.self && text(f, target_chain) == t.target);
    assert(num(f, stat_type) == 0 && text(f, children).empty() && num(f, overlap) == 2); // Once, never twice.
  }
  assert(text(row("EliteTag"), ranks) == "Elite|Boss" && num(row("EliteTag"), life) == 60);
  // A kill counts by what died: the tag goes on a body with a rank alone, dead as it is, and its death marks EVE. A
  // plate or a barrel that breaks has no rank. Two in one blow each take a tag.
  const Fields &tag = row("KillTag");
  assert(num(tag, chain_type) == 6 && text(tag, hit_chain).empty() && text(tag, target_chain) == "SBOClass_Killed" &&
         text(tag, ranks) == "Animal|Normal1|Normal2|Normal3|Elite|Boss" && num(tag, on_dead) == 1 &&
         num(tag, overlap) == 0 && near(num(tag, life), 0.5f) && num(tag, stat_type) == 0);
  // The markers: nothing but their time. Two kills in one blow are two markers. Hits come closer than the reader
  // reads, so one marker stands for all of 0.4 s.
  const struct {
    const char *name;
    float overlap, life;
  } markers[] = {{"Killed", 0, 0.5f}, {"Struck", 2, 0.4f}, {"Hurt", 2, 0.4f}, {"KilledElite", 0, 0.5f}};
  for (const auto &m : markers) {
    const Fields &f = row(m.name);
    assert(num(f, overlap) == m.overlap && near(num(f, life), m.life) && text(f, filter) == "Self");
    assert(num(f, stat_type) == 0 && num(f, chain_type) == 0 && text(f, ranks).empty() && text(f, flag).empty());
  }
  // What a passive gives at once: rows with no overlap test, Lua writes the amount before it starts one. 1 stands here,
  // so an amount that never came gives next to nothing.
  const struct {
    const char *name;
    float stat, calc;
  } gives[] = {{"GiveHeal", 1, 12}, {"GiveShield", 7, 10}, {"GiveBurst", 18, 0}, {"GiveBeta", 14, 0}};
  for (const auto &g : gives) {
    const Fields &f = row(g.name);
    assert(num(f, stat_type) == g.stat && num(f, Field::calc) == g.calc && num(f, value) == 1 && num(f, overlap) == 0 &&
           num(f, delay) == 0 && text(f, show).empty() && text(f, filter) == "Self");
  }
  // What a passive holds up: 0 until Lua writes the rate, then a new start replaces the row that runs.
  const struct {
    const char *name;
    float stat, calc;
  } holds[] = {{"Guard", 71, 7}, {"Power", 28, 0}, {"PowerGun", 31, 0}, {"Speed", 36, 8}, {"HealUp", 114, 0}};
  for (const auto &h : holds) {
    const Fields &f = row(h.name);
    assert(num(f, stat_type) == h.stat && num(f, Field::calc) == h.calc && num(f, value) == 0 && num(f, overlap) == 1 &&
           num(f, restore) == 1);
  }
  // Field Medic: one potion of the kind she used back into her bag, at once. The items are those that SB's three potion
  // effects belong to (ItemTable). Clearing takes no more than its moment.
  const struct {
    const char *name, *item;
  } backs[] = {{"PotionBack", "HP_Potion"}, {"SmallBack", "HP_Potion_Small"}, {"TumblerBack", "Recovery_HP_Potion"}};
  for (const auto &b : backs)
    assert(text(row(b.name), action_value1) ==
               std::string("{\"ItemAlias\":\"") + b.item + "\", \"RefillTime\":0, \"AddCount\":1}" &&
           near(num(row(b.name), life), 0.1f) && num(row(b.name), overlap) == 0 && text(row(b.name), filter) == "Self" &&
           text(row(b.name), show).empty() && num(row(b.name), stat_type) == 0);
  assert(near(num(row("Cleanse"), life), 0.1f) && num(row("Cleanse"), stat_type) == 0 &&
         text(row("Cleanse"), filter) == "Self" && text(row("Cleanse"), show).empty());

  // The Burst skills. Their steps from the first to the end, shipped ones at the end included.
  const auto step = [&](const std::string &name) -> const Fields & {
    return rows.count(name) ? rows.at(name) : kShipped.at(name);
  };
  const auto chain_of = [&](const char *skill) {
    std::vector<std::string> out;
    for (std::string at = text(row(skill), first_step); !at.empty(); at = text(step(at), next_step)) {
      out.push_back(at);
      assert(out.size() < 10);
    }
    return out;
  };
  for (const char *name : {"Burst1", "Burst2", "Burst3", "Burst4", "VitalStrike", "Challenge", "GuardSlam",
                           "DropStrike", "BlinkStrike"}) {
    const Fields &f = row(name);
    // None of EVE's own: no achievement counts it, she need not have learned it, no upgrade of hers changes it.
    assert(text(f, tags).empty() && text(f, acquire).empty() && text(f, upgrade1).empty() &&
           num(f, upgrade1_type) == 0 && text(f, upgrade1_value).empty());
    // The template's cooldown and cost: Lua writes both before it points a button and no read-back checks them.
    assert(num(f, cool_time) == 1 && num(f, cost) == 600);
  }
  // A slot skill is the cast and its end: no blow, none of the template's three buffs, EVE held for about 1 s.
  for (const char *name : {"Burst1", "Burst2", "Burst3", "Burst4"}) {
    assert((chain_of(name) == std::vector<std::string>{"SBOClass_BurstCast", "SBOClass_BurstFinish"}));
    for (const std::string &at : chain_of(name))
      assert(num(step(at), step_type) == 0 && text(step(at), step_result).empty());
  }
  assert(near(num(row("BurstCast"), duration), 0.7f));
  // The cast of a skill's own, which Lua puts in place of it: the same step with the show of the skill's move. Purge's
  // starts three effects more: SB's quick get-up, what clears it again and Purge.
  const struct {
    const char *name, *show, *more = "";
    float seconds = 0.7f;
    const char *next = "SBOClass_BurstFinish";
  } casts[] = {{"PulseCast", "Test/T_Eve_Sword_Normal_TestBuff"},
               {"PurgeCast", "CH_P_EVE_01/Basic/P_EVE_SWORD_USE_Buff",
                ", {\"Alias\":\"FastGetup\", \"Time\":0.7}, {\"Alias\":\"P_Eve_FastGetup_Dispel\"}, "
                "{\"Alias\":\"SBOClass_Purge\"}"},
               {"ReviveCast", "CH_P_EVE_01/Basic/P_Eve_Sword_Use_HealGrenade"},
               {"ShieldBoostCast", "Test/T_Eve_Sword_Normal_TestBuff"},
               {"BraceCast", "CH_P_EVE_01/Skill/P_Eve_Sword_Normal_Guard1", "", 0.6f},
               {"ShockwaveCast", "CH_P_EVE_01/Skill/P_Eve_Sword_Beta_ChargeSlash1"},
               {"RicochetCast", "CH_P_EVE_01/Skill/P_Eve_Sword_Beta_ChargeSlash1_Charge"},
               {"FrenzyCast", "Test/T_Eve_Sword_Normal_TestBuff", "", 0.7f, "SBOClass_FrenzyRise"},
               {"CounterCast", "CH_P_EVE_01/Skill/P_Eve_Tachy_Skill_ParrySlash1_Parry"},
               {"SurgeCast", "Test/T_Eve_Sword_Normal_TestBuff"}};
  for (const auto &c : casts) {
    assert(std::string(c.show).find("_Burst_") == std::string::npos);
    Fields want = row("BurstCast");
    want[step_show] = c.show;
    want[duration] = Value(c.seconds);
    want[next_step] = c.next;
    std::string start = text(want, start_self);
    assert(!start.empty() && start.back() == ']');
    want[start_self] = start.insert(start.size() - 1, c.more).c_str();
    assert(row(c.name).size() == want.size());
    for (const auto &[at, v] : want)
      assert(num(row(c.name), Field(at)) == v.f && text(row(c.name), Field(at)) == v.s);
  }
  assert(text(row("BurstFinish"), start_self) ==
         "[{\"Alias\":\"UseSkill_Step\", \"Time\":0.3}, {\"Alias\":\"BlockMove_Step\", \"Time\":0.3}, "
         "{\"Alias\":\"BlockSkill_Step\", \"Time\":0.3}]");
  // Vital Strike: one blow of 600 % whose hit heals EVE 15 % of her max HP, once for all the enemies it hits.
  // Its cast looks like none of EVE's Burst skills. It ends as a slot skill does, 0.3 s after the blow.
  assert((chain_of("VitalStrike") ==
          std::vector<std::string>{"SBOClass_VitalCast", "SBOClass_VitalBlow", "SBOClass_BurstFinish"}));
  for (const std::string &at : chain_of("VitalStrike"))
    assert((num(step(at), step_type) == 1) == (at == "SBOClass_VitalBlow") &&
           text(step(at), step_result) == (at == "SBOClass_VitalBlow" ? "SBOClass_VitalHit" : "") &&
           text(step(at), step_show).find("_Burst_") == std::string::npos);
  assert(near(num(row("VitalCast"), duration), 0.9f) &&
         text(row("VitalCast"), step_show) == "CH_P_EVE_01/Skill/P_Eve_Sword_Normal_StrongAttack10" &&
         text(row("VitalCast"), self_move) == "P_Eve_Sword_Normal_StrongAttack10_Move1_RM");
  assert(num(row("VitalStrike"), hurt) == 6 && num(row("VitalStrike"), shield_hurt) == 6);
  assert(text(row("VitalHit"), self_effects) ==
             "[{\"Alias\":\"SBOClass_VitalHeal\"}, {\"Alias\":\"SBOClass_StrikeShield\"}]" &&
         text(row("VitalHit"), target_effects).find("SBOClass_") == std::string::npos &&
         text(row("VitalHit"), hit_effects).find("P_Eve_SkillTree") == std::string::npos);
  // SB starts those rows once for each enemy hit, so each is Unique.
  const std::string hit = text(row("VitalHit"), self_effects), alias = "\"Alias\":\"";
  for (size_t at = hit.find(alias); at != std::string::npos; at = hit.find(alias, at + 1)) {
    const size_t from = at + alias.size();
    assert(num(rows.at(hit.substr(from, hit.find('"', from) - from)), overlap) == 2);
  }
  // Challenge: a cast, a blow that takes every enemy around EVE and the common end. Its hit hurts nobody: it starts our
  // four rows alone, once for each enemy, and nothing by the hit's level.
  assert((chain_of("Challenge") ==
          std::vector<std::string>{"SBOClass_DareCast", "SBOClass_DareBlow", "SBOClass_BurstFinish"}));
  const Fields &dare_cast = row("DareCast"), &dare_blow = row("DareBlow"), &dare_hit = row("DareHit");
  assert(near(num(dare_cast, duration), 0.7f) && text(dare_cast, step_show) == "CH_P_EVE_01/Basic/Eve_Drawing" &&
         text(dare_cast, self_move).empty() && text(dare_cast, start_self) == text(row("BurstCast"), start_self));
  assert(num(dare_blow, step_type) == 1 && text(dare_blow, step_result) == "SBOClass_DareHit" &&
         text(dare_blow, step_filter) == "SBOClass_DareFilter" && text(dare_blow, step_show).empty());
  assert(num(row("DareFilter"), target) == 1 && num(row("DareFilter"), many) == 1 &&
         num(row("DareFilter"), far) == 1200);
  assert(text(dare_hit, self_effects) == "[{\"Alias\":\"SBOClass_DareGuard\"}, {\"Alias\":\"SBOClass_DareFill\"}]" &&
         text(dare_hit, target_effects) == "[{\"Alias\":\"SBOClass_Dare\"}, {\"Alias\":\"SBOClass_DareMark\"}]" &&
         text(dare_hit, hit_effects).empty() && text(dare_hit, weak_self).empty());
  // The dare turns the enemy to EVE and keeps it there. A second one replaces the first, as her guard does.
  const Fields &dare = row("Dare"), &dare_guard = row("DareGuard"), &dare_fill = row("DareFill"),
               &dare_mark = row("DareMark");
  assert(num(dare, aggro) == 1 && num(dare, state1) == 44 && num(dare, stat_type) == 0 && num(dare, overlap) == 1);
  assert(num(dare_guard, stat_type) == 71 && num(dare_guard, value) == 10 && num(dare_guard, overlap) == 1);
  assert(num(dare_fill, stat_type) == 7 && num(dare_fill, value) == 0 && num(dare_fill, overlap) == 0);
  // The scanner's mark with its end. Its own flag lets both run on one enemy. It leaves out the state that lets hits on
  // a weak point deal more.
  assert(num(dare_mark, stat_type) == 71 && num(dare_mark, value) == 0 && text(dare_mark, end1) == mark &&
         text(row("Mark"), flag).empty() && num(dare_mark, state1) == 0 && num(row("Mark"), state1) == 64);
  for (const Fields *f : {&dare, &dare_guard, &dare_mark})
    assert(num(*f, life) == 6 && text(*f, filter) == "Self");
  // Guard Slam: a blow of 600 % on every enemy around EVE. It throws enemies down, bosses never.
  assert((chain_of("GuardSlam") ==
          std::vector<std::string>{"SBOClass_SlamCast", "SBOClass_SlamBlow", "SBOClass_BurstFinish"}));
  const Fields &slam_cast = row("SlamCast"), &slam_blow = row("SlamBlow"), &slam_hit = row("SlamHit");
  assert(near(num(slam_cast, duration), 0.25f) &&
         text(slam_cast, step_show) == "CH_P_EVE_01/Skill/P_Eve_Sword_Normal_StrongAttack1_Lfront" &&
         text(slam_cast, self_move) == "P_Eve_Sword_Normal_StrongAttack1_Move1_RM" &&
         text(slam_cast, start_self) == text(row("VitalCast"), start_self));
  assert(num(slam_blow, step_type) == 1 && text(slam_blow, step_result) == "SBOClass_SlamHit" &&
         text(slam_blow, step_filter) == "SBOClass_SlamFilter");
  assert(num(row("SlamFilter"), target) == 1 && num(row("SlamFilter"), many) == 1 &&
         num(row("SlamFilter"), far) == 500);
  assert(num(row("GuardSlam"), hurt) == 6 && num(row("GuardSlam"), shield_hurt) == 6);
  assert(text(slam_hit, target_effects) ==
         "[{\"Alias\":\"DisableDeadSkill_Lurker\"}, {\"Alias\":\"SkillDamage_Eve\"}, "
         "{\"Alias\":\"SBOClass_SlamBalance\"}]");
  assert(text(slam_hit, hit_effects).find("KnockDown") != std::string::npos &&
         text(slam_hit, hit_effects).find("_Boss") == std::string::npos &&
         text(slam_hit, hit_effects).find("P_Eve_SkillTree") == std::string::npos);
  // The shield for four enemies at most. The hit starts all four rows for each enemy, from the last to the first. Each
  // needs the one before it and is refused while it runs itself. They outlast the 0.15 s of the blow. 60 % in all.
  assert(text(slam_hit, self_effects) == "[{\"Alias\":\"SBOClass_Slam4\"}, {\"Alias\":\"SBOClass_Slam3\"}, "
                                         "{\"Alias\":\"SBOClass_Slam2\"}, {\"Alias\":\"SBOClass_Slam1\"}]");
  float slams = 0;
  for (int k = 1; k <= 4; ++k) {
    const Fields &f = row("Slam" + std::to_string(k));
    assert(text(f, check_effects) == (k == 1 ? "" : "SBOClass_Slam" + std::to_string(k - 1)));
    assert(num(f, stat_type) == 7 && num(f, overlap) == 2 && num(f, life) > 0.15f && text(f, filter) == "Self" &&
           text(f, show).empty());
    slams += num(f, value);
  }
  assert(slams == 60);
  const Fields &balance = row("SlamBalance");
  assert(num(balance, stat_type) == 12 && num(balance, calc) == 0 && num(balance, value) == 0 &&
         num(balance, life) == 10 && text(balance, children).empty() && text(balance, filter) == "Self");
  // Drop Strike: up, down on the enemy, the blow and the common end. The game looks for the enemy within 10 m and
  // starts nothing without one. Every other Burst skill starts with nobody near.
  assert((chain_of("DropStrike") == std::vector<std::string>{"SBOClass_DropRise", "SBOClass_DropDive",
                                                             "SBOClass_DropBlow", "SBOClass_BurstFinish"}));
  const Fields &drop = row("DropStrike"), &drop_blow = row("DropBlow"), &drop_hit = row("DropHit");
  assert(num(drop, check_target) == 1 && text(drop, target_filter) == "SBOClass_DropNear" &&
         text(drop, lock_filter) == "SBOClass_DropLock" && num(drop, hurt) == 8 && num(drop, shield_hurt) == 8);
  for (const char *name : {"VitalStrike", "Challenge", "GuardSlam"})
    assert(num(row(name), check_target) == 0);
  assert(num(row("DropNear"), target) == 1 && num(row("DropNear"), many) == 0 && num(row("DropNear"), far) == 1000);
  assert(num(row("DropLock"), target) == 9 && num(row("DropLock"), many) == 0 && num(row("DropLock"), far) == 1000);
  // The first move of EVE's Burst finisher lifts her, the move of her plunge brings her down. Only the third step hits,
  // on every enemy within 3 m. No step has a Burst skill's show or the one that slows the game (_S_Ex).
  assert(text(row("DropRise"), self_move) == "P_Eve_Sword_Burst_FinishAttack1_1_Move1" &&
         text(row("DropDive"), self_move) == "P_Eve_Sword_Air_GuardBreakAttack1_Move2" &&
         near(num(row("DropRise"), duration), 0.57f) && near(num(row("DropDive"), duration), 0.2f));
  for (const std::string &at : chain_of("DropStrike")) {
    const std::string seen = text(step(at), step_show);
    assert((num(step(at), step_type) == 1) == (at == "SBOClass_DropBlow") &&
           text(step(at), step_result) == (at == "SBOClass_DropBlow" ? "SBOClass_DropHit" : "") &&
           seen.find("_Burst_") == std::string::npos && seen.find("_S_Ex") == std::string::npos);
  }
  assert(text(drop_blow, step_filter) == "SBOClass_DropArea" && num(row("DropArea"), target) == 1 &&
         num(row("DropArea"), many) == 1 && num(row("DropArea"), far) == 300);
  // Its hit gives EVE nothing. It takes a share of the shield before the damage, of a boss's half as much.
  assert(text(drop_hit, self_effects).empty() && text(drop_hit, critical_self).empty() &&
         text(drop_hit, target_effects) == "[{\"Alias\":\"SBOClass_DropBreak\"}, "
                                           "{\"Alias\":\"SBOClass_DropBreakBoss\"}, {\"Alias\":\"SkillDamage_Eve\"}]");
  const Fields &drop_break = row("DropBreak"), &boss_break = row("DropBreakBoss");
  assert(text(drop_break, ranks) == "Animal|Normal1|Normal2|Normal3|Elite" && text(boss_break, ranks) == "Boss" &&
         num(drop_break, value) == -30 && num(boss_break, value) == -15);
  for (const Fields *f : {&drop_break, &boss_break})
    assert(num(*f, stat_type) == 7 && num(*f, calc) == 10);
  // Two rows on EVE from the press on outlast the blow and are over before the next use. While one runs her hit starts
  // the stuns, or what an elite and a boss take on top. No boss is stunned. No stun before its node has a step.
  const Fields &stunning = row("DropStunning"), &meteor = row("DropMeteor"), &extra = row("MeteorHit");
  for (const Fields *f : {&stunning, &meteor})
    assert(num(*f, chain_type) == 1 && num(*f, life) > 0.57f + 0.2f + 0.06f && num(*f, life) < 3 &&
           num(*f, overlap) == 1 && text(*f, hit_chain).empty() && text(*f, filter) == "Self" &&
           num(*f, stat_type) == 0);
  assert(text(stunning, target_chain) == "SBOClass_DropStun|SBOClass_DropStunElite|SBOClass_BossSway" &&
         text(meteor, target_chain) == "SBOClass_MeteorHit");
  assert(text(row("DropStun"), ranks) == "Animal|Normal1|Normal2|Normal3" &&
         text(row("DropStunElite"), ranks) == "Elite" &&
         near(num(row("DropStun"), life), 0.1f) && near(num(row("DropStunElite"), life), 0.1f));
  assert(text(extra, ranks) == "Elite|Boss" && num(extra, value) == 0 &&
         num(extra, calc) == num(row("ShockwaveHit"), calc) && num(extra, stat_type) == 1);
  assert(text(row("DropGlow"), show).empty() && text(row("DropGlow"), children).empty() &&
         num(row("DropGlow"), stat_type) == 0 && num(row("DropGlow"), chain_type) == 0);
  // Frenzy: while it runs a hit of EVE's gives one stack and one heal, once in 0.4 s. A stack raises her attack for
  // 10 s. The eleventh ends the oldest: only a row with Overlap None counts its OverlapCount. The natural end of
  // Frenzy ends them all.
  // The row for a kill is the same without the show and takes its place by the one flag.
  const Fields &frenzy = row("Frenzy"), &frenzy_hit = row("FrenzyHit"), &frenzy_stack = row("FrenzyStack");
  assert(num(frenzy, chain_type) == 1 && text(frenzy, hit_chain) == "SBOClass_FrenzyHit" &&
         text(frenzy, target_chain).empty() && num(frenzy, stat_type) == 36 && num(frenzy, calc) == 8 &&
         num(frenzy, value) == 0 && num(frenzy, life) == 8 && num(frenzy, overlap) == 1 &&
         text(frenzy, filter) == "Self" && text(frenzy, chain) == "SBOClass_FrenzyEnd");
  assert(num(frenzy_hit, overlap) == 2 && near(num(frenzy_hit, life), 0.4f) && num(frenzy_hit, stat_type) == 0 &&
         text(frenzy_hit, children) == "SBOClass_FrenzyStack|SBOClass_FrenzyHeal" &&
         text(frenzy_hit, filter) == "Self");
  assert(num(frenzy_stack, stat_type) == 28 && num(frenzy_stack, calc) == 0 && near(num(frenzy_stack, value), 0.02f) &&
         num(frenzy_stack, overlap) == 0 && num(frenzy_stack, overlap_count) == 10 && num(frenzy_stack, life) == 10 &&
         text(frenzy_stack, filter) == "Self");
  assert(text(row("FrenzyEnd"), dispel) == text(frenzy_stack, flag) && num(row("FrenzyEnd"), stat_type) == 0);
  assert(num(row("FrenzyHeal"), stat_type) == 1 && num(row("FrenzyHeal"), value) == 0 &&
         num(row("FrenzyHeal"), overlap) == 2 && text(row("FrenzyHeal"), show).empty());
  Fields longer = frenzy;
  longer[show] = "";
  assert(row("FrenzyMore").size() == longer.size());
  for (const auto &[at, v] : longer)
    assert(num(row("FrenzyMore"), Field(at)) == v.f && text(row("FrenzyMore"), Field(at)) == v.s);
  // Its second step holds her as a slot skill's end does and has no show of the game's.
  Fields rise = row("BurstFinish");
  rise[duration] = Value(1.0f);
  assert(row("FrenzyRise").size() == rise.size() && text(rise, step_show).empty() && text(rise, next_step).empty());
  for (const auto &[at, v] : rise)
    assert(num(row("FrenzyRise"), Field(at)) == v.f && text(row("FrenzyRise"), Field(at)) == v.s);
  // Executioner: a hit of EVE's marks its enemy for 0.5 s while its HP is under 30 %. It is the scanner's mark, on the
  // enemy alone, with no weak point. It never comes on one that a shipped row holds at 90 % less damage or more. It
  // shares the flag of Challenge's mark, so the two never add up.
  const Fields &executioner = row("Executioner"), &last_mark = row("ExecutionerMark");
  assert(num(executioner, chain_type) == 1 && text(executioner, hit_chain).empty() &&
         text(executioner, target_chain) == "SBOClass_ExecutionerMark" && num(executioner, stat_type) == 0);
  assert(num(last_mark, check_stat) == 1 && num(last_mark, check_kind) == 2 && num(last_mark, check_value) == 30 &&
         num(last_mark, stat_type) == 71 && num(last_mark, value) == -20 && near(num(last_mark, life), 0.5f) &&
         num(last_mark, state1) == 0 && num(last_mark, overlap) == 1 && text(last_mark, filter) == "Self" &&
         text(last_mark, end1) == mark && text(last_mark, flag) == text(row("DareMark"), flag));
  assert(list(text(last_mark, check_none)) ==
         (std::set<std::string>{"M_Common_PhaseChangeReady", "FinalHPDamageReduceRate090_Skill",
                                "FinalHPDamageReduceRate090_Step", "FinalHPDamageReduceRate090_Infinite",
                                "FinalHPDamageReduceRate100_Skill", "FinalHPDamageReduceRate100_Step",
                                "FinalHPDamageReduceRate100_Infinite", "M_Crawler_DamageReduceHP",
                                "M_Tachy_DamageReduceHP"}));
  // Momentum: EVE's attack is up for 10 s until a hit of hers, 0.1 s after it. The row for two hits ends in the one for
  // the last. Neither runs beside the other.
  const Fields &momentum = row("Momentum"), &spent_row = row("MomentumSpent"), &two = row("MomentumTwo"),
               &next_row = row("MomentumNext");
  assert(num(momentum, stat_type) == 28 && num(momentum, calc) == 0 && near(num(momentum, value), 0.5f) &&
         num(momentum, life) == 10 && num(momentum, overlap) == 1 && text(momentum, filter) == "Self" &&
         num(momentum, chain_type) == 1 && text(momentum, hit_chain) == "SBOClass_MomentumSpent" &&
         text(momentum, target_chain).empty());
  assert(text(spent_row, dispel) == text(momentum, flag) && text(spent_row, children).empty() &&
         near(num(spent_row, delay), 0.1f) && num(spent_row, overlap) == 2 && text(spent_row, filter) == "Self");
  assert(text(next_row, dispel) == text(two, flag) && text(next_row, children) == "SBOClass_Momentum" &&
         near(num(next_row, delay), 0.1f) && num(next_row, overlap) == 2);
  Fields both = momentum;
  both[flag] = "SBOClass_MomentumTwo", both[dispel] = "SBOClass_Momentum", both[hit_chain] = "SBOClass_MomentumNext";
  assert(two.size() == both.size());
  for (const auto &[at, v] : both)
    assert(num(two, Field(at)) == v.f && text(two, Field(at)) == v.s);
  // Blink Strike: the dash or, with node 4, the jump behind the enemy, then the blow. The game looks for the enemy within
  // 15 m, the locked one first. It starts nothing without one.
  const Fields &blink = row("BlinkStrike"), &blink_next = row("BlinkNext"), &blink_lone = row("BlinkLone"),
               &blink_result = row("BlinkResult");
  assert(num(blink, check_target) == 1 && text(blink, target_filter) == "SBOClass_BlinkFilter" &&
         text(blink, lock_filter) == "SBOClass_BlinkLock" && num(blink, hurt) == 5 && num(blink, shield_hurt) == 5 &&
         text(blink, first_step) == "SBOClass_BlinkCast");
  for (const char *name : {"BlinkFilter", "BlinkLock", "BlinkNext"})
    assert(num(row(name), target) == (name == std::string("BlinkLock") ? 9 : 1) && num(row(name), many) == 0 &&
           num(row(name), far) == 1500);
  // Every way through its steps: on to the next one, to the one without a target, to the one after a blow that landed.
  // Each ends in the common end after three blows at most. Only the swings at a lone enemy deal half.
  const std::string to = "\"NextStepAlias\":\"";
  std::set<std::string> passed;
  size_t ways = 0, most = 0;
  const auto walk = [&](const auto &self, const std::string &at, size_t blows, size_t steps, bool last) -> void {
    assert(steps < 10 && rows.count(at));
    if (at == "SBOClass_BurstFinish") {
      ++ways, most = std::max(most, blows);
      return;
    }
    passed.insert(at);
    const Fields &f = rows.at(at);
    const bool blow = num(f, step_type) == 1, lone = at.find("Lone") != std::string::npos;
    const std::string seen = text(f, step_show), hop = at.substr(9);
    // None of EVE's Burst moves and no show that slows the game.
    assert(seen.find("_Burst_") == std::string::npos && seen.find("FlashBehind") == std::string::npos &&
           seen.find("JustParry") == std::string::npos);
    assert(text(f, step_result) == (blow ? "SBOClass_BlinkResult" : "") && num(f, cutoff) == 0 &&
           text(f, step_end).empty() && num(f, duration) > 0);
    if (blow)
      assert(num(f, step_rate) == (lone ? 0.5f : 1) && num(f, step_shield_rate) == num(f, step_rate) &&
             num(f, critical) == 1 && seen.empty());
    else if (hop != "BlinkBehind") // It runs on from the step before.
      assert((text(f, start_self).find("SBOClass_BlinkCrit") != std::string::npos));
    // What a hop of the mastery looks for. The steps before take the skill's own target.
    if (last)
      assert(text(f, step_filter) == (lone ? "SBOClass_BlinkLone" : "SBOClass_BlinkNext"));
    else
      assert(text(f, step_filter).empty() && text(f, no_target_step).empty());
    const std::string check = text(f, next_check);
    assert(check.empty() == (hop != "BlinkHit"));
    if (!check.empty()) {
      const size_t from = check.find(to) + to.size();
      assert(check.find("\"Effect\":\"SBOClass_BlinkMark\"") != std::string::npos &&
             check.find("\"bCheckTarget\":0,\"bHit\":1") != std::string::npos);
      self(self, check.substr(from, check.find('"', from) - from), blows + 1, steps + 1, true);
    }
    if (const std::string none = text(f, no_target_step); !none.empty())
      self(self, none, blows, steps + 1, true);
    self(self, text(f, next_step), blows + blow, steps + 1, last);
  };
  for (const char *first : {"SBOClass_BlinkCast", "SBOClass_BlinkVanish"}) {
    ways = most = 0;
    walk(walk, first, 0, 0, false);
    assert(ways == 5 && most == 3); // One blow; two or three at others; the lone one, which may die: one or three.
  }
  assert(passed.size() == 11);
  // She is gone from 0.3 to 0.5 s of the show. Both ways the move falls into that time and the blow comes at 0.75 s.
  assert(near(num(row("BlinkCast"), duration), 0.75f) &&
         near(num(row("BlinkVanish"), duration) + num(row("BlinkBehind"), duration), 0.75f) &&
         near(num(row("BlinkVanish"), duration), 0.3f) && text(row("BlinkVanish"), self_move).empty() &&
         text(row("BlinkVanish"), step_show) == text(row("BlinkCast"), step_show) &&
         text(row("BlinkCast"), self_move) == "P_Eve_Tachy_Normal_DashAttackCombo1_Move1" &&
         text(row("BlinkBehind"), self_move) == "P_Eve_Sword_Normal_FlashBehindAttack1_Move2" &&
         text(row("BlinkBehind"), step_show).empty());
  // The mark: on each enemy it struck, and on EVE with the mastery. The next one has none, the lone one has it. It
  // outlasts the 0.75 s to the blow on EVE.
  assert(list(text(blink_next, without)).count("SBOClass_BlinkMark") == 1 &&
         list(text(blink_next, without)).size() == list(kNoTarget).size() + 1 &&
         text(blink_next, easy_without) == text(blink_next, without) &&
         text(blink_lone, with) == "SBOClass_BlinkMark" && text(blink_lone, easy_with) == "SBOClass_BlinkMark" &&
         text(blink_lone, without) == kNoTarget && num(blink_lone, far) == 500);
  // The first step marks its enemy before the blow. The step after the blow looks for its enemy before the blow's own
  // mark is on it. With that mark alone it took the same one again, which the blow after it then left out.
  for (const char *first : {"BlinkCast", "BlinkVanish"})
    assert(text(row(first), start_other) == "[{\"Alias\":\"Check_EveSkill\"}, {\"Alias\":\"SBOClass_BlinkMark\"}]");
  assert(num(row("BlinkMark"), life) == 1.5f && num(row("BlinkMark"), stat_type) == 0 &&
         text(row("BlinkMark"), filter) == "Self");
  assert(num(row("BlinkCrit"), stat_type) == 38 && num(row("BlinkCrit"), value) == 0 &&
         num(row("BlinkCrit"), restore) == 1 && num(row("BlinkCrit"), overlap) == 1);
  // Its hit gives EVE no Burst and no Beta. It stuns nobody.
  assert(text(blink_result, self_effects).empty() && text(blink_result, critical_self).empty() &&
         text(blink_result, target_effects).find("\"Stun\"") == std::string::npos &&
         text(blink_result, target_effects).find("SBOClass_BlinkMark") != std::string::npos);
  // Afterimage: while it runs no hit takes HP from EVE or staggers her. The first one starts its chain: the stuns, the
  // balance of a boss and the strike on the attacker, what ends it and the shield on her. NoDamage, not the
  // NoDamageNoHit of the template: that one would let no hit start the chain.
  const Fields &image = row("Afterimage"), &image_two = row("AfterTwo"), &image_stop = row("AfterStop"),
               &image_end = row("AfterEnd"), &image_clock = row("AfterClock"), &image_cast = row("AfterCast");
  for (const Fields *f : {&image, &image_two})
    assert(num(*f, state1) == 4 && num(*f, state2) == 0 && num(*f, state3) == 0 && num(*f, stat_type) == 37 &&
           num(*f, value) == 10 && num(*f, overlap) == 1 && num(*f, life) == 6 && num(*f, chain_type) == 2 &&
           text(*f, filter) == "Self" && list(text(*f, immune)).count("KnockDown") == 1 &&
           text(*f, target_chain) ==
               "SBOClass_AfterStun|SBOClass_AfterStunElite|SBOClass_BossSway|SBOClass_AfterStrike");
  assert(text(image, hit_chain) == "SBOClass_AfterStop|SBOClass_AfterShield" && text(image, check_effects).empty() &&
         text(image_two, hit_chain) == "SBOClass_AfterEnd|SBOClass_AfterShield");
  // The hit still finds the row: what ends it waits. Its end starts the second one, which only its clock on EVE lets
  // start. The clock runs from the press and ends the second one, so both together are no longer than one.
  for (const Fields *f : {&image_stop, &image_end})
    assert(num(*f, delay) > 0 && num(*f, delay) < 0.1f && num(*f, life) == 0 && num(*f, stat_type) == 0 &&
           text(*f, filter) == "Self");
  assert(text(image_stop, dispel) == text(image, flag) && text(image_end, dispel) == text(image_two, flag));
  assert(text(image_stop, chain) == "SBOClass_AfterTwo" && text(image_two, check_effects) == "SBOClass_AfterClock" &&
         num(image_clock, life) == num(image, life) && text(image_clock, chain) == "SBOClass_AfterEnd" &&
         num(image_clock, stat_type) == 0 && text(image_clock, filter) == "Self");
  // No boss is stunned. The shield fills once in 0.4 s at most, by nothing before its node.
  assert(text(row("AfterStun"), ranks) == "Animal|Normal1|Normal2|Normal3" && num(row("AfterStun"), life) == 2 &&
         text(row("AfterStunElite"), ranks) == "Elite" && num(row("AfterStunElite"), life) == 1);
  assert(num(row("AfterShield"), value) == 0 && num(row("AfterShield"), overlap) == 2 &&
         near(num(row("AfterShield"), life), 0.4f) && num(row("AfterShield"), stat_type) == 7);
  // Its cast starts it with what every Burst cast starts. She slips aside and does not turn to an enemy.
  const std::string usual = text(row("BurstCast"), start_self);
  assert(text(image_cast, start_self) == usual.substr(0, usual.size() - 1) + ", {\"Alias\":\"SBOClass_Afterimage\"}]" &&
         text(image_cast, self_move) == "M_Scarlet_CounterMove_Move1" && num(image_cast, look_at) == 0 &&
         near(num(image_cast, duration), 0.5f) && text(image_cast, next_step) == "SBOClass_BurstFinish");
  // Surge: its attack speed beside it is the game's own row under a flag of ours, 0 before its node. Asked again both
  // replace the ones that run. It has the light of the fusion form.
  const Fields &surge_speed = row("SurgeSpeed");
  assert(num(surge_speed, stat_type) == 36 && num(surge_speed, calc) == 8 && num(surge_speed, value) == 0 &&
         num(surge_speed, restore) == 1 && num(surge_speed, overlap) == 1 && num(surge_speed, life) == 10 &&
         text(surge_speed, flag) == "SBOClass_SurgeSpeed" && num(row("Surge"), overlap) == 1 &&
         text(row("Surge"), show) == "CH_P_EVE_01/Skill/P_Eve_FusionMode_FX");
  // Counter Window: asked again it replaces the one that runs. Its parry has all that EVE's own gives her and what it
  // takes from the attacker, then our balance and our strike. Its dodge takes the same balance and gives nothing.
  assert(num(row("Counter"), overlap) == 1 && num(row("Counter"), life) == 8 && num(row("Counter"), stat_type) == 119);
  const Fields &parry_result = row("ParryResult"), &dodge_result = row("DodgeResult"),
               &own_parry = kShipped.at("SkillResultTable P_Eve_Sword_Normal_Guard2_1_JustParry1");
  const std::string parry_takes = text(own_parry, target_effects);
  assert(text(parry_result, self_effects) == text(own_parry, self_effects) &&
         text(parry_result, target_effects) == parry_takes.substr(0, parry_takes.size() - 1) +
             ", {\"Alias\":\"SBOClass_CounterBalance\"}, {\"Alias\":\"SBOClass_CounterStrike\"}]");
  assert(text(dodge_result, target_effects) == parry_takes && text(dodge_result, self_effects).empty());
  // The balance is the game's row again: whole points on the attacker, none from one that loses none to a parry. The
  // strike comes once in 0.4 s, on the attacker alone. It is 0 before its node.
  const Fields &counter_balance = row("CounterBalance"), &counter_strike = row("CounterStrike"),
               &after_strike = row("AfterStrike");
  assert(num(counter_balance, stat_type) == 12 && num(counter_balance, value) == -1 &&
         text(counter_balance, check_none) == "NoJustParryStaminaDamage_Infinite" &&
         num(counter_balance, aggro) == 0 && text(counter_balance, filter) == "Self");
  for (const Fields *f : {&counter_strike, &after_strike})
    assert(num(*f, stat_type) == 1 && num(*f, calc) == num(row("SentryHit"), calc) && num(*f, value) == 0 &&
           num(*f, overlap) == 2 && near(num(*f, life), 0.4f) && num(*f, delay) == 0 && text(*f, filter) == "Self");
  // Counter Plate: a cut on EVE that a hit on her ends, 0.1 s later so that this hit still finds it. It has none of the
  // other cuts' flags and cuts nothing before its node.
  const Fields &riposte = row("Riposte"), &riposte_end = row("RiposteEnd");
  assert(num(riposte, stat_type) == 71 && num(riposte, calc) == 7 && num(riposte, value) == 0 &&
         num(riposte, life) == 5 && num(riposte, overlap) == 1 && text(riposte, filter) == "Self");
  assert(num(riposte, chain_type) == 2 && text(riposte, hit_chain) == "SBOClass_RiposteEnd" &&
         text(riposte, target_chain).empty() && text(riposte_end, dispel) == text(riposte, flag));
  assert(num(riposte_end, stat_type) == 0 && num(riposte_end, overlap) == 2 && num(riposte_end, delay) > 0 &&
         text(riposte_end, filter) == "Self");
  // Last Plate: the blast of EVE's Pulse Grenade on the enemies within 6 m, with no show. A row beside it stuns them, a
  // boss never: it loses 1 balance at most, none while Guard Slam's row runs on it. Nothing before its node.
  const Fields &plate = row("PlateBlast"), &plate_stun = row("PlateStunArea"), &plate_boss = row("PlateBoss");
  for (const Fields *f : {&plate, &plate_stun})
    assert(text(*f, filter) == "SBOClass_Area600" && text(*f, show).empty() && num(*f, stat_type) == 0 &&
           num(*f, life) > 0);
  assert(text(plate, children) == "Item_GrenadeAreaEffect_BlockSkill_ForKnockBack|Item_P_GrenadeAreaKnockBack" &&
         text(plate_stun, children) == "SBOClass_PlateStun|SBOClass_PlateStunElite|SBOClass_PlateBoss");
  assert(text(row("PlateStun"), ranks) == "Animal|Normal1|Normal2|Normal3" &&
         text(row("PlateStunElite"), ranks) == "Elite" && text(plate_boss, ranks) == "Boss");
  assert(num(row("PlateStun"), state1) == 1 && num(row("PlateStunElite"), state1) == 1);
  assert(num(plate_boss, stat_type) == 12 && num(plate_boss, calc) == 0 && num(plate_boss, value) == 0 &&
         near(num(plate_boss, life), 0.1f) && text(plate_boss, check_none) == "SBOClass_SlamBalance");
  // Shockwave: its blast stuns a normal enemy for 1.5 s and an elite for 0.75 s. A boss is not stunned: it loses 1
  // balance, once in 5 s. Cataclysm is the same blast again, whose 2 balance count once in 10 s. So one player takes 5
  // in 10 s at most. Neither turns an enemy to EVE.
  assert(text(row("Shockwave"), children) ==
         "SBOClass_ShockwaveHit|SBOClass_ShockStun|SBOClass_ShockStunElite|SBOClass_BossSway");
  const Fields &normal_stun = row("ShockStun"), &elite_stun = row("ShockStunElite"), &sway = row("BossSway"),
               &great_sway = row("CataclysmSway");
  assert(text(normal_stun, ranks) == "Animal|Normal1|Normal2|Normal3" && near(num(normal_stun, life), 1.5f) &&
         num(normal_stun, state1) == 1);
  assert(text(elite_stun, ranks) == "Elite" && near(num(elite_stun, life), 0.75f) && num(elite_stun, state1) == 1);
  assert(text(sway, ranks) == "Boss" && num(sway, value) == -1 && num(sway, life) == 5);
  assert(text(great_sway, ranks).empty() && num(great_sway, value) == -2 && num(great_sway, life) == 10);
  for (const Fields *f : {&sway, &great_sway})
    assert(num(*f, stat_type) == 12 && num(*f, calc) == 0 && num(*f, overlap) == 2 && num(*f, aggro) == 0 &&
           text(*f, children).empty() && text(*f, filter) == "Self");
  Fields second_blast = row("Shockwave");
  second_blast[children] = "SBOClass_ShockwaveHit|SBOClass_CataclysmSway";
  assert(row("Cataclysm").size() == second_blast.size());
  for (const auto &[at, v] : second_blast)
    assert(num(row("Cataclysm"), Field(at)) == v.f && text(row("Cataclysm"), Field(at)) == v.s);
  // Ricochet's second jump: a second row on EVE for the same time with no show of its own. It strikes the same enemies
  // for the same damage 0.2 s after the first one. Its delay and its life are the 0.4 s of the first, so it comes as
  // often. It starts no jump.
  const Fields &storm = row("RicochetStorm"), &again = row("RicochetAgain"), &jump = row("RicochetArea");
  assert(text(storm, hit_chain) == "SBOClass_RicochetAgain|SBOClass_RicochetAgainHeal" && text(storm, show).empty() &&
         num(storm, chain_type) == 1 && num(storm, life) == num(row("Ricochet"), life));
  assert(near(num(again, delay) + num(again, life), num(jump, life)) && near(num(again, delay), 0.2f) &&
         num(again, overlap) == 2 && text(again, filter) == text(jump, filter) &&
         text(again, children) == "SBOClass_RicochetHit" && text(again, hit_chain).empty());
  // Field dressing: a loop on EVE of three heals of 10 % in 3 s. SB ends a life before it counts the loop of that tick
  // (0x141bc5780), so the life must outlast the third heal, late frames included. A fourth never comes.
  const Fields &dressing = row("Dressing"), &drip = row("DressingHeal");
  assert(near(num(dressing, life), 3.5f) && num(dressing, loop) == 1 && text(dressing, loop_filter) == "Self" &&
         text(dressing, loop_children) == "SBOClass_DressingHeal" && text(dressing, flag).empty() &&
         num(dressing, stat_type) == 0 && num(dressing, overlap) == 1);
  assert(num(drip, stat_type) == 1 && num(drip, calc) == 12 && num(drip, value) == 10 && text(drip, filter) == "Self");
  for (const float frame : {1 / 240.0f, 1 / 60.0f, 1 / 30.0f, 1 / 8.0f}) {
    int heals = 0;
    for (float at = 0, since = 0; (at += frame) < num(dressing, life);)
      if ((since += frame) >= num(dressing, loop))
        ++heals, since = 0;
    assert(heals * num(drip, value) == 30);
  }
  // Revive: such a loop of six heals in 6 s, a sixth of 80 % each. With all its steps it is a loop of 4 s. Its cover
  // has none of Brace's or Purge's flags, so it runs beside them. It cuts nothing before its node.
  const Fields &revive = row("Revive"), &sixth = row("ReviveHeal"), &revive_cover = row("ReviveCover");
  assert(text(revive, loop_filter) == "Self" && text(revive, loop_children) == "SBOClass_ReviveHeal" &&
         text(revive, flag).empty() && num(revive, stat_type) == 0 && num(revive, overlap) == 1);
  for (const char *name : {"ReviveHeal", "ReviveNow"})
    assert(num(row(name), stat_type) == 1 && num(row(name), calc) == 12 && text(row(name), filter) == "Self");
  assert(near(num(sixth, value) * 6, 80) && num(row("ReviveNow"), value) == 0);
  assert(num(revive_cover, stat_type) == 71 && num(revive_cover, calc) == 7 && num(revive_cover, value) == 0 &&
         num(revive_cover, life) == 6 && num(revive_cover, overlap) == 1 && text(revive_cover, filter) == "Self");
  for (const float seconds : {6.0f, 4.0f})
    for (const float frame : {1 / 240.0f, 1 / 60.0f, 1 / 30.0f, 1 / 8.0f}) {
      const float slower = seconds / 6; // Lua writes both numbers with this factor.
      int heals = 0;
      for (float at = 0, since = 0; (at += frame) < num(revive, life) * slower;)
        if ((since += frame) >= num(revive, loop) * slower)
          ++heals, since = 0;
      assert(heals == 6);
    }
  const Fields &heal = row("VitalHeal");
  assert(num(heal, stat_type) == 1 && num(heal, calc) == 12 && num(heal, value) == 15 && num(heal, overlap) == 2 &&
         text(heal, filter) == "Self" && text(heal, show).empty());
  std::puts("classes_rows_test ok");
  return 0;
}
