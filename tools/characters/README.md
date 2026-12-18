# Character rebuild tools

The mod does not run these scripts. They rebuild an SB character's body and face on EVE's skeleton
(`/Game/Art/Character/PC/CH_P_EVE_01/CH_P_EVE_01_Skeleton`) so that the `characters` module can put them on EVE's
pawn, where EVE's AnimBP and moves drive them. The output is the optional pak `zSBO_Characters_P`. Nothing the scripts
read or write goes into this repository: the inputs are exports of your own game files and the outputs stay in the
work folder you name.

## What each script does

| Script | What it does |
| --- | --- |
| `blender/rebind.py` | Blender 5.x, background. Builds an armature with EVE's bone names, parents and local rotations. By default (`--rest eve`) her meshes are first posed onto EVE's rest directions with her own bone lengths; `--rest kaya` keeps her joint positions instead. Moves the weights by bone name through the map, copies EVE's breast and hip spring weights onto the body, keeps materials, shape keys and vertex colours. With `--hair`, cuts the hair slot out of the body and rebinds it on an SB hair rig (see below). A map with `seam` closes the shading seam where the face meets the body (`seam.py`, see below; `--face-normal` and `--body-normal` give the two skins' normal maps). Writes `<asset>.fbx` per mesh, `manifest.json` and `rebind.log`. Without `--face` it rebuilds the body alone (Hazel's head is the helmet of her body). Exits 1 when its self-check fails |
| `bonemaps/scavenger.json` | The bone map of SB's scavenger skeleton (`CH_NPC_ScavengerFemale_A_Skeleton`: Hazel, Olivia, Kara), by the place of the skin each bone carries along its limb segment. Its `about` field gives the measures behind each target |
| `bonemaps/iberis.json` | Iberis: the body slots of her merged mesh `CH_NPC_Iberis` (her head slots are cut out of the glb first) and Lily's face `CH_NPC_01_Face_JALI2` on the same armature with Iberis's own eye, lash, tearline and teeth materials. Run with `--face` set to Lily's face glb |
| `bonemaps/lily_base.json` | The bone map of Lily's skeleton (`CH_NPC_01_Skeleton`), the `base` of her seven outfit maps `bonemaps/lily*.json`. Each outfit is a row of its own. Her hair is cut once from the Off-duty body (`bonemaps/lily_hair.json`): every outfit build writes a hair mesh, only the Off-duty one is cooked and every Lily row wears it |
| `bonemaps/<id>.json` | One file per character: the family map it builds on (`base`, its bones and drop under the character's own), output asset names and folder, material slots in order, bones to drop, bones EVE lacks or that must follow another EVE bone and the EVE bone (or bones, with shares) that gets their weight, the slot that goes rigid on one bone, the slots, bones and zones the joint zones leave alone (`joints`), the weight smoothing, the neck seam band, the face and body skin slots of the top seam (`seam`), the spring weight settings. A body with a skirt adds `chains`, `to_nearest_chain` and the body's `post_process_anim` (see below) |
| `bonemaps/joint_zones.json` | The joint zones of `--joints eve`, for any character: each zone's joint, its end joints, its main bones, its sizes in cm, the EVE body its weights come from and its diffusion time; the slots of `CH_P_EVE_08` that count as skin and the EVE spring and Kawaii bones no weight may land on |
| `bonemaps/<id>_hair.json` | The hair mesh: its asset name, the body slot it comes from, its material slot, the SB hair rig's skeleton, the socket and relative rotation the hair rows of `EquipmentTable` use on `SBHair` (all 14 `Hair_*_Part1` rows: `Bip001-Head`, position 0, rotation -90, 0, -90; no row wears `EVE_HR_Nier_03`), the rig's AnimBP class, the rig root for her head bone and one rig chain per hair chain of hers, or `weights_from` for a hair without strand bones |
| `bonemaps/<id>_face.json` | A game face that is already on EVE's skeleton, refit by `neckfit.py`: its asset name, output folder, UV set count, material slots in the game face's order and the `neck_refit` band in cm. `scarlet_face.json` refits `CH_M_NA_961_Facial` for the body `CH_P_EVE_Nikke_01` |
| `neckfit.py` | Blender 5.x, background. For a game face already on EVE's skeleton worn on a body it was not made for. Moves the face's lowest open ring onto the ring of the face the body was made for (`--target`), measured where the face lands when master-posed on the body. With the same vertex count on both rings each vertex goes to the target vertex nearest in angle, else to the target ring at its own angle. The vertices within the map's band above the ring follow with a smoothstep fade, their custom normals turned with the surface. Bones, ref pose, weights, UVs, colours and slots stay the game's. The morph deltas come from the game face's render data (`--sbav`, see below). The FBX tangent layers carry the game face's tangents (see below). Writes the FBX, `face.bind.npy` and `manifest.json` for `import_cook.py`. Exits 1 when the gap stays over 0.01 cm or a vertex past the band moves. With plain Python, `--map` prints the plan without writing and `--check` measures a face glb (a re-extracted one too): the gap both ways and, with `--orig`, the largest move of a vertex past the band |
| `neckband.py` | Blender 5.x, background. For SB's suits worn over a character's hidden body on the menu stage. EVE's suits start their skin on the lowest ring of EVE's face, which draws her neck. A character whose face ends higher (Lily: 2.5 to 4.1 cm) shows no neck there. The band is cut from the body's skin slot: from the ring the face sits on down to the ring of body vertices nearest EVE's face ring as it lands on the body, found ring by ring from the face. Its lower ring goes onto EVE's ring with `neckfit.py`'s ring move (1.5 cm fade). UVs, colours and the slot stay the body's. The normals turn with the surface. The tangents stay the body's as stored (Unreal draws them so, square to the normal or not), turned with the normal where the band moves. The weights blend from the body's top ring (the face ring's) to EVE's ring (`Bip001-Neck` alone, as on every suit tried): with the body's own weights the lower seam opens by 0.5 to 0.8 cm in `posetest.py`'s head turn. Writes `<asset>.fbx` (`SBO_<name>_Neck`), `<asset>.bind.npy`, `<asset>.log` and its part in `manifest.json`, next to the parts already there. Exits 1 when a seam stays over 0.01 cm at rest or opens 0.05 cm in the head turn. With plain Python, `--check` prints the face ring's height over EVE's ring and the band's plan, or with `--band` the seams of a band glb (a re-extracted one too) |
| `seam.py` | The shading seam on the face's lowest skin ring, where the face meets the body. Shading normal = the normal map texel at UV0 in the vertex frame, as Unreal draws it (tangent, binormal sign, normal). `rebind.py`'s seam step turns the custom normals of the face's and the body's skin vertices on the ring so both meet at their mean, faded to nothing over 1.5 cm on each skin, then measures again on the tangents `sbfbx_5` writes (Blender's MikkT on the last UV layer) until the angle is under 0.01 degree. Unreal 4.26 keeps a skeletal mesh's normal and tangent as int8 per axis, which alone parts the frames by up to 0.64 degree on Lily. So each ring normal then takes the int8 direction near it that keeps the stored frames of its spot together. It fails over 0.5 degree (as written or as stored), for a ring spot with no body vertex or for a normal turned outside the ring and its fade zone. With plain Python, `--check` measures a face and a body from glb (a re-extracted one) or FBX files (a build's: the normals, tangents and binormals Unreal imports, also measured with the int8 frames Unreal keeps) and exits 1 over 0.5 degree. eve-extract's glb writes w = 1 on every vertex and reads an int8 k as (k + 0.5) / 127.5 (0.33 degree off at the median). So the FBX check is the exact one: a glb check reads more than the game draws. `--patch` writes a cooked glb's copy with the normals and tangents of a rebuilt FBX of that mesh (vertices matched by place, UV0 and slot), so `neckband.py` can cut a band from a body built but not cooked yet |
| `skinbake.py` | Plain Python. For SB's suits worn on Lily's body on the menu stage: bakes her own skin into the UV layout of each EVE skin texture the census lists. Each EVE skin MI then gets one MaterialInstanceConstant per group of her rows (rows whose neck bands meet a suit alike), with the EVE MI as parent: the suit keeps its stockings, skin cut, masks and glow, the MIC sets her family's values, the baked maps and her subsurface profile. Three other skin masters name their parameters otherwise. On `MA_HumanSkin_Ver01` (CH_P_EVE_47, 53) her normal map goes into `BakedNormal`, her NC_E into `DMSE` and `FlattenNormal` is 0; the stocking mask `MaskTexture` stays the suit's. On `MA_Skin_NPC` (CH_P_EVE_27, DX) `Specular` and `SSS_Intensity` take the suit's value times her `BaseSpecularValue` or `BaseSSS` over EVE's plain skin's. Her ORSS alpha there is scaled to the suit's level (median against EVE's plain skin). On `MA_Skin_Masking` (the inner suit's hands) there is no ORSS or NC_E: roughness and specular stay the suit's maps. A name such an EVE MI sets that the table does not cover fails the run. Where one mesh gives a left and a right triangle one UV place (CH_P_EVE_47's legs), the one whose UV keeps EVE's turn (w = 1, the side the texture is drawn for) is baked, then the lower y: her skin of that one leg shows on both legs as SB draws them, with no switch from one of her legs to the other. The log counts them: on 47 the kept one lies on the side y < 0 for 7370 of its 7371 twins. A texture no suit of which meets the band ring logs no seam. EVE's skin is landed on her joints as the stage master-poses a suit and matched to the closest point of her rows' skin (normals within 72 degrees, same side, within 4 cm; a match on an open edge of her skin is none; her nipple holes are closed first, the open end of a tube such as her right wrist is not). A point with no match takes its mirror twin's. A landmark warp (navel, nipples, collarbones, knees, left elbow, wrists) moves EVE's skin in 3D first, then the matches on her skin onto her landmarks. Where she has no skin at all (feet, ankles, buttocks, groin) `--fill eve` re-tones EVE's texel to her skin per hole, `--fill spread` takes her nearest baked skin. The plan's `lily.extra` names meshes on her UV layout that have that skin (`CH_NPC_Kaya_Body` slot `MI_CH_NPC_Kaya_Baseskin`, `CH_NPC_01_Destroyed_Upper1` slot `MI_CH_NPC_01_Destroyed_Skin`). The bake uses their geometry only and reads none of their textures. Each is landed on her joints and pinned on her rows (a vertex whose UV falls on her rows takes her point there; the others follow within 6 cm). Its pelvis and buttock skin off her rows' UV joins her surface. Triangles over her crotch paint (her base colour under L* 30) stay out. No hole fan closes the gap they leave: only her rows' own holes (her nipples) get one. A match on the extra skin, or on her rows within 4 cm of it, follows the vertex normals: it is the point whose interpolated normal line passes through EVE's point. Neighbouring triangles of Kaya's skin fold by 10 degrees at the median and by 28 degrees at p90. Her rows fold where they meet them. The closest points of skin 3 to 4 cm off pile up on those folds and stretch her texels into streaks. The one marked `feet` is posed per layout onto EVE's feet with 5 numbers (foot flex, toe flex, length, width, yaw on its Foot and Toe0 weights) and its toe islands are moved tip to tip. EVE's foot skin left without a match takes it. A foot whose check fails (toe tips off their own islands, a toe island's area ratio outside 0.6 to 1.7, turned triangles over 4 % of the foot or 12 % of the toes, match p95 over 2 cm) keeps `--fill eve`. Where two sources of her texels meet inside one EVE island, her texels jump from one to the other: her surface and the mirror twin (her mirrored left forearm against her own right wrist on CH_P_EVE_63), either one and the posed foot, two UV islands of the posed foot (the toe bases). Her maps there cross fade with their mirror image across that border over 32 texels at 4096 (about 1.2 cm), half and half at the border. On the texels along the UV seams of the texture's meshes it is zero and it rises over 4 texels, so both sides of such a seam keep what they read. The manifest lists per texture the pose, the toe moves and the check of each foot. Base colour from her full skin `CH_NPC_01_DX_Skin_A`; ORSS with EVE's occlusion and her other channels; NC_E from her family's mask; EVE's normal map. The ORSS is one map per EVE texture and ORSS source for all the groups (`T_SBO_<base colour>_ORSS`): the groups' maps differ only at the neck ring, by 10/255 at most. It is their mean. Its ring texels are pinned to the mean of the groups' band values. Base colour, normal and NC_E stay per group. An NC_E map that holds only the family's mask (no glow on the MI, no texel of EVE's paint) is 1024 texels wide, or the unit's size when that is smaller. On a glowing MI or a painted texture it keeps EVE's size. Suit paint on EVE's skin texture stays EVE's: texels over dE2000 5 from the plain EVE skin of the layout, in the plain tone the texture matches best (V02_F1 or V02_F2), after a smooth tone change of the skin-like texels is taken out. Gaps of skin up to 2 texels inside paint (a stocking's weave) count as paint. A skin painted on its own layout in a tone no plain skin has (under 1 % of its texels within dE2000 4 of a plain tone, the same UV as the plain reference at under 5 % of the shared spots: the inner suit's hands) has no plain skin to compare: it is baked whole. Where no plain skin lies within 2 cm in 3D, the plain texel at the same UV counts where the layouts agree around it. A base colour whose EVE texture is DXT5 keeps EVE's alpha texel for texel and is cooked DXT5: CH_P_EVE_55 and CH_P_EVE_61 are masked and cut their skin with it. Within 3 cm of the band's lower ring the matches move to the band's own spots on her body, the maps blend to the family's and the normal map turns so the shading normal meets the band's. The ring texels are pinned to the band's values, those on their island's border too. A suit vertex within 0.05 cm of the band's lower ring counts as on it, the distance at which `skincheck.py` pairs a seam's vertices. Where her UV seam splits a spot of the ring (two band vertices at one place), the pin is the mean of both. A suit that SB itself draws past 6.09 degrees at the ring (EVE's face on it) and whose ring texels the other suits cannot share within 5.84 degrees gets a normal map of its own, with its own ring turn and pins (CH_P_EVE_07, 11, 26, 40). For that mesh each EVE MI it wears gets a MIC of its own, the same but that map, keyed `<mesh object path>|<EVE MI object path>` in the Lua map. TypeB copies whose maps come out equal share one. Every other suit is held within 5.84 degrees on the shared map. Writes the maps at the EVE textures' sizes (16 texels of dilation at the size written) and `manifest.json`: per EVE MI and group the MIC with its parent, values and textures, per map its game path, the groups that use it and the settings of the EVE texture it replaces, the MIs left out and why, per group the Lua map, per painted texture its paint share per texel (`<out>/paint/<texture>.png`, 8 bits) for `skincheck.py`, per texture the source of each texel (`<out>/source/<texture>.png`: 0 the fill, 1 her surface, 2 the mirror twin, 3 plus the rank of its UV island on the posed foot, 255 off any island) for its tone step check. Maps with the same bytes and the same import settings (format, sRGB, compression, LOD group, LOD bias) are written once. Exits 1 when its self-check fails: a covered texel without a rule, a landmark off by 0.01 cm, the navel or a nipple found again 0.3 cm away, a region's mean off her source by dE2000 0.5, a row's band ring against a suit's beyond SB's own face to suit seam (colour dE2000 p50 0.42 and max 1.55, NC_E 0.01, shading normal 6.09 degrees), suit paint lost. The shared ORSS against each group's band at the ring is logged per group. A texture over 0.01 goes on the manifest's `doubtful` list for the game test and fails nothing. The plan's `cloth` list names cloth base colour textures that paint skin (lane c2: the bikini, stockings, Raven's costume), each with its MIs, their meshes and slots and the MI's own skin mask if it has one. After the plain units they take her skin where they paint it. The mask per MI is its own mask when that holds 95 % of the grown colour mask on its slots, else the grown colour mask: texels where the paint test finds no paint and the raw dE2000 is under 10, grown at 1024 through neighbours under dE2000 2 with a hue (20 degrees) and chroma (half) gate. It keeps texels with plain skin within 3 cm, closes 2 texel gaps at 4096 and includes skin hidden under other cloth. Her colour is the group's plain bake of the run read at the match, times the cloth's tone field T = blur(cloth) / blur(EVE plain) (8 texels at 4096, clamped 0.25 to 4), blended in by the 4 to 6 ramp of the tone-corrected difference. Only the base colour changes. The map keeps the cloth's size, settings and bytes outside the change (DXT5 alpha too). The groups share it when their maps come out equal. Each cloth MI with changed skin gets one MIC per group: parent the cloth MI, its base colour parameters by exact ParameterInfo (Raven's is a layer parameter), her profile where the MI overrides one, the Lua key the cloth MI's object path. A mask review sheet per texture goes to `<out>/masks`. The self-check fails a cloth texel changed outside the skin and a region whose map over T is off her plain bake by dE2000 0.5. `--sheet` renders a contact sheet of suits worn with the baked maps, her band and face |
| `skincheck.py` | Plain Python. The shared visual check of a skin `skinbake.py` baked: every check of the bake runs it, no other renderer or audit script. It loads `skinbake.py` for the landing on her joints, the rasteriser and the colour maths. Each suit is worn on the joints of the group's first row with that row's band and face. Each slot shows the MIC the manifest's Lua map of the group gives it (the key `<mesh object path>|<material object path>` first, then the material object path), so the check sees what the game applies. A cloth MIC's base colour is read under its master's name for it (`Basecolor` on most cloth masters). EVE's texel of a cloth slot is the cloth texture its cloth MIC replaces, else the material's own base colour (not a `PM_Diffuse` fabric tile). A slot without a key shows EVE's own material. 20 views: the whole figure from 8 sides, the neck front and back, both wrists, both hands' fingers, both ankles, both feet from above, the pelvis front and back. A group's second row gets the two neck views and its band seams. Flags, on triangles some view shows: EVE tone (a skin triangle whose colour is EVE's texel, where EVE's texel is skin and lies over dE2000 2 from the median of her rows' own skin; skin is every texel of a plain EVE skin MI of the plan, which `skinbake.py` bakes whole, or on a painted MI a texel whose share in the unit's paint map from `skinbake.py` is under 0.5 (with no paint map, a texel within dE2000 6 of the slot's EVE median); a census skin slot without a Lua key counts whole), painted skin of a cloth slot left EVE's, bake streaks (texels of a baked base colour whose detail runs one way, structure tensor coherence over 0.8 where EVE's texture stays under 0.6, dense over 60 % of the 65 texel square around them: one crease line of her skin does not count), tone steps (across the borders between the sources in the bake's source map from `skinbake.py`, away from EVE's paint, the means of each source's texels within 16 texels at 4096 differ by over dE2000 1.55 and by over EVE's own difference plus 1), seams at material borders and UV seams against SB's own face to suit seam, cracks (vertices on one spot of EVE that part by over 0.1 cm on her joints; a gap her pose opens between two parts is none) and DXT5 alpha flips. Writes per suit and group a sheet PNG and a JSON, per group `check__<group>.tsv` with the suits sorted by flagged area. The band to face seam is one line per row. Exits 1 on an EVE tone, painted or streak patch of 1 cm2 or more, a tone step line of 1 cm or more, a seam over its limit, a crack or alpha flips over 0.01 % of the cut texels. Exits 2 on an input error: a missing glb, census triangles or MIC texture, a key the plan, manifest or glb lacks, a plan or manifest that is no JSON object, a Lua value that names no MIC, a source map whose size is not its slot's base colour's and EVE's. With `--meshes` a census mesh without a glb is listed as `no game file`. `--control-eve` shows EVE's own skin in place of the bake: the EVE-tone rule must then flag it whole |
| `evenormals.py` | Plain Python. Writes a copy of a `skinbake.py` manifest whose skin MICs name EVE's own normal maps: each BaseNormal or BakedNormal that names a baked normal map gets the map's `source`, the game texture the bake started from. The cooked MIC imports that game path, as it does for MicroNormal. The normal maps no MIC names any more leave the manifest, so `import_cook.py` neither imports nor cooks them and the pak is smaller. A map given to `--keep` stays. MIC paths, the Lua map and the other maps do not change, so `skins.lua` stays the same. Exits 2 when a `--keep` path is not a baked normal map or a source lies under SBO's folder |
| `unreal/import_cook.py` | Run with plain Python. Makes a content-only Unreal 4.26 project named `SB` when the folder has none, imports the FBX files on a stand-in of EVE's skeleton into the map's folder, then cooks that folder for `LinuxNoEditor` from an empty output folder. A part with `post_process_anim` gets a stand-in AnimBP at that game path, named as the mesh's `PostProcessAnimBlueprint`; the stand-in is never cooked. Several `--manifest` go into one import and one cook. A skin manifest (`skinbake.py`'s) imports each baked map as a Texture2D with the size, format, sRGB, compression, LOD group and LOD bias of the EVE texture it replaces, then makes each MIC with the EVE MI as parent and only parameter values (see below). It needs `--masters`, the eve-extract json of the masters the EVE MIs chain to. A cloth MIC (`skinbake.py`'s cloth mode) has its cloth MI as parent, sets the base colour by the cloth MI's exact ParameterInfo and her profile only where the cloth MI overrides one. Raven's base colour is a layer parameter: `--masters` then holds that cloth MI's json too, which lists its cached layer parameters. A master's one null referenced texture gets an empty texture sample in its place in the stand-in. Before Unreal runs, the plan fails on a parameter of a skin MIC that is not global, a name not in its master's runtime list (a layer parameter: not among its cloth MI's), a master with two null referenced textures, a PNG whose hash or size is not the manifest's, a DXT5 map without alpha under 255 (Unreal would cook DXT1). A cook whose log does not end in `Success - 0 error(s)`, or that writes a package no manifest makes, stops the run |
| `unreal/refpatch.py` | Called by `import_cook.py` after the cook. Writes the manifest's local bone transforms into each cooked mesh's RefSkeleton. Unreal's import turns some spine and head bones by up to 1.6 degrees and drops the scale of 16 EVE helper bones |
| `pack.py` | Packs the cooked `/Game/Art/Character/SBO/` folder into `zSBO_Characters_P` with retoc. Nothing outside that folder goes in. With `--install`, copies its three files into `SB/Content/Paks/~mods` (refused while the game runs) |
| `bonetree.py` | Writes `mod/StellarBladeOnline/Scripts/core/eve_bones.lua`, the BoneTree slots `core/skeleton_size.lua` sets to AnimationScaled, from the eve-extract json of EVE's skeleton |
| `height.py` | Measures a character's standing height in cm from the eve-extract glb exports of her body and face, in the body's bind pose: the top of the head above the lowest foot vertex. The face is master-posed on the body as `Mesh_Face` is in game. Hair slots (material name with `hair`) and vertices on hair or ponytail bones are left out. Prints the head's distance from the feet and each knee's bend, to check that the bind pose stands upright. The heights in `characters/roster.lua` (`height_cm`) come from it |
| `posetest.py` | Blender 5.x, background. Drives a rebuilt body and face and EVE's worn body and face with the same poses (arms overhead, arm forward with the elbow bent, wrist bent, deep crouch, running stride, sprint stride with both knees bent 120 degrees, knee raised 90 degrees with the knee at 90, walking stride, torso twist, head turn), the way Unreal 4.26 applies AnimationScaled. Prints per body region the edge stretch of both (max and p99), the stretch of the skin ring around each knee and elbow (p99 and max) and its volume loss, the joint errors, the neck seam gap and the gap between vertices that share a spot in the bind. Exits 1 when the character's p99 stretch is more than EVE's plus 10 points in a region or in a knee or elbow ring, its joint volume loss more than EVE's plus 5 points, a joint is off by 0.1 cm or more, or the seam or a split vertex opens by 0.05 cm or more. A build without a face has no seam to check. With `--face <glb>` a game face is worn as it is on such a build, master-posed as `Mesh_Face` is in game (the body's bone of the same name, else the face's own ref under its parent): its rest is where it lands on her body. The rest pose also prints how far that is from the face's bind. The max column is printed for the record |
| `motion.py` | Blender 5.x, background. For a rebuilt hair or body and the AnimBP that moves it (the hair rig's, or the body's `post_process_anim`), from the eve-extract json of that AnimBP and of its `KawaiiLimitsData` assets: per Kawaii node whose root is in the mesh, the bone the chain hangs from (marked when it moves with the legs), the part's weight on the moved bones, the chain length, and the rest distance of each moved bone to the node's capsule and sphere limits, with how many touch a leg capsule (within 0.5 cm). With `--ref <glb>` the game mesh of that AnimBP is printed the same way. With `--poses` each mesh also takes `posetest.py`'s walking and running strides (thighs and calves only; the chain bones keep their rest locals) and the table lists, per node with a leg capsule, how many moved bones then touch a leg capsule and the deepest one: the bones the Kawaii node pushes out. Exits 1 when a moved bone of a node that carries weight rests more than 2.5 cm inside a limit (SB's own worst case on the Nier_03 hair rig) |
| `verify.py` | Reads the meshes back from the pak with eve-extract and checks them against the manifest and against the game's own skeleton each mesh is on. For a mesh with morphs it reads its render data and the game mesh's with eve-extract's `avatar` mode: every morph delta of every render vertex must stay within 0.01 cm of the game render vertex it comes from. The bones of a map's `lengths` (the manifest's `lengths`) must have that length in the pak. With a skin manifest it reads each MIC and map back: a MIC must have no permutation of its own (no static permutation flag, static parameter, inline shader map or base property override), its parent, its profile with the override, exactly the manifest's values, only names of its master's runtime list, each role of its master set under the master's name (`skinbake.py`'s table: `BakedNormal` and `DMSE` on `MA_HumanSkin_Ver01`), none of the suit's own features (stockings, skin cut, glow, blood), the master's referenced textures and an export bundle under 32 KB (SB's smallest MI with one is 74 KB). A cloth MIC (`skinbake.py`'s cloth mode) holds its base colour under the manifest's ParameterInfo: Raven's layer parameter must be among the cached layer parameters of the cloth MI, read from the game's paks in the same run. It has the profile override only where its manifest entry has one. A map its size, format, mips, sRGB, compression, LOD group and LOD bias. Its first mip in the package must be its LOD bias (SB's own textures keep as many top mips out of the package as their LOD bias: CH_P_EVE_32_Lower_ORM has bias 3 and first mip 3). Every import must be in the game or in the pak. The pak holds every SBO character: run it once per character's manifest |

## How a mesh is rebuilt

- Bones: every bone of EVE's two bodies `CH_P_EVE_08` and `CH_P_EVE_01_Body`, every bone a weight uses, and their
  parents. With all of EVE's body bones the sockets, IK and prop bones the game uses on EVE exist on the character.
- Rotation and scale of each bone: `CH_P_EVE_08`'s mesh ref pose when the bone is in it, else the skeleton's.
- Translation of each bone, in this order: `Root` and the 8 breast bones whose retargeting mode is `Skeleton` keep EVE's
  translation. With `--rest eve`, a `Bip001` bone gets her length from its EVE parent along the direction of the
  skeleton's ref translation. EVE's moves scale that translation to the mesh's length, so each joint lands where her
  skin was bound. A map's `lengths` (`--rest eve` only) sets another length for a `Bip001` bone, in cm or as
  `{"ratio": x}` of hers: the segment from its parent's joint to it. Kaya's thighs are 37.9 cm and her calves 33.4 cm
  (EVE's thigh to calf ratio, her leg length kept). The bones under it follow, the EVE offsets of her limb scaled by the
  new length. With `--rest kaya`, a bone that also exists in the character's rig, or that the map names for one
  of her bones, sits at her world position. A bone with no offset in EVE keeps none. Any other bone keeps EVE's offset
  times the ratio of her limb length to EVE's.
- With `--rest eve`, her body, face and hair are posed onto the new joints before the bind, with her own weights. Each
  `Bip001` bone of hers turns so its segment points along the new one: with one child, the smallest turn on top of her
  parent's; with more, the best fit over all children. Her twist bones take the share of the next joint's twist that
  matches their place along the limb. `Bip001`, the head and the feet only move: the face keeps its look, the soles
  stay flat and the hair mesh is unchanged. A segment that the map's `lengths` changes stretches her skin along it
  before the turn: the skin on her thigh bone and its twist bones by 37.9 / 39.4, the knee shape moving with the joint. Shape keys and custom normals follow the pose. The log gives each bone's
  turn and the edge length change of the posed meshes; `rest.json` holds each bone's turn and move.
- Vertex positions come from the glb bytes. Blender's glb importer moves the vertices of joints with a scale (the
  elbow and knee helpers) and of mirrored joints, so the script writes the bind positions back.
- Spring weights: EVE's reference body is moved onto the new joints, each vertex by its own bones' offsets. A vertex
  of the character that already carries weight on the spine, pelvis or thighs gets the `Ab-L/R-Breast` and
  `Ab-L/R-Hip-Reg` weights of its nearest EVE vertices (inverse distance over 8 neighbours, faded out between 5 and
  10 cm). Vertices on the map's `joints.keep_vertices_on` bones (straps, bags) get none. A spring bone of one side skips a vertex that has more than 0.05 weight on the other side's bones. Its other
  weights shrink by the same amount.
- Joint zones (`--joints eve`, the default, with `bonemaps/joint_zones.json`): near the knees, hips, ankles, shoulders,
  elbows and wrists her body skin takes EVE's own skin weights, which bring EVE's knee and elbow helper bones with
  them. EVE's body (`CH_P_EVE_01_Body` or the skin slots of `CH_P_EVE_08`, per zone) is first moved onto the new
  joints: each vertex follows its Bip001 bones. A Bip001 bone with one Bip001 child is also stretched along its
  segment, so EVE's child joint lands on hers. Each of her vertices then takes the weights at the nearest point of that body
  (barycentric over the triangle), among triangles that face her vertex's way (normals within 72 degrees) and lie on
  her vertex's side. A vertex is in a zone by its weight share on the zone's main bones (0.3 to 0.7) and by its
  distance to the joint, measured along the limb: full EVE weights up to `full_cm`, her own weights again at
  `fade_cm`. The EVE weights and the blend are then spread over her skin by heat diffusion (`diffuse_cm2`, a blur of
  about the square root of 2 t cm whatever her mesh density). Nothing spreads between a left node and a right node.
  A zone's `exclude` bones keep her own weights on skin that holds more than 0.05 of them (the shoulder zone stops at
  the neck). Each zone vertex and the vertex at its mirror place (within 0.05 cm, all vertices of its spot) then both
  take the mean of the two, bone sides swapped, so both sides bend alike. Her breast and hip spring weights (the map's
  spring groups) get back the exact weight they had before the zones. EVE's spring and Kawaii bones of the zone table
  carry no weight. The map's
  `joints` lists the slots the zones skip, the bones whose vertices keep their own weights (the belt straps) and the
  zones that stay off (`zones_off`, by their names in the zone table, `X` for both sides). Its `from` gives a zone
  another EVE body than the zone table's (Kaya: `{"X knee": "eve-body"}`). The log gives each zone's
  vertex count, the distance from her skin to EVE's and the left/right weight difference.
  `--joints kaya` keeps her own weights everywhere.
- Smoothing (map `smooth`): each body and face vertex moves its weights toward its neighbours' mean, for the given
  number of passes. A vertex with more than half its weight on `chains` bones keeps its weights. It spreads sharp weight steps that tear the skin in deep bends. Vertices at one spot (the UV and
  normal splits of the mesh) are smoothed as one vertex, so they keep equal weights and no hole opens between them.
  With `keep_near_face_cm`, body vertices within that distance of a face vertex keep their own weights. Smoothing
  mixes her neck bones further there; a face border on those blended weights then drifts from the body in a head turn
  (Roxanne's collar rim: 0.0509 cm with 10 passes, 0.0492 cm with this rule at 2 cm).
- Neck seam (map `neck_seam`): a face vertex within `full_cm` of the body takes the weights of its nearest body vertex,
  blended back to its own weights at `fade_cm`. The face border and the body's neck then move as one.
- Top seam (map `seam`, `seam.py`): on the face's lowest skin ring the shading normal (normal map at UV0 in the vertex frame)
  of the face's skin and of the body's skin slot meet at their mean. The custom normals turn, faded to nothing over 1.5 cm
  on each skin. Each ring normal then snaps to an int8 direction, as Unreal stores it. Positions, weights, UVs and every
  normal past the fade stay as they were.
- At most 8 influences per vertex, each vertex summing to 1. Unreal 4.26 draws up to 8 with the default GPU skin
  shader (`GpuSkinVertexFactory.ush`). `CH_P_EVE_01_Body` and `CH_P_EVE_08` use 8 in the game. A weight beyond the
  8 largest goes to the nearest of the 8 bones above it in EVE's skeleton. The log gives the weight lost by the cap,
  and the self-check fails above 5 % on a vertex. The FBX is written by the patched exporter `sbfbx_5`,
  which restores the mirror of EVE's right breast chain in the bind pose.

- Skirt chains (map `chains`, `{her first bone: [EVE chain root, bone count]}`): her chain from that bone down is laid
  on the first bones of an EVE chain the way a hair chain is laid on a rig chain (below): the EVE bones sit at equal arc
  lengths on her posed joints, her bone's weight goes to them by the share of her span each covers. Where an EVE chain
  bone has a spring or accessory child beside the next link (`Ab-X-SkirtE-02`, `Ab-R-SkirtQ-01`), the link is the
  child with the root's name and another number. Her chain is posed
  with the bone it hangs from. Bones of `to_nearest_chain` (ribbons) follow the chain bone nearest to their joint. Such a bone hung under
  her chain's last bone ends the chain there (Iberis's cloth ribbons under her front skirt). The
  body's `post_process_anim` names the suit AnimBP of the game that moves those chains: `CH_P_EVE_50` is worn that way,
  its mesh names `CH_P_EVE_50_AnimBP`. EVE's clips have no track on those bones (Walk, proto_sprint_L and
  proto_Add_BasePose read), so they keep the worn mesh's ref pose (UE 4.26 `BoneContainer.cpp:64`, `BonePose.h:266-270`).
  The manifest marks them `chain`; `posetest.py` keeps the mesh's translation on them.
- A chain may be written as `{"to": EVE chain root, "bones": count}` with options. `share` (a number, or `[top, bottom]`
  from her chain's first joint to its end, read at the middle of each of her bones) sends that part of her chain's
  weight to the chain and the rest to the EVE bone `rest`. Smoothing keeps those vertices as it keeps a chain's.
  Mother Sphere's front panel: `[0, 0.35]` on the thigh-hung `Ab-X-SkirtD-01`, the rest on `Bip001-Pelvis`. A ribbon of
  `to_nearest_chain` whose nearest bone is on such a chain takes the chain's share at its end, the rest on `rest`, so it
  moves with the hem it hangs from (Iberis's cloth ribbons under her front panel).
  `offset_cm` moves the chain bones after the first by that vector (UE cm, body space) at rest. The skin keeps its place.
  The simulated bones then start where the map wants them against the suit AnimBP's leg capsules (`motion.py`). Ribbons
  of `to_nearest_chain` still follow the chain bone nearest to their joint before the offset.

## How the hair is rebuilt (`--hair`)

- The hair map's slot leaves the body. The body keeps its other slots in order. `from` may list several body slots
  (Roxanne: her hair and her hoses); the hair map's `slots` then name them in body order.
- The hair goes into the hair component's space: the rebuilt `Bip001-Head` frame turned by the rotation of the
  `Hair_*_Part1` equipment rows (`RelativeRotation` on `SBHair`). The mod sets that rotation and a zero
  `RelativeLocation` on `SBHair`.
- Bones: every bone of the rig's skeleton, with its names, parents, local rotations and scales. The rig chain mapped to
  one of her chains (by position, in the map) lies on her strand: its bones sit at equal arc lengths from her chain's
  first joint to its last one. Every other bone keeps the rig's local offset.
- Weights: her root bone's weight goes to the rig root. A weight on her chain bone goes to the rig bones by the share
  of her bone's span (from its joint to the next one) that each rig bone covers. Her last bone goes to the last rig
  bone.
- A chain may be written as `{"to": rig chain root}` with options. `own_length: true` keeps the rig chain's bone lengths
  from her first joint: the part of her strand past the rig chain's end goes to its last bone and moves rigid with it
  (Mother Sphere's 40 cm front locks on the 17-18 cm `Ab-Side-L-A` and `Ab-Side-R-A`). `also: {"to": rig chain root,
  "share": s}` lays a second rig chain at its own lengths on the top of her strand: share `s` of the weight in its span
  goes to it, the rest to the first chain (Mother Sphere's long side strands: 0.4 of their top 22 cm on the Side chains,
  which take a larger share of a head turn than the Long chains). With `"whole": true` in `also` the second chain is
  laid at equal arc lengths on all of her strand instead. Its root bone gets no weight: the span of that bone stays on
  the first chain. Below it the second chain takes share `s` (Rael's 60 cm ponytail: 0.4 on `Ab-Side-L-D-01`).
- A hair with no strand bones of its own (Kara's: every vertex on her head bone) names the rig's own mesh in the hair
  map's `weights_from` and is run with `--hair-mesh <the rig mesh glb>`. A vertex held by her root bone alone then
  takes the weights of the nearest vertices of that mesh (inverse distance over `neighbours`, 8). The map's `fit`
  (3 x 4, component space, cm) first moves the rig mesh and its ref pose onto her hair. The rig bones then sit where
  that moved ref pose has them. Rig bones the mesh lacks keep the skeleton's offsets and get no weight. With
  `root_from_mesh` in `weights_from`, the rig root also takes the turn of the rig mesh's ref pose instead of the
  skeleton's. Kawaii limits driven by the root then sit on her head where they sit on the rig mesh
  (`EVE_HR_01`: its mesh and its skeleton turn `Root` 90 degrees apart).
- The rig's AnimBP then simulates her strands. No AnimBP is cooked: the mesh is worn with the game's own class.

## Commands

```
blender -b --factory-startup --python-exit-code 1 -P tools/characters/blender/rebind.py -- \
  --body CH_NPC_Kaya_Body.glb --face CH_NPC_Kaya_Facial.glb --eve-skeleton CH_P_EVE_01_Skeleton.json \
  --eve-body CH_P_EVE_08.glb --eve-ref CH_P_EVE_01_Body.glb --map tools/characters/bonemaps/kaya.json \
  --sbfbx <folder that holds sbfbx_5/io_scene_fbx> --out <work>/build/kaya \
  --hair tools/characters/bonemaps/kaya_hair.json --hair-skeleton EVE_HR_Nier_03_Skeleton.json --joints eve
blender -b --factory-startup --python-exit-code 1 -P tools/characters/posetest.py -- --build <work>/build/kaya \
  --eve-skeleton CH_P_EVE_01_Skeleton.json --eve-body CH_P_EVE_08.glb --eve-face CH_P_EVE_Face_Jali3.glb --out <work>/posetest.txt
blender -b --factory-startup --python-exit-code 1 -P tools/characters/motion.py -- --build <work>/build/kaya --part hair \
  --anim EVE_HR_Nier_03_AnimBP.json --limits <folder of KawaiiLimitsData_*.json> --ref EVE_HR_Nier_03.glb --out <work>/motion-hair.txt
python3 -I tools/characters/unreal/import_cook.py --engine ~/UE_4.26 --project <work>/ue/SB --manifest <work>/build/kaya/manifest.json
python3 -I tools/characters/unreal/import_cook.py --engine ~/UE_4.26 --project <work>/ue/SB --manifest <work>/build/lily/manifest.json \
  --manifest <work>/build/necks/manifest.json --manifest <work>/bake/manifest.json --masters <folder of master json> --work <work>/cook
python3 -I tools/characters/pack.py --cooked <work>/ue/SB/Saved/Cooked/LinuxNoEditor --retoc <retoc> --work <work> --out <work>/out
python3 -I tools/characters/verify.py --manifest <work>/build/kaya/manifest.json --pak <work>/out --paks <game>/SB/Content/Paks \
  --eve-extract <eve-extract> --usmap <Mappings.usmap> --oodle <liboodle-data-shared.so> --retoc <retoc> \
  --cooked <work>/ue/SB/Saved/Cooked/LinuxNoEditor --pak-index <list of the game's pak files> --work <work>/verify
python3 -I tools/characters/pack.py --install --out <work>/out
blender -b --factory-startup --python-exit-code 1 -P tools/characters/neckfit.py -- --face CH_M_NA_961_Facial.glb \
  --target CH_P_EVE_Face_Jali3.glb --body CH_P_EVE_Nikke_01.glb --map tools/characters/bonemaps/scarlet_face.json \
  --sbav CH_M_NA_961_Facial.sbav \
  --sbfbx <folder that holds sbfbx_5/io_scene_fbx> --out <work>/build/scarlet
python3 -I tools/characters/neckfit.py --check --face <re-extracted SBO_Scarlet_Face.glb> --body CH_P_EVE_Nikke_01.glb \
  --orig CH_M_NA_961_Facial.glb --band 2
blender -b --factory-startup --python-exit-code 1 -P tools/characters/neckband.py -- --body SBO_Lily_Artemis_Body.glb \
  --face SBO_Lily_Artemis_Face.glb --target CH_P_EVE_Face_Jali3.glb --map tools/characters/bonemaps/lily.json \
  --sbfbx <folder that holds sbfbx_5/io_scene_fbx> --out <work>/build/necks
python3 -I tools/characters/neckband.py --check --body SBO_Lily_Artemis_Body.glb --face SBO_Lily_Artemis_Face.glb \
  --target CH_P_EVE_Face_Jali3.glb [--band <re-extracted SBO_Lily_Artemis_Neck.glb>]
blender -b --factory-startup --python-exit-code 1 -P tools/characters/blender/rebind.py -- \
  --body CH_NPC_01_Body.glb --face CH_NPC_01_Face_JALI2.glb --eve-skeleton CH_P_EVE_01_Skeleton.json \
  --eve-body CH_P_EVE_08.glb --eve-ref CH_P_EVE_01_Body.glb --map tools/characters/bonemaps/lily.json \
  --sbfbx <folder that holds sbfbx_5/io_scene_fbx> --out <work>/build/lily \
  --hair tools/characters/bonemaps/lily_hair.json --hair-skeleton EVE_HR_05_Skeleton.json --joints eve \
  --face-normal CH_NPC_Lilly_01_Head_N.png --body-normal CH_NPC_Lilly_01_Skin_N.png
python3 -I tools/characters/seam.py --check --face <work>/build/lily/SBO_Lily_Artemis_Face.fbx \
  --body <work>/build/lily/SBO_Lily_Artemis_Body.fbx --face-normal CH_NPC_Lilly_01_Head_N.png --body-normal CH_NPC_Lilly_01_Skin_N.png \
  [--face-slot MI_NPC_Lilly_Head] [--body-slot MI_NPC_Lilly_Body_01]
python3 -I tools/characters/seam.py --patch --glb <re-extracted SBO_Lily_Artemis_Body.glb> \
  --fbx <work>/build/lily/SBO_Lily_Artemis_Body.fbx --out <work>/SBO_Lily_Artemis_Body.glb
python3 -I tools/characters/height.py --body SBO_Kaya_Body.glb --face SBO_Kaya_Face.glb
python3 -I tools/characters/skinbake.py --plan <work>/plan.json --out <work>/bake [--fill eve|spread] [--ss 4] [--only <EVE base colour name>...]
python3 -I tools/characters/skinbake.py --sheet --plan <work>/plan.json --out <work>/bake --png <work>/sheet-lily.png --group lily \
  --suits CH_P_EVE_63.glb CH_P_EVE_43.glb
python3 -I tools/characters/skincheck.py --plan <work>/plan.json --bake <work>/bake --tri <census tri folder> --out <work>/check \
  --group lily --suits CH_P_EVE_63.glb CH_P_EVE_06_Body.glb [--size 384] [--control-eve]
python3 -I tools/characters/skincheck.py --plan <work>/plan.json --bake <work>/bake --tri <census tri folder> --out <work>/check \
  --group lily --meshes <census meshes.txt>
python3 -I tools/characters/evenormals.py --manifest <work>/bake/manifest.json --out <work>/build/skin.json [--keep <map path>...]
python3 -I tools/characters/bonetree.py --skeleton CH_P_EVE_01_Skeleton.json --out mod/StellarBladeOnline/Scripts/core/eve_bones.lua
```

The glb and JSON inputs are eve-extract exports of the game's paks (`export` and `json` modes), the `.sbav` its `avatar`
mode. Run the heavy steps
under `nice -n 10 taskset -c 3-7,11-15`. `import_cook.py` stops when another Unreal editor runs or less than 6 GB of
memory is free. It runs the editor headless only and kills it once a step is done, because the editor hangs at exit.

## What the project and the pak hold

The Unreal project keeps stand-ins at the game's paths: each skeleton a mesh is on (made again on every run from the
first FBX on it) and one empty material instance per material path of the map. Its `DefaultGame.ini`, written on every
run, never cooks `/Game/Art/Character/PC`, `/Game/Art/Character/NPC` or a stand-in's folder, so the pak holds only the
rebuilt meshes. They reference the game's own skeleton and
materials by path. The cook is tagged (no `-unversioned`), as for the Matrix XIII cook.

For a skin manifest the stand-ins are each master (a Material with the game master's shading model, usage flags and
one texture sample per texture it references, in its order), each EVE skin MI (a MIC under its master's stand-in),
each game texture a MIC or a master names and the subsurface profile. A MIC made under them carries the game master's
`CachedReferencedTextures`. It sets no static parameter and no base property override, so the cook gives it no
permutation of its own: in game it draws with the EVE MI's shaders, stockings, skin cut and masks included. The maps
are imported with deferred compression and compressed once when saved. The cook writes their streamed mips into
`.ubulk` files, which `pack.py` takes with the rest of the folder.

## Tangents in the FBX

`sbfbx_5` computes tangents for each UV layer in turn and then writes the last layer's tangents into every tangent
layer (`export_fbx_bin.py` 1336-1356). SB faces keep data in UV1 to UV3 that is constant over areas, so those
tangents are noise. Measured on the cooked faces against the game's tangents: Kaya's face 94 degrees off at the
median, Scarlet's 75 before `neckfit.py` wrote the game's own. On Scarlet's face Unreal also split vertices by them
and the split copies lost their morph deltas (1771 vertices off by up to 2.1 cm). `neckfit.py` puts the game's
tangent of each vertex in every tangent layer: 0.4 degrees at the median. `rebind.py` still writes the noisy tangents.

## Morph deltas of vertices at one spot

SB's faces have vertices at one spot that differ by UV or normal, on seams such as the mouth's lip and interior. In
the game's render data each of them carries the morph delta of that spot. eve-extract's glb export keeps the delta on
one of them and gives the others none: on CH_M_NA_961_Facial 640 vertices of the glb are off from the render data by
up to 2.46 cm (jaw_open, swish and puff on the mouth seam), measured with CUE4Parse and with eve-extract's `avatar`
mode. A face built from the glb tears its mouth seam on expressions. `neckfit.py` therefore takes every shape key's
deltas from the `.sbav` of the same game mesh: each glb vertex reads the render vertex at its spot with its UV0 and
the nearest normal. It fails when the glb's deltas of vertices alone at their spot differ from the render data by more
than 0.001 cm (they differ by 0.00002 cm on Scarlet's face). `verify.py` checks the cooked mesh against the game
mesh's render data the same way. A check by position alone cannot see the fault: each vertex finds a vertex at its
spot with its delta. `rebind.py` still takes the glb's deltas: the faces it built fail that check.
