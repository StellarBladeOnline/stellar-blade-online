# Stellar Closet stress test: bug log

DekCNS off (mods.txt `DekCNS : 0`, `enabled.txt` renamed `enabled.txt.closet-test-off`) for every run.

| # | Found | Where | What | State |
|---|-------|-------|------|-------|
| 1 | 2026-12-08, launch after 4f1c45b15 | lobby, 1 s in | EXCEPTION_ACCESS_VIOLATION reading 0xffffffffffffffff (UE4CC-...1B132CF4...); the next 3 launches were fine | not reproduced |
| 2 | 2026-12-08, Nexus (SeducivePenguin) | Nano Suit list | after the cursor passes over SB's Stargazer Suit ("Star Gazer"), the preview stops following the highlighted row; avoiding it keeps every other preview working | to reproduce |
| 3 | 2026-12-08, game check 4f1c45b15 | Nano Suit search | letters typed right after '/' were lost (the Custom list's refill took the focus); box drew over the tabs | fixed 783c1d250, 5b07f20c8 |
| 4 | 2026-12-08, selftest all (seed 1796789267) | world, case 72 | NvCloth_x64+349ae null read (0x8) 2.5 s after wearing Amaid_cns_921 + AiK_HeadAcc_Bunnys2_9642 with toggle 1 off and three colour roles on; the next launch crashed restoring the same look. Wearing each step by hand (suit, headwear, toggle, colours) did not crash | the same NvCloth null read at every world load that restored it (4 boots), so a saved crashing look crashed every boot. Fixed for the boot loop: sbo-closet-restoring.txt guard (the next boot keeps SB's own look, checked in game). Amaid itself still crashes NvCloth: cause in the pack's cloth or the wear's timing, not found |
| 5 | 2026-12-08, selftest all | catalogue | Comrades' (ADAM) outfits were in the self-test's EVE list and refused by Dress ("is for ADAM") | fixed: selftest lists EVE's outfits only |
| 6 | 2026-12-08, code check | Colour & options page | every body pack lists all four roles; Secondary, Accent and Glow often reach no slot on the look, so moving them does nothing. Glow writes only to an emissive that already glows | fixed: the page lists only roles the studio's paint reached (checked in game: AiK Ocean Maid shows Primary, Secondary, Accent, no Glow) |
| 7 | 2026-12-08, game check | Colour page on SB's own suit row | over our page SB previewed its first row (Skin Suit), not the row the page was opened on, so the palette showed on the wrong suit | fixed a6f4024f6 (checked in game on Raven Suit) |
| 8 | 2026-12-08, game check | Weapons page | the studio shows the grey Skin Suit; the picked weapon draws small and folded at her hip (2B's Blade) or not at all (AiK Lightsaber); the turntable logged nothing | diagnostics added (turntable lines); to fix |
| 9 | 2026-12-08, code check | Body tab | sliders list every morph on the body mesh, face-animation names too (jaw_open), which move nothing visible | to check in game |
