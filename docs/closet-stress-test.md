# Stellar Closet stress test: bug log

DekCNS off (mods.txt `DekCNS : 0`, `enabled.txt` renamed `enabled.txt.closet-test-off`) for every run.

| # | Found | Where | What | State |
|---|-------|-------|------|-------|
| 1 | 2026-12-08, launch after 4f1c45b15 | lobby, 1 s in | EXCEPTION_ACCESS_VIOLATION reading 0xffffffffffffffff (UE4CC-...1B132CF4...); the next 3 launches were fine | not reproduced |
| 2 | 2026-12-08, Nexus (SeducivePenguin) | Nano Suit list | after the cursor passes over SB's Stargazer Suit ("Star Gazer"), the preview stops following the highlighted row; avoiding it keeps every other preview working | to reproduce |
| 3 | 2026-12-08, game check 4f1c45b15 | Nano Suit search | letters typed right after '/' were lost (the Custom list's refill took the focus); box drew over the tabs | fixed 783c1d250, 5b07f20c8 |
| 4 | 2026-12-08, selftest all (seed 1796789267) | world, case 72 | NvCloth_x64+349ae null read (0x8) 2.5 s after wearing Amaid_cns_921 + AiK_HeadAcc_Bunnys2_9642 with toggle 1 off and three colour roles on; the next launch crashed restoring the same look. Wearing each step by hand (suit, headwear, toggle, colours) did not crash | not reproduced; closet files reset, backup in the session scratchpad |
| 5 | 2026-12-08, selftest all | catalogue | Comrades' (ADAM) outfits were in the self-test's EVE list and refused by Dress ("is for ADAM") | fixed: selftest lists EVE's outfits only |
| 6 | 2026-12-08, code check | Colour & options page | every body pack lists all four roles; Secondary, Accent and Glow often reach no slot on the look, so moving them does nothing. Glow writes only to an emissive that already glows | fixing |
