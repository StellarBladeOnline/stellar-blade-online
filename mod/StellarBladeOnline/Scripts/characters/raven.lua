-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Raven in EVE's outfits: the data of the suit rows in characters/roster.lua. The meshes and physics assets are the
-- game's own files. zSBO_RavenTest_P2_P holds her head fitted to EVE's neck ring and her skin for these suits.
-- SKIN: EVE's material (its package path under /Game/) = the material instance in that pak with Raven's skin.
-- Its parent is EVE's material, so the suit keeps its own shaders.
-- ROWS: {<id after raven_>, <the game's name>, <mesh>, <physics asset>, {[<material slot>]=<EVE's material>}, bare=true
-- for a suit with its own hair or a closed head: her head without hair}. Paths are under /Game/. Keys are
-- game paths of build 26123051.
local Raven={}
Raven.SKIN={
    ['Art/Character/PC/CH_P_EVE_01/Materials/MI_CH_P_EVE_01_Body_Layered']=
        'MI_RV_MI_CH_P_EVE_01_Body_Layered',
    ['Art/Character/PC/CH_P_EVE_01/Materials/Remake/MI_CH_EVE_01_UV01']=
        'MI_RV_MI_CH_EVE_01_UV01',
    ['Art/Character/PC/CH_P_EVE_04/Materials/MI_CH_P_EVE_04_Suit']=
        'MI_RV_MI_CH_P_EVE_04_Suit',
    ['Art/Character/PC/CH_P_EVE_04/Materials/MI_CH_P_EVE_04_TypeB_Suit']=
        'MI_RV_MI_CH_P_EVE_04_TypeB_Suit',
    ['Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06']=
        'MI_RV_MI_CH_P_EVE_06',
    ['Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06_Stocking']=
        'MI_RV_MI_CH_P_EVE_06_Stocking',
    ['Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06_Stocking_Temp01']=
        'MI_RV_MI_CH_P_EVE_06_Stocking_Temp01',
    ['Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06_Temp01']=
        'MI_RV_MI_CH_P_EVE_06_Temp01',
    ['Art/Character/PC/CH_P_EVE_07/Materials/MI_P_EVE_07_Knee']=
        'MI_RV_MI_P_EVE_07_Knee',
    ['Art/Character/PC/CH_P_EVE_09/Materials/MI_P_EVE_09_Skin']=
        'MI_RV_MI_P_EVE_09_Skin',
    ['Art/Character/PC/CH_P_EVE_15/materials/CH_P_EVE_15_BB']=
        'MI_RV_CH_P_EVE_15_BB',
    ['Art/Character/PC/CH_P_EVE_18/Materials/MI_Basebody_V02_F3']=
        'MI_RV_MI_Basebody_V02_F3',
    ['Art/Character/PC/CH_P_EVE_18/Materials/MI_EVE_Cos_18_02']=
        'MI_RV_MI_EVE_Cos_18_02',
    ['Art/Character/PC/CH_P_EVE_18/Materials/MI_EVE_Cos_18_02_Temp01']=
        'MI_RV_MI_EVE_Cos_18_02_Temp01',
    ['Art/Character/PC/CH_P_EVE_19/Materials/MIEVE_Cos_19_Skin']=
        'MI_RV_MIEVE_Cos_19_Skin',
    ['Art/Character/PC/CH_P_EVE_19/Materials/MI_CH_P_EVE_19_TypeB_BB']=
        'MI_RV_MI_CH_P_EVE_19_TypeB_BB',
    ['Art/Character/PC/CH_P_EVE_21/Materials/MI_CH_P_EVE_21_TypeB_BB']=
        'MI_RV_MI_CH_P_EVE_21_TypeB_BB',
    ['Art/Character/PC/CH_P_EVE_27/Materials/MI_EVE_Cos_27_BB_02']=
        'MI_RV_MI_EVE_Cos_27_BB_02',
    ['Art/Character/PC/CH_P_EVE_28/Materials/EVE_COS_28_BB']=
        'MI_RV_EVE_COS_28_BB',
    ['Art/Character/PC/CH_P_EVE_29/Materials/MI_CH_P_EVE_29_BB']=
        'MI_RV_MI_CH_P_EVE_29_BB',
    ['Art/Character/PC/CH_P_EVE_29/Materials/MI_CH_P_EVE_29_BB_TypeB']=
        'MI_RV_MI_CH_P_EVE_29_BB_TypeB',
    ['Art/Character/PC/CH_P_EVE_29/Materials/MI_CH_P_EVE_29_BB_TypeC']=
        'MI_RV_MI_CH_P_EVE_29_BB_TypeC',
    ['Art/Character/PC/CH_P_EVE_31/Materials/MI_CH_P_EVE_31_BB']=
        'MI_RV_MI_CH_P_EVE_31_BB',
    ['Art/Character/PC/CH_P_EVE_32/Materials/MI_CH_P_EVE_32_Stocking']=
        'MI_RV_MI_CH_P_EVE_32_Stocking',
    ['Art/Character/PC/CH_P_EVE_33/Materials/MI_CH_P_EVE_33_Arm']=
        'MI_RV_MI_CH_P_EVE_33_Arm',
    ['Art/Character/PC/CH_P_EVE_33/Materials/MI_CH_P_EVE_33_Arm_02']=
        'MI_RV_MI_CH_P_EVE_33_Arm_02',
    ['Art/Character/PC/CH_P_EVE_33/Materials/MI_CH_P_EVE_33_BB']=
        'MI_RV_MI_CH_P_EVE_33_BB',
    ['Art/Character/PC/CH_P_EVE_33/Materials/MI_CH_P_EVE_33_Stocking']=
        'MI_RV_MI_CH_P_EVE_33_Stocking',
    ['Art/Character/PC/CH_P_EVE_34/Materials/MI_CH_P_EVE_34_BB']=
        'MI_RV_MI_CH_P_EVE_34_BB',
    ['Art/Character/PC/CH_P_EVE_35/Materials/MI_CH_P_EVE_35_BB']=
        'MI_RV_MI_CH_P_EVE_35_BB',
    ['Art/Character/PC/CH_P_EVE_35/Materials/MI_CH_P_EVE_35_TypeB_BB']=
        'MI_RV_MI_CH_P_EVE_35_TypeB_BB',
    ['Art/Character/PC/CH_P_EVE_36/Materials/MI_EVE_Cos_36_BB1']=
        'MI_RV_MI_EVE_Cos_36_BB1',
    ['Art/Character/PC/CH_P_EVE_37/Materials/MI_CH_P_EVE_37_TypeB_BB']=
        'MI_RV_MI_CH_P_EVE_37_TypeB_BB',
    ['Art/Character/PC/CH_P_EVE_39/Materials/MI_CH_P_EVE_39_Lower']=
        'MI_RV_MI_CH_P_EVE_39_Lower',
    ['Art/Character/PC/CH_P_EVE_40/Materials/MI_CH_P_EVE_40_Stocking']=
        'MI_RV_MI_CH_P_EVE_40_Stocking',
    ['Art/Character/PC/CH_P_EVE_42/materials/MI_CH_P_EVE_42_TypeB_BB']=
        'MI_RV_MI_CH_P_EVE_42_TypeB_BB',
    ['Art/Character/PC/CH_P_EVE_43/Materials/MI_CH_P_EVE_43_Body']=
        'MI_RV_MI_CH_P_EVE_43_Body',
    ['Art/Character/PC/CH_P_EVE_43/Materials/MI_CH_P_EVE_43_TypeB_BB']=
        'MI_RV_MI_CH_P_EVE_43_TypeB_BB',
    ['Art/Character/PC/CH_P_EVE_46/Materials/CH_P_EVE_46_M01']=
        'MI_RV_CH_P_EVE_46_M01',
    ['Art/Character/PC/CH_P_EVE_46/Materials/CH_P_EVE_46_TypeB_M01']=
        'MI_RV_CH_P_EVE_46_TypeB_M01',
    ['Art/Character/PC/CH_P_EVE_47/Materials/CH_P_EVE_47_BB']=
        'MI_RV_CH_P_EVE_47_BB',
    ['Art/Character/PC/CH_P_EVE_48/Materials/MI_CH_P_EVE_48_Body']=
        'MI_RV_MI_CH_P_EVE_48_Body',
    ['Art/Character/PC/CH_P_EVE_49/Materials/MI_CH_P_EVE_49_BB']=
        'MI_RV_MI_CH_P_EVE_49_BB',
    ['Art/Character/PC/CH_P_EVE_49/Materials/TypeB/MI_CH_P_EVE_49_TypeB_BB']=
        'MI_RV_MI_CH_P_EVE_49_TypeB_BB',
    ['Art/Character/PC/CH_P_EVE_50/Materials/CH_P_EVE_50_BB']=
        'MI_RV_CH_P_EVE_50_BB',
    ['Art/Character/PC/CH_P_EVE_52/Materials/MI_Basebody_V02_F2']=
        'MI_RV_MI_Basebody_V02_F2_CH_P_EVE_52',
    ['Art/Character/PC/CH_P_EVE_53/Materials/CH_P_EVE_53_BB']=
        'MI_RV_CH_P_EVE_53_BB',
    ['Art/Character/PC/CH_P_EVE_54/Materials/MI_CH_P_EVE_54_Skin']=
        'MI_RV_MI_CH_P_EVE_54_Skin',
    ['Art/Character/PC/CH_P_EVE_55/Materials/CH_P_EVE_55_BB']=
        'MI_RV_CH_P_EVE_55_BB',
    ['Art/Character/PC/CH_P_EVE_56/Materials/CH_P_EVE_56_UV1']=
        'MI_RV_CH_P_EVE_56_UV1',
    ['Art/Character/PC/CH_P_EVE_57/Materials/MI_CH_P_EVE_57_Body']=
        'MI_RV_MI_CH_P_EVE_57_Body',
    ['Art/Character/PC/CH_P_EVE_59/Materials/MI_CH_P_EVE_59_Body']=
        'MI_RV_MI_CH_P_EVE_59_Body',
    ['Art/Character/PC/CH_P_EVE_60/Materials/MI_CH_P_EVE_60_BB']=
        'MI_RV_MI_CH_P_EVE_60_BB',
    ['Art/Character/PC/CH_P_EVE_61/Materials/MI_CH_P_EVE_61_BB']=
        'MI_RV_MI_CH_P_EVE_61_BB',
    ['Art/Character/PC/CH_P_EVE_62/Materials/MI_CH_P_EVE_62_BaseBody_A']=
        'MI_RV_MI_CH_P_EVE_62_BaseBody_A',
    ['Art/Character/PC/CH_P_EVE_Bayonetta_01/Materials/MI_CH_P_EVE_Bayonetta_01_Skin']=
        'MI_RV_MI_CH_P_EVE_Bayonetta_01_Skin',
    ['Art/Character/PC/CH_P_EVE_Bayonetta_04/Materials/MI_CH_P_EVE_Bayonetta_04_02']=
        'MI_RV_MI_CH_P_EVE_Bayonetta_04_02',
    ['Art/Character/PC/CH_P_EVE_Christmas_01/Materials/MI_CH_P_EVE_Christmas_01_Skin']=
        'MI_RV_MI_CH_P_EVE_Christmas_01_Skin',
    ['Art/Character/PC/CH_P_EVE_DX/Materials/MI_CH_P_EVE_DX_Body']=
        'MI_RV_MI_CH_P_EVE_DX_Body',
    ['Art/Character/PC/CH_P_EVE_IberisCostume/Materials/MI_CH_NPC_Iberis_Lace']=
        'MI_RV_MI_CH_NPC_Iberis_Lace',
    ['Art/Character/PC/CH_P_EVE_IberisCostume/Materials/MI_CH_NPC_Iberis_Lower']=
        'MI_RV_MI_CH_NPC_Iberis_Lower',
    ['Art/Character/PC/CH_P_EVE_IberisCostume/Materials/MI_CH_NPC_Iberis_Upper']=
        'MI_RV_MI_CH_NPC_Iberis_Upper',
    ['Art/Character/PC/CH_P_EVE_InnerSuit/Materials/MI_EVE_Costume_Temp_Inner_Skin01']=
        'MI_RV_MI_EVE_Costume_Temp_Inner_Skin01',
    ['Art/Character/PC/CH_P_EVE_OneMillion_01/Materials/MI_CH_P_EVE_OneMillion_01_Body']=
        'MI_RV_MI_CH_P_EVE_OneMillion_01_Body',
    ['Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1']=
        'MI_RV_MI_Basebody_V02_F1',
    ['Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2']=
        'MI_RV_MI_Basebody_V02_F2_CH_P_EVE_ReferenceBody',
    ['Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_CH_P_EVE_BB_V01']=
        'MI_RV_MI_CH_P_EVE_BB_V01',
    ['Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_CH_P_EVE_BB_V03_TypeA']=
        'MI_RV_MI_CH_P_EVE_BB_V03_TypeA',
    ['Art/Character/PC/CH_P_EVE_RoyalGuard_01/Materials/MI_CH_P_EVE_RoyalGuard_01_Skin']=
        'MI_RV_MI_CH_P_EVE_RoyalGuard_01_Skin',
    ['DLC_1/Art/Character/PC/CH_P_EVE_Nier_01/Materials/MI_CH_P_EVE_Nier_01_BB']=
        'MI_RV_MI_CH_P_EVE_Nier_01_BB',
    ['DLC_1/Art/Character/PC/CH_P_EVE_Nier_02/Materials/MI_CH_P_EVE_Nier_02_Body']=
        'MI_RV_MI_CH_P_EVE_Nier_02_Body',
    ['DLC_1/Art/Character/PC/CH_P_EVE_Nier_03/Materials/MI_CH_P_EVE_Nier_03_Body']=
        'MI_RV_MI_CH_P_EVE_Nier_03_Body',
    ['DLC_1/Art/Character/PC/CH_P_EVE_Nier_04/Materials/MI_CH_P_EVE_A2_SKIN01']=
        'MI_RV_MI_CH_P_EVE_A2_SKIN01',
    ['DLC_1/Art/Character/PC/CH_P_EVE_Nier_04/Materials/MI_CH_P_EVE_A2_SKIN02']=
        'MI_RV_MI_CH_P_EVE_A2_SKIN02',
    ['DLC_2/Art/Character/PC/CH_P_EVE_Nikke_02/Materials/MI_CH_P_EVE_Nikke_02_BB']=
        'MI_RV_MI_CH_P_EVE_Nikke_02_BB',
    ['DLC_2/Art/Character/PC/CH_P_EVE_Nikke_02/Materials/MI_CH_P_EVE_Nikke_02_UV01']=
        'MI_RV_MI_CH_P_EVE_Nikke_02_UV01',
    ['DLC_2/Art/Character/PC/CH_P_EVE_Nikke_02/Materials/MI_CH_P_EVE_Nikke_02_UV03']=
        'MI_RV_MI_CH_P_EVE_Nikke_02_UV03',
    ['DLC_2/Art/Character/PC/CH_P_EVE_Nikke_03/Materials/MICH_P_EVE_Nikke_03_Body']=
        'MI_RV_MICH_P_EVE_Nikke_03_Body',
    ['DLC_2/Art/Character/PC/CH_P_EVE_Nikke_04/Materials/MI_Basebody_Anis']=
        'MI_RV_MI_Basebody_Anis',
    ['DLC_2/Art/Character/PC/CH_P_EVE_Nikke_05/Materials/MI_CH_P_EVE_Nikke_05_Skin_01']=
        'MI_RV_MI_CH_P_EVE_Nikke_05_Skin_01',
}
Raven.ROWS={
    {'29','Keyhole Suit',
        'Art/Character/PC/CH_P_EVE_29/CH_P_EVE_29',
        'Art/Character/PC/CH_P_EVE_29/CH_P_EVE_29_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_29/Materials/MI_CH_P_EVE_29_BB',
        }},
    {'29_typeb','Keyhole Suit V2',
        'Art/Character/PC/CH_P_EVE_29/CH_P_EVE_29_TypeB',
        'Art/Character/PC/CH_P_EVE_29/CH_P_EVE_29_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_29/Materials/MI_CH_P_EVE_29_BB_TypeB',
        }},
    {'29_typec','Keyhole Suit V3',
        'Art/Character/PC/CH_P_EVE_29/CH_P_EVE_29_TypeC',
        'Art/Character/PC/CH_P_EVE_29/CH_P_EVE_29_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_29/Materials/MI_CH_P_EVE_29_BB_TypeC',
        }},
    {'30','Planet Diving Suit (2nd)',
        'Art/Character/PC/CH_P_EVE_30/CH_P_EVE_30',
        'Art/Character/PC/CH_P_EVE_30/CH_P_EVE_30_Physics',
        {}},
    {'30_typeb','Planet Diving Suit (2nd) V2',
        'Art/Character/PC/CH_P_EVE_30/CH_P_EVE_30_TypeB',
        'Art/Character/PC/CH_P_EVE_30/CH_P_EVE_30_Physics',
        {}},
    {'31','Cybernetic Dress',
        'Art/Character/PC/CH_P_EVE_31/CH_P_EVE_31',
        'Art/Character/PC/CH_P_EVE_31/CH_P_EVE_31_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_31/Materials/MI_CH_P_EVE_31_BB',
        }},
    {'31_typeb','Cybernetic Dress V2',
        'Art/Character/PC/CH_P_EVE_31/CH_P_EVE_31_TypeB',
        'Art/Character/PC/CH_P_EVE_31/CH_P_EVE_31_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_31/Materials/MI_CH_P_EVE_31_BB',
        }},
    {'32','Daily Knitted Dress',
        'Art/Character/PC/CH_P_EVE_32/CH_P_EVE_32',
        'Art/Character/PC/CH_P_EVE_32/CH_P_EVE_32_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
            [2]='Art/Character/PC/CH_P_EVE_32/Materials/MI_CH_P_EVE_32_Stocking',
        }},
    {'32_typeb','Daily Knitted Dress V2',
        'Art/Character/PC/CH_P_EVE_32/CH_P_EVE_32_TypeB',
        'Art/Character/PC/CH_P_EVE_32/CH_P_EVE_32_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
            [2]='Art/Character/PC/CH_P_EVE_32/Materials/MI_CH_P_EVE_32_Stocking',
        }},
    {'09_v02','Planet Diving Protection Suit (7th)',
        'Art/Character/PC/CH_P_EVE_09_V02/CH_P_EVE_09_V02',
        'Art/Character/PC/CH_P_EVE_09_V02/CH_P_EVE_09_V02_Physics',
        {
            [5]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'09_v02_typeb','Planet Diving Protection Suit (7th) V2',
        'Art/Character/PC/CH_P_EVE_09_V02/CH_P_EVE_09_V02_TypeB',
        'Art/Character/PC/CH_P_EVE_09_V02/CH_P_EVE_09_V02_Physics',
        {
            [5]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'15_v02','Orca Engineer',
        'Art/Character/PC/CH_P_EVE_15/CH_P_EVE_15_V02',
        'Art/Character/PC/CH_P_EVE_15/CH_P_EVE_15_V02_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_15/materials/CH_P_EVE_15_BB',
        }},
    {'15_v02_typeb','Orca Engineer V2',
        'Art/Character/PC/CH_P_EVE_15/CH_P_EVE_15_V02_TypeB',
        'Art/Character/PC/CH_P_EVE_15/CH_P_EVE_15_V02_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_15/materials/CH_P_EVE_15_BB',
        }},
    {'16','Black Kunoichi',
        'Art/Character/PC/CH_P_EVE_16/CH_P_EVE_16',
        'Art/Character/PC/CH_P_EVE_16/CH_P_EVE_16_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_CH_P_EVE_BB_V01',
        }},
    {'16_typeb','Black Kunoichi V2',
        'Art/Character/PC/CH_P_EVE_16/CH_P_EVE_16_TypeB',
        'Art/Character/PC/CH_P_EVE_16/CH_P_EVE_16_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_CH_P_EVE_BB_V01',
        }},
    {'09_typeb','Planet Diving Suit (7th) V2',
        'Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09_TypeB',
        'Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_09/Materials/MI_P_EVE_09_Skin',
        }},
    {'09_typec','Planet Diving Suit (7th) V2 V2',
        'Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09_TypeC',
        'Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_09/Materials/MI_P_EVE_09_Skin',
        }},
    {'22','White Full Dress',
        'Art/Character/PC/CH_P_EVE_22/CH_P_EVE_22',
        'Art/Character/PC/CH_P_EVE_22/CH_P_EVE_22_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'innersuit','Skin Suit',
        'Art/Character/PC/CH_P_EVE_InnerSuit/CH_P_EVE_InnerSuit',
        'Art/Character/PC/CH_P_EVE_InnerSuit/CH_P_EVE_InnerSuit_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_InnerSuit/Materials/MI_EVE_Costume_Temp_Inner_Skin01',
        }},
    {'23','Black Full Dress',
        'Art/Character/PC/CH_P_EVE_23/CH_P_EVE_23',
        'Art/Character/PC/CH_P_EVE_23/CH_P_EVE_23_Physics',
        {
            [4]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'18','Daily Mascot',
        'Art/Character/PC/CH_P_EVE_18/CH_P_EVE_18',
        'Art/Character/PC/CH_P_EVE_18/CH_P_EVE_18_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_18/Materials/MI_Basebody_V02_F3',
            [2]='Art/Character/PC/CH_P_EVE_18/Materials/MI_EVE_Cos_18_02',
        }},
    {'18_typeb','Daily Mascot V2',
        'Art/Character/PC/CH_P_EVE_18/CH_P_EVE_18_TypeB',
        'Art/Character/PC/CH_P_EVE_18/CH_P_EVE_18_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_18/Materials/MI_Basebody_V02_F3',
            [2]='Art/Character/PC/CH_P_EVE_18/Materials/MI_EVE_Cos_18_02_Temp01',
        }},
    {'33','Peony',
        'Art/Character/PC/CH_P_EVE_33/CH_P_EVE_33_Body',
        'Art/Character/PC/CH_P_EVE_33/CH_P_EVE_33_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_33/Materials/MI_CH_P_EVE_33_Arm',
            [4]='Art/Character/PC/CH_P_EVE_33/Materials/MI_CH_P_EVE_33_BB',
            [5]='Art/Character/PC/CH_P_EVE_33/Materials/MI_CH_P_EVE_33_Arm',
            [6]='Art/Character/PC/CH_P_EVE_33/Materials/MI_CH_P_EVE_33_Stocking',
        }},
    {'33_02','Peony V2',
        'Art/Character/PC/CH_P_EVE_33/CH_P_EVE_33_Body_02',
        'Art/Character/PC/CH_P_EVE_33/CH_P_EVE_33_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_33/Materials/MI_CH_P_EVE_33_Arm_02',
            [4]='Art/Character/PC/CH_P_EVE_33/Materials/MI_CH_P_EVE_33_BB',
            [6]='Art/Character/PC/CH_P_EVE_33/Materials/MI_CH_P_EVE_33_Stocking',
        }},
    {'34','Moutan Peony',
        'Art/Character/PC/CH_P_EVE_34/CH_P_EVE_34_body',
        'Art/Character/PC/CH_P_EVE_34/CH_P_EVE_34_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_34/Materials/MI_CH_P_EVE_34_BB',
        }},
    {'34_02','Moutan Peony V2',
        'Art/Character/PC/CH_P_EVE_34/CH_P_EVE_34_body_02',
        'Art/Character/PC/CH_P_EVE_34/CH_P_EVE_34_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'28','Holiday Rabbit',
        'Art/Character/PC/CH_P_EVE_28/CH_P_EVE_28',
        'Art/Character/PC/CH_P_EVE_28/CH_P_EVE_28_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_28/Materials/EVE_COS_28_BB',
        }},
    {'28_typeb','Holiday Rabbit V2',
        'Art/Character/PC/CH_P_EVE_28/CH_P_EVE_28_typeB',
        'Art/Character/PC/CH_P_EVE_28/CH_P_EVE_28_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_28/Materials/EVE_COS_28_BB',
        }},
    {'47','Cyber Bunny',
        'Art/Character/PC/CH_P_EVE_47/CH_P_EVE_47',
        'Art/Character/PC/CH_P_EVE_47/CH_P_EVE_47_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_47/Materials/CH_P_EVE_47_BB',
        }},
    {'48','Ocean String',
        'Art/Character/PC/CH_P_EVE_48/CH_P_EVE_48',
        'Art/Character/PC/CH_P_EVE_48/CH_P_EVE_48_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_48/Materials/MI_CH_P_EVE_48_Body',
        }},
    {'35','Black Pearl',
        'Art/Character/PC/CH_P_EVE_35/CH_P_EVE_35',
        'Art/Character/PC/CH_P_EVE_35/CH_P_EVE_35_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_35/Materials/MI_CH_P_EVE_35_BB',
        }},
    {'35_typeb','Black Pearl V2',
        'Art/Character/PC/CH_P_EVE_35/CH_P_EVE_35_TypeB',
        'Art/Character/PC/CH_P_EVE_35/CH_P_EVE_35_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_35/Materials/MI_CH_P_EVE_35_TypeB_BB',
        }},
    {'43','Blue Monsoon',
        'Art/Character/PC/CH_P_EVE_43/CH_P_EVE_43',
        'Art/Character/PC/CH_P_EVE_43/CH_P_EVE_43_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_43/Materials/MI_CH_P_EVE_43_Body',
        }},
    {'43_typeb','Blue Monsoon V2',
        'Art/Character/PC/CH_P_EVE_43/CH_P_EVE_43_TypeB',
        'Art/Character/PC/CH_P_EVE_43/CH_P_EVE_43_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_43/Materials/MI_CH_P_EVE_43_TypeB_BB',
        }},
    {'49','White Pearl',
        'Art/Character/PC/CH_P_EVE_49/CH_P_EVE_49',
        'Art/Character/PC/CH_P_EVE_49/CH_P_EVE_49_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_49/Materials/MI_CH_P_EVE_49_BB',
        }},
    {'49_typeb','White Pearl V2',
        'Art/Character/PC/CH_P_EVE_49/CH_P_EVE_49_TypeB',
        'Art/Character/PC/CH_P_EVE_49/CH_P_EVE_49_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_49/Materials/TypeB/MI_CH_P_EVE_49_TypeB_BB',
        }},
    {'27','Ocean Maid',
        'Art/Character/PC/CH_P_EVE_27/CH_P_EVE_27',
        'Art/Character/PC/CH_P_EVE_27/CH_P_EVE_27_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_27/Materials/MI_EVE_Cos_27_BB_02',
        }},
    {'27_typeb','Ocean Maid V2',
        'Art/Character/PC/CH_P_EVE_27/CH_P_EVE_27_TypeB',
        'Art/Character/PC/CH_P_EVE_27/CH_P_EVE_27_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_27/Materials/MI_EVE_Cos_27_BB_02',
        }},
    {'36','Junk Mechanic',
        'Art/Character/PC/CH_P_EVE_36/CH_P_EVE_36',
        'Art/Character/PC/CH_P_EVE_36/CH_P_EVE_36_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_36/Materials/MI_EVE_Cos_36_BB1',
        }},
    {'36_typeb','Junk Mechanic V2',
        'Art/Character/PC/CH_P_EVE_36/CH_P_EVE_36_TypeB',
        'Art/Character/PC/CH_P_EVE_36/CH_P_EVE_36_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_36/Materials/MI_EVE_Cos_36_BB1',
        }},
    {'37','Office Style',
        'Art/Character/PC/CH_P_EVE_37/CH_P_EVE_37',
        'Art/Character/PC/CH_P_EVE_37/CH_P_EVE_37_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'37_typeb','Office Style V2',
        'Art/Character/PC/CH_P_EVE_37/CH_P_EVE_37_TypeB',
        'Art/Character/PC/CH_P_EVE_37/CH_P_EVE_37_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_37/Materials/MI_CH_P_EVE_37_TypeB_BB',
        }},
    {'50','FourSeconds Everyday Wear',
        'Art/Character/PC/CH_P_EVE_50/CH_P_EVE_50',
        'Art/Character/PC/CH_P_EVE_50/CH_P_EVE_50_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_50/Materials/CH_P_EVE_50_BB',
        }},
    {'50_typeb','FourSeconds Everyday Wear V2',
        'Art/Character/PC/CH_P_EVE_50/CH_P_EVE_50_TypeB',
        'Art/Character/PC/CH_P_EVE_50/CH_P_EVE_50_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_50/Materials/CH_P_EVE_50_BB',
        }},
    {'21','Sky Ace',
        'Art/Character/PC/CH_P_EVE_21/CH_P_EVE_21',
        'Art/Character/PC/CH_P_EVE_21/CH_P_EVE_21_Physics',
        {
            [4]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'21_typeb','Sky Ace V2',
        'Art/Character/PC/CH_P_EVE_21/CH_P_EVE_21_TypeB',
        'Art/Character/PC/CH_P_EVE_21/CH_P_EVE_21_Physics',
        {
            [4]='Art/Character/PC/CH_P_EVE_21/Materials/MI_CH_P_EVE_21_TypeB_BB',
        }},
    {'39','Daily Force',
        'Art/Character/PC/CH_P_EVE_39/CH_P_EVE_39',
        'Art/Character/PC/CH_P_EVE_39/CH_P_EVE_39_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_39/Materials/MI_CH_P_EVE_39_Lower',
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'39_typeb','Daily Force V2',
        'Art/Character/PC/CH_P_EVE_39/CH_P_EVE_39_TypeB',
        'Art/Character/PC/CH_P_EVE_39/CH_P_EVE_39_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'51','FourSeconds Destroyed Denim',
        'Art/Character/PC/CH_P_EVE_51/CH_P_EVE_51',
        'Art/Character/PC/CH_P_EVE_51/CH_P_EVE_51_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'52','FourSeconds Black Denim',
        'Art/Character/PC/CH_P_EVE_52/CH_P_EVE_52',
        'Art/Character/PC/CH_P_EVE_52/CH_P_EVE_52_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_52/Materials/MI_Basebody_V02_F2',
        }},
    {'52_typeb','FourSeconds Black Denim V2',
        'Art/Character/PC/CH_P_EVE_52/CH_P_EVE_52_TypeB',
        'Art/Character/PC/CH_P_EVE_52/CH_P_EVE_52_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_52/Materials/MI_Basebody_V02_F2',
        }},
    {'17','Sporty Yellow',
        'Art/Character/PC/CH_P_EVE_17/CH_P_EVE_17',
        'Art/Character/PC/CH_P_EVE_17/CH_P_EVE_17_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'17_typeb','Sporty Yellow V2',
        'Art/Character/PC/CH_P_EVE_17/CH_P_EVE_17_TypeB',
        'Art/Character/PC/CH_P_EVE_17/CH_P_EVE_17_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'20','Black Rose',
        'Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20',
        'Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'20_typeb','Black Rose V2',
        'Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20_TypeB',
        'Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'20_typec','Black Rose V3',
        'Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20_TypeC',
        'Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'26','Red Passion',
        'Art/Character/PC/CH_P_EVE_26/CH_P_EVE_26',
        'Art/Character/PC/CH_P_EVE_26/CH_P_EVE_26_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'26_typeb','Red Passion V2',
        'Art/Character/PC/CH_P_EVE_26/CH_P_EVE_26_TypeB',
        'Art/Character/PC/CH_P_EVE_26/CH_P_EVE_26_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'19','Cybernetic Bondage',
        'Art/Character/PC/CH_P_EVE_19/CH_P_EVE_19',
        'Art/Character/PC/CH_P_EVE_19/CH_P_EVE_19_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_19/Materials/MIEVE_Cos_19_Skin',
        }},
    {'19_typeb','Cybernetic Bondage V2',
        'Art/Character/PC/CH_P_EVE_19/CH_P_EVE_19_TypeB',
        'Art/Character/PC/CH_P_EVE_19/CH_P_EVE_19_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_19/Materials/MI_CH_P_EVE_19_TypeB_BB',
        }},
    {'54','Cybernetic Bondage V3',
        'Art/Character/PC/CH_P_EVE_54/CH_P_EVE_54',
        'Art/Character/PC/CH_P_EVE_54/CH_P_EVE_54_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_54/Materials/MI_CH_P_EVE_54_Skin',
        }},
    {'24','Wasteland Adventurer',
        'Art/Character/PC/CH_P_EVE_24/CH_P_EVE_24',
        'Art/Character/PC/CH_P_EVE_24/CH_P_EVE_24_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'24_typeb','Wasteland Adventurer V2',
        'Art/Character/PC/CH_P_EVE_24/CH_P_EVE_24_TypeB',
        'Art/Character/PC/CH_P_EVE_24/CH_P_EVE_24_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'25','Motivation',
        'Art/Character/PC/CH_P_EVE_25/CH_P_EVE_25',
        'Art/Character/PC/CH_P_EVE_25/CH_P_EVE_25_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'25_typeb','Motivation V2',
        'Art/Character/PC/CH_P_EVE_25/CH_P_EVE_25_TypeB',
        'Art/Character/PC/CH_P_EVE_25/CH_P_EVE_25_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'53','Ultimate Bunny',
        'Art/Character/PC/CH_P_EVE_53/CH_P_EVE_53',
        'Art/Character/PC/CH_P_EVE_53/CH_P_EVE_53_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_53/Materials/CH_P_EVE_53_BB',
        }},
    {'53_typeb','Ultimate Bunny V2',
        'Art/Character/PC/CH_P_EVE_53/CH_P_EVE_53_TypeB',
        'Art/Character/PC/CH_P_EVE_53/CH_P_EVE_53_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_53/Materials/CH_P_EVE_53_BB',
        }},
    {'40','Cyber Magician',
        'Art/Character/PC/CH_P_EVE_40/CH_P_EVE_40',
        'Art/Character/PC/CH_P_EVE_40/CH_P_EVE_40_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
            [2]='Art/Character/PC/CH_P_EVE_40/Materials/MI_CH_P_EVE_40_Stocking',
        }},
    {'40_typeb','Cyber Magician V2',
        'Art/Character/PC/CH_P_EVE_40/CH_P_EVE_40_TypeB',
        'Art/Character/PC/CH_P_EVE_40/CH_P_EVE_40_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
            [2]='Art/Character/PC/CH_P_EVE_40/Materials/MI_CH_P_EVE_40_Stocking',
        }},
    {'40_typec','Cyber Magician V3',
        'Art/Character/PC/CH_P_EVE_40/CH_P_EVE_40_TypeC',
        'Art/Character/PC/CH_P_EVE_40/CH_P_EVE_40_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
            [2]='Art/Character/PC/CH_P_EVE_40/Materials/MI_CH_P_EVE_40_Stocking',
        }},
    {'41','Racer\'s High',
        'Art/Character/PC/CH_P_EVE_41/CH_P_EVE_41',
        'Art/Character/PC/CH_P_EVE_41/CH_P_EVE_41_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'41_typeb','Racer\'s High V2',
        'Art/Character/PC/CH_P_EVE_41/CH_P_EVE_41_TypeB',
        'Art/Character/PC/CH_P_EVE_41/CH_P_EVE_41_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'dx','Photogenic',
        'Art/Character/PC/CH_P_EVE_DX/CH_P_EVE_DX',
        'Art/Character/PC/CH_P_EVE_DX/CH_P_EVE_DX_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_DX/Materials/MI_CH_P_EVE_DX_Body',
        }},
    {'dx_typeb','Photogenic V2',
        'Art/Character/PC/CH_P_EVE_DX/CH_P_EVE_DX_TypeB',
        'Art/Character/PC/CH_P_EVE_DX/CH_P_EVE_DX_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_DX/Materials/MI_CH_P_EVE_DX_Body',
        }},
    {'42','Orca Exploration Suit',
        'Art/Character/PC/CH_P_EVE_42/CH_P_EVE_42',
        'Art/Character/PC/CH_P_EVE_42/CH_P_EVE_42_Physics',
        {
            [4]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'42_typeb','Orca Exploration Suit V2',
        'Art/Character/PC/CH_P_EVE_42/CH_P_EVE_42_TypeB',
        'Art/Character/PC/CH_P_EVE_42/CH_P_EVE_42_Physics',
        {
            [4]='Art/Character/PC/CH_P_EVE_42/materials/MI_CH_P_EVE_42_TypeB_BB',
        }},
    {'55','Prototype Neurolink Suit',
        'Art/Character/PC/CH_P_EVE_55/CH_P_EVE_55',
        'Art/Character/PC/CH_P_EVE_55/CH_P_EVE_55_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_55/Materials/CH_P_EVE_55_BB',
        }},
    {'55_typeb','Prototype Neurolink Suit V2',
        'Art/Character/PC/CH_P_EVE_55/CH_P_EVE_55_TypeB',
        'Art/Character/PC/CH_P_EVE_55/CH_P_EVE_55_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_55/Materials/CH_P_EVE_55_BB',
        }},
    {'56','Neurolink Suit',
        'Art/Character/PC/CH_P_EVE_56/CH_P_EVE_56',
        'Art/Character/PC/CH_P_EVE_56/CH_P_EVE_56_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_56/Materials/CH_P_EVE_56_UV1',
        }},
    {'57','Neurolink Skin',
        'Art/Character/PC/CH_P_EVE_57/CH_P_EVE_57',
        'Art/Character/PC/CH_P_EVE_57/CH_P_EVE_57_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_57/Materials/MI_CH_P_EVE_57_Body',
        }},
    {'57_typeb','Neurolink Skin V2',
        'Art/Character/PC/CH_P_EVE_57/CH_P_EVE_57_TypeB',
        'Art/Character/PC/CH_P_EVE_57/CH_P_EVE_57_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_57/Materials/MI_CH_P_EVE_57_Body',
        }},
    {'58','War Aegis',
        'Art/Character/PC/CH_P_EVE_58/CH_P_EVE_58',
        'Art/Character/PC/CH_P_EVE_58/CH_P_EVE_58_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'59','War Dress',
        'Art/Character/PC/CH_P_EVE_59/CH_P_EVE_59',
        'Art/Character/PC/CH_P_EVE_59/CH_P_EVE_59_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_59/Materials/MI_CH_P_EVE_59_Body',
        }},
    {'59_typeb','War Dress V2',
        'Art/Character/PC/CH_P_EVE_59/CH_P_EVE_59_TypeB',
        'Art/Character/PC/CH_P_EVE_59/CH_P_EVE_59_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_59/Materials/MI_CH_P_EVE_59_Body',
        }},
    {'61','Midsummer Alice',
        'Art/Character/PC/CH_P_EVE_61/CH_P_EVE_61',
        'Art/Character/PC/CH_P_EVE_61/CH_P_EVE_61_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_61/Materials/MI_CH_P_EVE_61_BB',
        }},
    {'60','Midsummer Redhood',
        'Art/Character/PC/CH_P_EVE_60/CH_P_EVE_60',
        'Art/Character/PC/CH_P_EVE_60/CH_P_EVE_60_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_60/Materials/MI_CH_P_EVE_60_BB',
        }},
    {'63','Wave Diver Bikini',
        'Art/Character/PC/CH_P_EVE_63/CH_P_EVE_63',
        'Art/Character/PC/CH_P_EVE_63/CH_P_EVE_63_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'62','Wave Oblique Monokini',
        'Art/Character/PC/CH_P_EVE_62/CH_P_EVE_62',
        'Art/Character/PC/CH_P_EVE_62/CH_P_EVE_62_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_62/Materials/MI_CH_P_EVE_62_BaseBody_A',
        }},
    {'10','Planet Diving Suit (Captain)',
        'Art/Character/PC/CH_P_EVE_10/CH_P_EVE_10',
        'Art/Character/PC/CH_P_EVE_10/CH_P_EVE_10_Physics',
        {}},
    {'bayonetta_01','Couture Bullet (Bayonetta)',
        'Art/Character/PC/CH_P_EVE_Bayonetta_01/CH_P_EVE_Bayonetta_01',
        'Art/Character/PC/CH_P_EVE_Bayonetta_01/CH_P_EVE_Bayonetta_01_Physics',
        {
            [4]='Art/Character/PC/CH_P_EVE_Bayonetta_01/Materials/MI_CH_P_EVE_Bayonetta_01_Skin',
        },bare=true},
    {'bayonetta_02','Couture Bullet (Nun)',
        'Art/Character/PC/CH_P_EVE_Bayonetta_02/CH_P_EVE_Bayonetta_02',
        'Art/Character/PC/CH_P_EVE_Bayonetta_02/CH_P_EVE_Bayonetta_02_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_OneMillion_01/Materials/MI_CH_P_EVE_OneMillion_01_Body',
        },bare=true},
    {'bayonetta_03','Couture Bullet (Jeanne)',
        'Art/Character/PC/CH_P_EVE_Bayonetta_03/CH_P_EVE_Bayonetta_03',
        'Art/Character/PC/CH_P_EVE_Bayonetta_03/CH_P_EVE_Bayonetta_03_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_CH_P_EVE_BB_V03_TypeA',
        },bare=true},
    {'bayonetta_04','Couture Bullet (Black Tresses)',
        'Art/Character/PC/CH_P_EVE_Bayonetta_04/CH_P_EVE_Bayonetta_04',
        'Art/Character/PC/CH_P_EVE_Bayonetta_04/CH_P_EVE_Bayonetta_04_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_Bayonetta_04/Materials/MI_CH_P_EVE_Bayonetta_04_02',
        },bare=true},
    {'45','Fluffy Bear',
        'Art/Character/PC/CH_P_EVE_45/CH_P_EVE_45',
        'Art/Character/PC/CH_P_EVE_45/CH_P_EVE_45_Physics',
        {},bare=true},
    {'45_typeb','Fluffy Bear V2',
        'Art/Character/PC/CH_P_EVE_45/CH_P_EVE_45_TypeB',
        'Art/Character/PC/CH_P_EVE_45/CH_P_EVE_45_Physics',
        {},bare=true},
    {'06','Black Wave',
        'Art/Character/PC/CH_P_EVE_06/CH_P_EVE_06_Body',
        'Art/Character/PC/CH_P_EVE_06/CH_P_EVE_06_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06',
            [1]='Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06',
            [2]='Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06_Stocking',
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_CH_P_EVE_BB_V01',
        }},
    {'06_typeb','Black Wave V2',
        'Art/Character/PC/CH_P_EVE_06/CH_P_EVE_06_TypeB',
        'Art/Character/PC/CH_P_EVE_06/CH_P_EVE_06_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06_Temp01',
            [1]='Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06_Temp01',
            [2]='Art/Character/PC/CH_P_EVE_06/Materials/MI_CH_P_EVE_06_Stocking_Temp01',
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_CH_P_EVE_BB_V01',
        }},
    {'01','Planet Diving Suit (5th)',
        'Art/Character/PC/CH_P_EVE_01/CH_P_EVE_01_Body',
        'Art/Character/PC/CH_P_EVE_01/CH_P_EVE_01_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_01/Materials/Remake/MI_CH_EVE_01_UV01',
            [2]='Art/Character/PC/CH_P_EVE_01/Materials/MI_CH_P_EVE_01_Body_Layered',
        }},
    {'christmas_01','Santa Dress',
        'Art/Character/PC/CH_P_EVE_Christmas_01/CH_P_EVE_Christmas_01',
        'Art/Character/PC/CH_P_EVE_Christmas_01/CH_P_EVE_Christmas_01_Physics',
        {
            [5]='Art/Character/PC/CH_P_EVE_Christmas_01/Materials/MI_CH_P_EVE_Christmas_01_Skin',
        }},
    {'08','Planet Diving Suit (6th) V2',
        'Art/Character/PC/CH_P_EVE_08/CH_P_EVE_08',
        'Art/Character/PC/CH_P_EVE_08/CH_P_EVE_08_PhysicsAsset',
        {
            [7]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_CH_P_EVE_BB_V01',
        }},
    {'08_typeb_orangered','Planet Diving Suit (6th) V2 V2',
        'Art/Character/PC/CH_P_EVE_08/CH_P_EVE_08_Type_B_OrangeRed',
        'Art/Character/PC/CH_P_EVE_08/CH_P_EVE_08_PhysicsAsset',
        {
            [7]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_CH_P_EVE_BB_V01',
        }},
    {'08_typec','Planet Diving Suit (6th) V2 V3',
        'Art/Character/PC/CH_P_EVE_08/CH_P_EVE_08_TypeC',
        'Art/Character/PC/CH_P_EVE_08/CH_P_EVE_08_PhysicsAsset',
        {
            [7]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_CH_P_EVE_BB_V01',
        }},
    {'04','Daily Denim',
        'Art/Character/PC/CH_P_EVE_04/CH_P_EVE_04_Body',
        'Art/Character/PC/CH_P_EVE_04/CH_P_EVE_04_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_04/Materials/MI_CH_P_EVE_04_Suit',
            [3]='Art/Character/PC/CH_P_EVE_01/Materials/MI_CH_P_EVE_01_Body_Layered',
            [4]='Art/Character/PC/CH_P_EVE_04/Materials/MI_CH_P_EVE_04_Suit',
        }},
    {'04_typeb','Daily Denim V2',
        'Art/Character/PC/CH_P_EVE_04/CH_P_EVE_04_TypeB',
        'Art/Character/PC/CH_P_EVE_04/CH_P_EVE_04_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_04/Materials/MI_CH_P_EVE_04_TypeB_Suit',
            [3]='Art/Character/PC/CH_P_EVE_01/Materials/MI_CH_P_EVE_01_Body_Layered',
            [4]='Art/Character/PC/CH_P_EVE_04/Materials/MI_CH_P_EVE_04_TypeB_Suit',
        }},
    {'09','Planet Diving Suit (7th)',
        'Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09',
        'Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_09/Materials/MI_P_EVE_09_Skin',
        }},
    {'02','Daily Biker',
        'Art/Character/PC/CH_P_EVE_02/CH_P_EVE_02_Body',
        'Art/Character/PC/CH_P_EVE_02/CH_P_EVE_02_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_01/Materials/MI_CH_P_EVE_01_Body_Layered',
        }},
    {'02_typeb','Daily Biker V2',
        'Art/Character/PC/CH_P_EVE_02/CH_P_EVE_02_TypeB',
        'Art/Character/PC/CH_P_EVE_02/CH_P_EVE_02_Physics',
        {}},
    {'nier_01','YoRHa No.2 Type B Uniform',
        'DLC_1/Art/Character/PC/CH_P_EVE_Nier_01/CH_P_EVE_Nier_01',
        'DLC_1/Art/Character/PC/CH_P_EVE_Nier_01/CH_P_EVE_Nier_01_Physics',
        {
            [0]='DLC_1/Art/Character/PC/CH_P_EVE_Nier_01/Materials/MI_CH_P_EVE_Nier_01_BB',
        }},
    {'nier_02','YoRHa Uniform 1',
        'DLC_1/Art/Character/PC/CH_P_EVE_Nier_02/CH_P_EVE_Nier_02',
        'DLC_1/Art/Character/PC/CH_P_EVE_Nier_02/CH_P_EVE_Nier_02_Physics',
        {
            [0]='DLC_1/Art/Character/PC/CH_P_EVE_Nier_02/Materials/MI_CH_P_EVE_Nier_02_Body',
        }},
    {'nier_03','YoRHa Unofficial Ceremonial Attire',
        'DLC_1/Art/Character/PC/CH_P_EVE_Nier_03/CH_P_EVE_Nier_03',
        'DLC_1/Art/Character/PC/CH_P_EVE_Nier_03/CH_P_EVE_Nier_03_Physics',
        {
            [8]='DLC_1/Art/Character/PC/CH_P_EVE_Nier_03/Materials/MI_CH_P_EVE_Nier_03_Body',
        }},
    {'nier_04','YoRHa Type A No.2 Uniform',
        'DLC_1/Art/Character/PC/CH_P_EVE_Nier_04/CH_P_EVE_Nier_04',
        'DLC_1/Art/Character/PC/CH_P_EVE_Nier_04/CH_P_EVE_Nier_04_Physics',
        {
            [3]='DLC_1/Art/Character/PC/CH_P_EVE_Nier_04/Materials/MI_CH_P_EVE_A2_SKIN01',
            [4]='DLC_1/Art/Character/PC/CH_P_EVE_Nier_04/Materials/MI_CH_P_EVE_A2_SKIN02',
        }},
    {'nikke_01','Wandering Swordfighter Outfit',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_01/CH_P_EVE_Nikke_01',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_01/CH_P_EVE_Nikke_01_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_CH_P_EVE_BB_V03_TypeA',
        }},
    {'nikke_02','Elegant Dress',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_02/CH_P_EVE_Nikke_02',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_02/CH_P_EVE_Nikke_02_Physics',
        {
            [1]='DLC_2/Art/Character/PC/CH_P_EVE_Nikke_02/Materials/MI_CH_P_EVE_Nikke_02_UV01',
            [2]='DLC_2/Art/Character/PC/CH_P_EVE_Nikke_02/Materials/MI_CH_P_EVE_Nikke_02_UV03',
            [3]='DLC_2/Art/Character/PC/CH_P_EVE_Nikke_02/Materials/MI_CH_P_EVE_Nikke_02_BB',
        }},
    {'nikke_03','Elysion Combat Uniform',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_03/CH_P_EVE_Nikke_03',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_03/CH_P_EVE_Nikke_03_Physics',
        {
            [3]='DLC_2/Art/Character/PC/CH_P_EVE_Nikke_03/Materials/MICH_P_EVE_Nikke_03_Body',
        }},
    {'nikke_04','Never Look Back',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_04/CH_P_EVE_Nikke_04',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_04/CH_P_EVE_Nikke_04_Physics',
        {
            [2]='DLC_2/Art/Character/PC/CH_P_EVE_Nikke_04/Materials/MI_Basebody_Anis',
            [4]='DLC_2/Art/Character/PC/CH_P_EVE_Nikke_04/Materials/MI_Basebody_Anis',
        }},
    {'nikke_05','Missing Link',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_05/CH_P_EVE_Nikke_05',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_05/CH_P_EVE_Nikke_05_Physics',
        {
            [3]='DLC_2/Art/Character/PC/CH_P_EVE_Nikke_05/Materials/MI_CH_P_EVE_Nikke_05_Skin_01',
        }},
    {'nikke_06','Cooling Suit',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_06/CH_P_EVE_Nikke_06',
        'DLC_2/Art/Character/PC/CH_P_EVE_Nikke_06/CH_P_EVE_Nikke_06_Physics',
        {}},
    {'onemillion_01','BS_OneMillion_01_Name',
        'Art/Character/PC/CH_P_EVE_OneMillion_01/CH_P_EVE_OneMillion_01',
        'Art/Character/PC/CH_P_EVE_OneMillion_01/CH_P_EVE_OneMillion_01_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_OneMillion_01/Materials/MI_CH_P_EVE_OneMillion_01_Body',
        }},
    {'royalguard_01','Royal Guard Suit',
        'Art/Character/PC/CH_P_EVE_RoyalGuard_01/CH_P_EVE_RoyalGuard_01',
        'Art/Character/PC/CH_P_EVE_RoyalGuard_01/CH_P_EVE_RoyalGuard_01_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_RoyalGuard_01/Materials/MI_CH_P_EVE_RoyalGuard_01_Skin',
        }},
    {'05','Daily Sailor',
        'Art/Character/PC/CH_P_EVE_05/CH_P_EVE_05_Body',
        'Art/Character/PC/CH_P_EVE_05/CH_P_EVE_05_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'05_typeb','Daily Sailor V2',
        'Art/Character/PC/CH_P_EVE_05/CH_P_EVE_05_TypeB',
        'Art/Character/PC/CH_P_EVE_05/CH_P_EVE_05_Physics',
        {
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'46','Silver Kunoichi',
        'Art/Character/PC/CH_P_EVE_46/CH_P_EVE_46',
        'Art/Character/PC/CH_P_EVE_46/CH_P_EVE_46_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_46/Materials/CH_P_EVE_46_M01',
        }},
    {'46_typeb','Silver Kunoichi V2',
        'Art/Character/PC/CH_P_EVE_46/CH_P_EVE_46_TypeB',
        'Art/Character/PC/CH_P_EVE_46/CH_P_EVE_46_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_46/Materials/CH_P_EVE_46_TypeB_M01',
        }},
    {'07','Punk Top',
        'Art/Character/PC/CH_P_EVE_07/CH_P_EVE_07',
        'Art/Character/PC/CH_P_EVE_07/CH_P_EVE_07_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_07/Materials/MI_P_EVE_07_Knee',
            [1]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'07_typeb','Punk Top V2',
        'Art/Character/PC/CH_P_EVE_07/CH_P_EVE_07_Type_B',
        'Art/Character/PC/CH_P_EVE_07/CH_P_EVE_07_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_07/Materials/MI_P_EVE_07_Knee',
            [1]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F1',
        }},
    {'14_1','Prototype Planet Diving Suit',
        'Art/Character/PC/CH_P_EVE_14/CH_P_EVE_14_1',
        'Art/Character/PC/CH_P_EVE_14/CH_P_EVE_14_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'14_1_typeb','Prototype Planet Diving Suit V2',
        'Art/Character/PC/CH_P_EVE_14/CH_P_EVE_14_1_TypeB',
        'Art/Character/PC/CH_P_EVE_14/CH_P_EVE_14_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'14','Planet Diving Suit (3rd)',
        'Art/Character/PC/CH_P_EVE_14/CH_P_EVE_14',
        'Art/Character/PC/CH_P_EVE_14/CH_P_EVE_14_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'14_typeb','Planet Diving Suit (3rd) V2',
        'Art/Character/PC/CH_P_EVE_14/CH_P_EVE_14_TypeB',
        'Art/Character/PC/CH_P_EVE_14/CH_P_EVE_14_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'iberiscos','Gothic Rose',
        'Art/Character/PC/CH_P_EVE_IberisCostume/CH_P_EVE_IberisCos',
        'Art/Character/PC/CH_P_EVE_IberisCostume/CH_P_EVE_IberisCostume_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_IberisCostume/Materials/MI_CH_NPC_Iberis_Upper',
            [1]='Art/Character/PC/CH_P_EVE_IberisCostume/Materials/MI_CH_NPC_Iberis_Lace',
            [2]='Art/Character/PC/CH_P_EVE_IberisCostume/Materials/MI_CH_NPC_Iberis_Lower',
            [3]='Art/Character/PC/CH_P_EVE_ReferenceBody/Materials/MI_Basebody_V02_F2',
        }},
    {'03','Daily Rider',
        'Art/Character/PC/CH_P_EVE_03/CH_P_EVE_03_Body',
        'Art/Character/PC/CH_P_EVE_03/CH_P_EVE_03_Physics',
        {
            [0]='Art/Character/PC/CH_P_EVE_01/Materials/MI_CH_P_EVE_01_Body_Layered',
        }},
    {'01_typeb','Planet Diving Suit (5th) V2',
        'Art/Character/PC/CH_P_EVE_01/CH_P_EVE_01_TypeB',
        'Art/Character/PC/CH_P_EVE_01/CH_P_EVE_01_Physics',
        {
            [2]='Art/Character/PC/CH_P_EVE_01/Materials/MI_CH_P_EVE_01_Body_Layered',
        }},
    {'innersuit1','Golden Skin Suit',
        'Art/Character/PC/CH_P_EVE_InnerSuit/CH_P_EVE_InnerSuit1',
        'Art/Character/PC/CH_P_EVE_InnerSuit/CH_P_EVE_InnerSuit_Physics',
        {
            [1]='Art/Character/PC/CH_P_EVE_InnerSuit/Materials/MI_EVE_Costume_Temp_Inner_Skin01',
        }},
}
return Raven
