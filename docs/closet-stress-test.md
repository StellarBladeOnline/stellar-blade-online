# Stellar Closet stress test: bug log

DekCNS off (mods.txt `DekCNS : 0`, `enabled.txt` renamed `enabled.txt.closet-test-off`) for every run.

| # | Found | Where | What | State |
|---|-------|-------|------|-------|
| 1 | 2026-12-08, launch after 4f1c45b15 | lobby, 1 s in | EXCEPTION_ACCESS_VIOLATION reading 0xffffffffffffffff (UE4CC-...1B132CF4...); the next 3 launches were fine | not reproduced |
| 2 | 2026-12-08, Nexus (SeducivePenguin) | Nano Suit list | after the cursor passes over SB's Stargazer Suit ("Star Gazer"), the preview stops following the highlighted row; avoiding it keeps every other preview working | to reproduce |
| 3 | 2026-12-08, game check 4f1c45b15 | Nano Suit search | letters typed right after '/' were lost (the Custom list's refill took the focus); box drew over the tabs | fixed 783c1d250, 5b07f20c8 |
