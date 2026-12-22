-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Stellar Closet inside SB's Equipment page: our rows (closet/equip/rows.lua) in SB's Nano Suit and Earring lists and
-- the comrades' Clothes lists (Lily's, Adam's, the Drone's),
-- display only. Each tick on an open list (STATE) it appends copies of SB's row object (BP_EquipInvenData_C) with
-- DataIndex -1 after SB's rows. It adds them again once after SB rebuilds the list (Y sort, an equip, LB/RB, a
-- reopen). SB equips by the selected index into its native array. Its equip, favourite and hover ignore an index
-- past its native count [V pass2 0x141dcbd40, 0x141dcd260, 0x141dcb850]: rows after SB's never change what SB does.
-- Every widget is read again from the live pause menu at each call. A list, row or master that SB freed is never read
-- (U.valid then the full name). Our rows are kept by full name. The Hair Salon is not a list: closet/equip/salon.lua.
--
-- o: {master=fn -> widget|nil, rows=fn(kind, owned) -> Rows.list result, icon=fn(row) -> IconAssetPath string|nil
--     (nil keeps the icon copied from SB's row), placeholder=fn(row) -> IconAssetPath|nil (the row's icon until its
--     turn: its slot's glyph), hiding=fn -> bool (our sub-page hides SB's list), room=fn -> bool (the closet pass so far
--     leaves room for an icon read; none: always), log}
-- Lazy icons: a row's icon (closet/equip/icons.lua's row: file checks, PNG imports, a pack
-- image's framing) is read only for the rows drawn and AHEAD rows past the last drawn one, at the fill and at each
-- change of the drawn entries (a scroll). A drawn row that got its icon late has its entries made again.
-- owned: the set of ItemAlias names of SB's own rows read this tick.
-- List.new(o) -> {row_class, tick, hovered, under, native, worn_alias, own_at, own_selected,
-- sort_index, mark, aim, refresh, select_id, forget, stop}: see each function.
-- World comrades check of 111755e4: on a comrade's Clothes list the comrade's closet outfit is the worn one, as
-- the Hair Salon's closet hair (closet/equip/salon.lua aim and mark): our row of it carries the Equiped badge, SB's
-- badge goes off (given back when the closet outfit comes off), the list opens on our row. EVE's Nano Suit list keeps
-- SB's badge: SB's suit stays worn under the closet outfit there. The drawn entries are made again
-- (RegenerateAllEntries) when a mark changed a row, so the badge moves at once.
--
-- Facts:
--   The list: WB_GameMenu_Master > WB_Equip_Set > WB_Equip_Inven > ListView_Inven,
--     read only by those names: our own WB_Equip_InvenList_C copies (Task 8) are never read.
--   BP_EquipInvenData_C's 15 props; a copy made by StaticConstructObject(class, list), its props
--     copied, DataIndex -1, then AddItem drew it after SB's rows.
--   STATE: WB_Equip_Inven Collapsed on the grid, SelfHitTestInvisible on a list; gone on the Hair Salon.
--   SortIndex: an int of WB_Equip_Inven that SB's sort writes by name before its UpdateSort event (FUN_141dca650,
--     called by FUN_141dcda10, the UI_FaceButton_Top handler's step) [V Ghidra 29 Nov 2026].
--   KIND: SlotType 1 NanoSuit, 6 Acc (Face Decorations), 7 EarRing, 8 Drone, 9 Lily, 10 Adam; WB_Equip_LookButton1
--     NanoSuit, 2 Acc, 3 EarRing, 4 Drone, 5 Lily, 6 Adam, 7 Hair (the Hair Salon). FUN_141dcffd0 binds each LookButton with FUN_141dd08a0's
--     fourth argument as that SlotType (LookButton5, 9; LookButton2, 6) [V Ghidra 30 Nov 2026]
--     [V log 2026-11-30 13:56:24: SlotType 9, LookButton 5]. The last focused LookButton lags one open behind,
--     so SB's first row's SlotType answers first and the button answers only for an empty list.
--   HOVER: keys and pad move the selection (BP_GetSelectedItem, GetIndexForItem), the mouse only the hovered entry
--     (GetDisplayedEntryWidgets, IsHovered, UserObjectListEntryLibrary.GetListItemObject).
--   DETAIL: SB's WB_DetailSelect shows nothing useful on a DataIndex -1 row. On ours its
--     Text_ItemName gets the row's text and its Text_Desc the pack's name (WB_DetailSelect > ... > Text_ItemName and
--     VB_Description > ... > Text_Desc) through closet/equip/detail.lua; a panel SB hid is shown
--     (SelfHitTestInvisible). SB's other lines there stay from its last row: VB_Skill, SB_Option and WB_EnhanceLevel
--     in VerticalBox_235, and their Arabic layout's VB_Skill_ar, SB_Option_Ar and WB_EnhanceLevel_ar
--     (measured in game): hidden while ours shows, given back on SB's rows. On an SB row
--     SB's texts go back (SB sets the visibility for its row); off the list and
--     on stop its visibility too.
--   NAMES: SB's own rows (owned suits, DataIndex 44-47) and its detail title (Text_ItemName, Text_ItemName_Ar) read
--     the wrapped key <Item_BS_Bayonetta_01_Name> [game logs 1 Dec 2026, probe4 15:10:18, pad 15:40:27]. The exe has
--     no Item_BS_Bayonetta string [V Ghidra 1 Dec 2026]. Such a key gets its string table entry, else its words
--     (closet/equip/names.lua), written on SB's list data and title only (display only). The list draws its entries
--     again by UListViewBase.RegenerateAllEntries (name string 0x1461ebc38 [V Ghidra 1 Dec 2026]; closet/equip/
--     region_list.lua calls it too). A drawn entry that still shows a key (the face accessory list, 1 Dec 2026) gets
--     the words on its own text block. A list of no closet kind (an Exospine or Gear list) gets its detail title named
--     too.
local U=require('core.unreal')
local Widget=require('closet.equip.widget')
local Fits=require('closet.fits')
local Detail=require('closet.equip.detail')
local Layout=require('closet.equip.layout')
local Names=require('closet.equip.names')
local Comrades=require('closet.equip.comrades')
local Debug=require('closet.debug')
local Pace=require('closet.pace')
local List={}

List.PROPS={'ItemName','Rarity','Equiped','ShowCount','Count','IconAssetPath','SlotType','DataIndex','EnhanceLevel',
    'RedDotState','ItemAlias','StoreCount','ChargeCount','OverrideHide','bFavorites'}
List.MARK=-1 -- Our rows' DataIndex.
List.BY_SLOT={[1]='suit',[6]='face',[7]='earring'} -- SlotType -> kind [V FUN_141dcffd0].
List.SLOT={suit=1,face=6,earring=7}
List.BUTTONS={[1]='suit',[2]='face',[3]='earring'} -- WB_Equip_LookButtonN -> kind; LookButton7 the salon.
-- The comrades' lists (closet/equip/comrades.lua): Lily 9 and 5, Adam 10 and 6, the Drone 8 and 4 [V FUN_141dcffd0].
for _,k in ipairs(Comrades.KINDS) do
    local c=Comrades[k]
    List.BY_SLOT[c.slot],List.SLOT[k],List.BUTTONS[c.button]=k,c.slot,k
end
List.TITLES={'Text_ItemName','Text_ItemName_Ar'} -- SB's detail title blocks that read a raw key [game logs 1 Dec].
-- SB's detail description block (it read <Item_FaceAccessory_Bayonetta_002_Content>) and its Arabic layout's twin
-- [V log 16:31:03, WB_DetailSelect tree: VB_Description_ar > ScrollBox_Desc_ar > Text_Desc_ar].
List.DESCS={'Text_Desc','Text_Desc_ar'}
List.NAME_SLICE=25 -- SB rows whose names a pass over the same rows reads (about 100 rows: all in 4 passes).
-- Measured in game (list 20-55 ms at an open and at SB's sort, every row's ItemName read): on new rows, only the
-- rows not read before in this list, at most NAME_NEW a pass; the slices read the rest in turn.
List.NAME_NEW=30
List.AHEAD=12 -- Rows past the last drawn entry whose icons load: one page ahead (SB's list draws about 9).
-- Measured in game (17-21 ms passes as a list opened, an icon read on top of the open's reads; one preview picture
-- import is 10-13 ms and cannot be split): the first icon read of a call waits for a pass with room (o.room: the closet
-- pass so far under closet/wiring.lua's ROOM), List.ROOM_WAIT calls in a row at most, so a busy list still gets them.
List.ROOM_WAIT=30
-- Rows a fill adds a step (the first Nano Suit open's fill took 106 ms in one pass). The page
-- steps a running fill each frame (filling, step). math.huge: the whole fill in one step (tests of the result).
List.CHUNK=6
-- Review of 94dc11b5 (6 rows at about 1.8 ms each is about 11 ms, over the 8 ms budget): a step also ends once its rows
-- took BUDGET s by List.clock; at least one row a step.
List.BUDGET=0.004
List.SAY=1 -- One line about refills of a list found not intact at most each SAY s.
-- Game check of 43ebf5e7: 'our drone rows listed' again and again while SB rebuilt the Drone's list: a
-- refill of the same kind over the same SB rows owned takes the rows listed at the last fill, for at most RELIST s
-- after that listing; a refresh (list.refresh) lists them again at once.
-- shortcut: a change of the closet's data that calls no list.refresh or list.mark shows at the latest RELIST s later
-- (each change seen in calls one of them); shorten RELIST if a stale row is seen.
List.RELIST=5
-- (game check of f629afd4: the Drone's list filled again ten times a second; on screen SB's 5 rows, our
-- Bayonetta Weapons row, then 3 blank rows): SB's ListView_Inven pads its items with blank entries, objects of the
-- class SBListViewEmptyItem, not SB's row class [V Ghidra 26123051: FUN_142741340 registers SBListViewEmptyItem in
-- /Script/SB; FUN_142530870, in the list widget's vtable at 0x145d100e8, with bFillEmptySlot (+0x8a4, cmp at
-- 0x14253088c) set writes the items back (+0x810) with every item of another class first and the blank ones after
-- them]. So our rows land before SB's blanks. A blank entry is no SB row: split leaves it out of SB's rows (the order
-- check, the engine index of our first row, SB's row count, the first row's class and SlotType).
List.EMPTY='/Script/SB.SBListViewEmptyItem'
-- Game test of 92ef31f0a's base (Tester, no SB list opened in that Lua load): the Head page opened from SB's empty
-- Earring tile drew no row, its rows put in again 28 times. With no SB row kept, the region list took the class of
-- the first item of SB's ListView, and SB's list of an empty slot holds only blanks: our rows were blanks. SB's list
-- widget's padding counts its SBListViewEmptyItem items and adds or takes off blanks at the list's end down to the
-- count its height needs [V Ghidra 26123051: FUN_142530c30 counts the items IsA FUN_142741340 (SBListViewEmptyItem's
-- class), FUN_140e6be80 on +0x810 drops the last]. So the class of SB's row skips blanks; with no SB row in the list
-- it is SB's row class by name.
-- Game test of 1abc0a1c8 (Tester, SB's empty Earring tile): the game crashed at once. The class by name was
-- /Script/SB.SBGameMenuEquipInvenData: a UScriptStruct, not a UClass [V Ghidra 26123051: FUN_1427dcd00
-- gets it through FUN_142b89fe0 (GetStaticStruct: its registration events at 0x1429c0ec0 are of type 2, a struct;
-- a class's, as SBListViewEmptyItem's FUN_142741340, are of type 0); FUN_140923800 defers its C++ struct ops (size
-- 0x50); its params at 0x146dcb3d0 list 15 properties; FUN_142ba20a0 (ConstructUScriptStruct) writes its StructFlags
-- at +0xb0 and a byte at +0xb4]. StaticConstructObject (FUN_142b9daf0) calls the class's ClassConstructor at +0xb0
-- (CALL RBX at 0x142b9dc64): on the struct that read its flags 0x1001 and the byte 1 as the address 0x100001001, the
-- faulting address of the crash. SB's refill sends for each row the asset path
-- '/Game/Art/UI/Data/Equip/BP_EquipInvenData.BP_EquipInvenData' (string 0x145c29a50) and that struct with the row's
-- data (FUN_141dcac30 to FUN_141fd1e90, a command of the UI's list, op 2): the struct holds the row's data.
-- That command makes the row [V Ghidra 26123051: FUN_141fd1e90's vtable +0x28 is FUN_141fd0030
-- (FSBUIWidgetWarp::SendWidgetAction by its log text), which gives the widget the action through FUN_142535310 and
-- FUN_1424db5d0; category 5 goes to its handler's +0x38, FUN_1424dd750 (vtable 0x145d09be8, registered by
-- FUN_1407ed400), whose op 2 is FUN_1424ddb70. FUN_1424ddb70 adds '_C' to the path at the action's +0x40 when it
-- has none (FUN_142270b50 checks, FUN_142270bc0 adds), loads it by StaticLoadObject (FUN_142b97b30, its "Failed to
-- find object" text) as a BlueprintGeneratedClass (FUN_1446fa580 registers /Script/Engine BlueprintGeneratedClass),
-- takes it only if it IsA Class (FUN_140e49900, /Script/CoreUObject Class) of UObject, constructs the row from it
-- (FUN_142b9daf0), copies the struct's data in (FUN_1424e9360) and adds the row (FUN_14252b290)]. So List.ROW_CLASS
-- is SB's row class. SB loads it only when it adds a row: a slot with no SB row may leave it out of memory. A miss
-- loads its Blueprint once a Lua load (LoadAsset, as closet/head/wear.lua's class_of), then looks again.
-- Whatever a lookup gives, a row class must be a UClass (List.is_class): a struct, a CDO or a stale object is none.
-- List.make_row constructs nothing from it.
-- A miss walks the object array (25 to 35 ms, core/unreal.lua's U.find). The region list asks on every fill and
-- keep check: a miss is not asked again for List.ROW_WAIT s.
List.ROW_CLASS='/Game/Art/UI/Data/Equip/BP_EquipInvenData.BP_EquipInvenData_C'
List.ROW_WAIT=5
List.UCLASS='/Script/CoreUObject.Class'
-- x is a live UClass (IsA the engine's Class class) that is loaded through.
-- Review of OL7d: closet/wiring.lua asks List.ROW_CLASS async. U.find (StaticFindObject, a walk) is not shown to
-- skip an object still loading. A Blueprint class still loading may have no ClassConstructor yet, which
-- StaticConstructObject calls unchecked (Ghidra 26123051: FUN_142b9daf0 calls [class+0xb0] with no null check).
-- So a class with the AsyncLoading internal flag or RF_NeedLoad (closet/equip/studio.lua's Studio.done_loading) is
-- none. No flag tables in UE4SS: not told, as before.
function List.is_class(x)
    x=U.valid(x)
    if not x then return false end
    local ok,yes=pcall(function()
        if not x:IsA(U.find(List.UCLASS)) then return false end
        local i,f=rawget(_G,'EInternalObjectFlags'),rawget(_G,'EObjectFlags')
        if not (i and f and i.AsyncLoading and f.RF_NeedLoad) then return true end
        return not x:HasAnyInternalFlags(i.AsyncLoading) and not x:HasAnyFlags(f.RF_NeedLoad)
    end)
    return ok and yes==true
end
local row_held=nil -- List.hold_row_class's row of List.ROW_CLASS, kept in the root set.
local row_missed=nil -- List.clock() of the last lookup of List.ROW_CLASS that failed or gave no class.
local row_loaded=false -- The LoadAsset of List.ROW_CLASS's Blueprint was asked (once a Lua load).
-- SB's row class from SB's ListView lv: the class of its first item that is no blank, else List.ROW_CLASS.
-- Returns the class and how it was found ('row', or the path), or nil; a lookup that gave no class also returns
-- nil, nil and why (the caller tells it).
function List.sb_row_class(lv)
    local okb,empty=pcall(U.find,List.EMPTY)
    empty=okb and empty or nil
    local first=nil
    pcall(function()
        U.each(lv:GetListItems(),function(_,x)
            x=U.valid(x)
            if first==nil and x and not (empty and x:IsA(empty)) then first=x end
        end)
    end)
    local c=first and U.valid(first:GetClass())
    if c and List.is_class(c) then return c,'row' end
    -- The held row's class: no walk of the object array.
    local okh,hc=pcall(function() return U.valid(row_held:GetClass()) end)
    if okh and hc and List.is_class(hc) then return hc,List.ROW_CLASS end
    if row_missed and List.clock()-row_missed<List.ROW_WAIT then return nil end
    local ok,k=pcall(U.find,List.ROW_CLASS)
    if not (ok and k) and not row_loaded and type(LoadAsset)=='function' then
        row_loaded=true
        pcall(LoadAsset,List.ROW_CLASS:sub(1,-3))
        ok,k=pcall(U.find,List.ROW_CLASS)
    end
    if ok and k and List.is_class(k) then row_missed=nil; return k,List.ROW_CLASS end
    row_missed=List.clock()
    if not (ok and k) then return nil end
    local okn,name=pcall(function() return U.text(k:GetFullName()) end)
    return nil,nil,List.ROW_CLASS..' is no class ('..tostring(okn and name or '?')..')'
end
-- Game test of 86a9b4bcb: the Head page from SB's empty Earring tile is the first open of SB's row class in a Lua load.
-- Its lookup there may walk the object array (25 to 35 ms a miss) and load the Blueprint on the game thread. So
-- closet/wiring.lua asks List.ROW_CLASS async in a world (its key icons' route, after them), then hands its find
-- (no load) to List.hold_row_class: one row of that class in the root set, as closet/equip/hints.lua keeps a key icon
-- (RF_Public, EInternalObjectFlags::RootSet [R ui/kit/pause_tab.lua:51]). The collector then keeps the class, so the
-- lookup at the open finds it in memory. false: nothing more to hold.
local PUBLIC,ROOT_SET=0x1,0x40000000
function List.hold_row_class(find)
    if U.valid(row_held) then return false end
    local ok,c=pcall(find,List.ROW_CLASS)
    c=ok and U.valid(c) or nil
    if not List.is_class(c) then return false end
    pcall(function() row_held=U.valid(StaticConstructObject(c,c:GetOuter(),FName('None'),PUBLIC,ROOT_SET)) end)
    return false
end
local SHOWN=4 -- ESlateVisibility SelfHitTestInvisible.
local ENTRY_LIB='/Script/UMG.Default__UserObjectListEntryLibrary' -- GetListItemObject

local function full(x) return U.text(x:GetFullName()) end
-- An object's address (no string built, no outer walk), else the value itself (the tests' fakes).
local function id_of(x)
    if x==nil then return nil end
    local ok,at=pcall(U.address,x)
    return ok and at or x
end
-- Measured in game (list 26-30 ms a pass in): List.detail and List.learn ran every pass, the page's tile panel every
-- frame, each reading Overlay_Root's parent chain and children by full name. A learn that learned on the same panel
-- is not run again for List.QUIET s; the full names of the panel's widgets are kept by address for List.QUIET s.
List.QUIET=0.5
List.clock=os.clock
-- Measured in game (list 0.5 KB a pass idle, two GetFullName strings a read): the master and SB's ListView are
-- compared by address each read, by full name at most once a List.NAMED s (another object at a freed one's address
-- shows then), as closet/equip/buttons.lua's Buttons.NAMED. Measured in game (list 0.4 KB a pass idle on the
-- top screen): 1 s, was 0.25.
List.NAMED=1
local function named(x,k)
    local at,now=id_of(x),List.clock()
    if at~=nil and at==k.at and now<k.t+List.NAMED then return k.full end
    k.at,k.full,k.t=at,full(x),now
    return k.full
end
local quiet={} -- learn = {d, r (the panel's and Overlay_Root's addresses), n, till}
local names,names_till={},-math.huge
local function name_of(x)
    local now=List.clock()
    if now>=names_till then names,names_till={},now+List.QUIET end
    local at=id_of(x)
    local n=names[at]
    if n==nil then n=full(x); names[at]=n end
    return n
end
local child=Widget.child -- A named widget: the BP variable.
local function ours(it) return tonumber(it.DataIndex)==List.MARK end
local function item_of(lib,e) return U.valid(lib:GetListItemObject(e)) end
local function icon_of(x) return U.text(x.IconAssetPath) end
-- The whole rows SB's lists show (closet/equip/region_list.lua's RegionList.ROWS.full, the same frame).
List.FULL=8
List.LIT_FOR=1 -- S after a change of the selection in which our picture is made white again at each read.
-- The list's items in order, as a Lua list.
local function items_of(lv)
    local out={}
    U.each(lv:GetListItems(),function(_,x) x=U.valid(x); if x then out[#out+1]=x end end)
    return out
end
-- WB_Equip_Inven's SortIndex (raises when it does not read: callers pcall it, no closure made a call).
local function sort_of(inven) return tonumber(inven.SortIndex) end
-- Row r of a split still at its engine index in lv (no row: true); a row SB freed reads as moved.
local function at_place(lv,r)
    if not r then return true end
    local x=U.valid(r.o)
    return x~=nil and tonumber(lv:GetIndexForItem(x))==r.i-1
end
-- Split m's rows in place in lv: the same item count, SB's first row and our first row at their engine index.
local function same_rows(lv,m)
    return tonumber(lv:GetNumItems())==#m.all and at_place(lv,m.sb[1]) and at_place(lv,m.mine[1])
end

-- SB row src's PROPS as a Lua table (one read of each for a chunk of copies), or nil.
function List.props(src)
    if not src then return nil end
    local t={}
    for _,k in ipairs(List.PROPS) do t[k]=src[k] end
    return t
end
-- A copy of src (an SB row, its List.props table, or nil: nothing copied) of class cls in list, DataIndex -1; nil
-- with no class. Nothing is constructed when cls is no UClass (the crash of 1abc0a1c8, List.ROW_CLASS).
function List.make_row(cls,list,src)
    if not List.is_class(cls) then return nil end
    cls=U.valid(cls)
    local x=U.valid(StaticConstructObject(cls,list))
    if not x then return nil end
    if src then for _,k in ipairs(List.PROPS) do x[k]=src[k] end end
    x.DataIndex=List.MARK
    return x
end

-- Our row's line in SB's detail description: its own, else its pack's name, else empty.
function List.line(row)
    local f=row.fit and Fits.get(row.fit)
    local line=row.line or (f and Fits.pack_line(f,row.fit)) or ''
    -- A line that repeats the title (a comrade outfit with no pack or author: its name) says nothing more.
    return line~=row.text and line or ''
end
-- Our row's text and its pack's name in SB's detail panel d through detail (closet/equip/detail.lua); a panel SB hid
-- is shown, its visibility handed to shown(vis) first. closet/equip/region_list.lua writes its rows the same way.
List.SB_LINES={'VB_Skill','SB_Option','WB_EnhanceLevel','VB_Skill_ar','SB_Option_Ar','WB_EnhanceLevel_ar'}
function List.detail(d,detail,row,shown,kind,say)
    if not d:IsVisible() then
        shown(d:GetVisibility())
        d:SetVisibility(SHOWN)
    end
    local lines={}
    for _,name in ipairs(List.SB_LINES) do lines[#lines+1]=child(d,name) end
    for _,w in ipairs(Layout.stars(d,say)) do lines[#lines+1]=w end -- Stars (closet/equip/layout.lua).
    detail.hide(lines)
    local blocks={child(d,'Text_ItemName'),child(d,'Text_Desc')}
    detail.put(blocks,{row.text or '',List.line(row)})
    return List.empty_off(d,detail,blocks,kind,say)
end
-- Measured in game (region 6.0 KB a pass idle, each write about 30 full names): whether panel d still shows our
-- row: drawn, its title reading the row's text. SB's refill writes its own title when it writes the panel, so a rest
-- write that finds this true needs no List.detail. review: its description too (SB's empty-slot view,
-- 'No equipped Earrings.', keeps our title and writes its own description); say(line) tells that once a Lua load.
local function reads(d,name,text)
    local t=child(d,name)
    return t~=nil and (U.text(t:GetText()) or '')==text
end
local function shows(d,row,say)
    if not (d:IsVisible() and reads(d,'Text_ItemName',row.text or '')) then return false end
    if reads(d,'Text_Desc',List.line(row)) then return true end
    if say and not List.desc_said then
        List.desc_said=true
        say("equip: SB's description over ours under our title: written again")
    end
    return false
end
function List.holds(d,row,say)
    local ok,yes=pcall(shows,d,row,say)
    return ok and yes==true
end
-- Game check of 30fbada4: after an empty SB slot (Earrings) SB's panel shows its empty-slot message and collapses
-- its item box, so our texts went in unseen. Overlay_Root (WB_DetailSelect's root bound by name [V Ghidra FUN_141dc24b0,
-- logic +0xb8], as Text_ItemName +0xf0 and Text_Desc +0xb68): the children holding our blocks and the boxes between
-- are shown, given back by detail.give_back.: SB's empty-slot message is no name of ours (the tree is BP data,
-- not in the exe). It is read from SB's own toggle: List.learn keeps, on a real item of SB's (Text_ItemName's boxes
-- all drawn by SB), the full names of Overlay_Root's other children SB does not draw then (List.SB_ITEM). On our row
-- only those of them drawn now are Hidden: SB's panel background, frame and badge are never touched. None learned yet:
-- nothing Hidden, one line says so. Once a page kind (kind) one line dumps Overlay_Root's children: name, class,
-- visibility. The count of widgets switched (0: nothing changed).
List.ROOT='Overlay_Root'
List.SB_ITEM={} -- By Overlay_Root's full name: {child's full name=true} SB does not draw on a real item.
List.DUMPED={} -- The page kinds whose Overlay_Root was dumped, and the lines said.
local function kids(root)
    local out,n={},0
    pcall(function() n=tonumber(root:GetChildrenCount()) or 0 end)
    for i=0,n-1 do
        local c=U.valid(root:GetChildAt(i))
        if c then out[#out+1]=c end
    end
    return out
end
-- Our blocks and their boxes up to root's child, by full name.
local function chain(root,blocks)
    local rname,keep=name_of(root),{}
    for _,b in pairs(blocks) do
        local up_to,w={},U.valid(b)
        while w and #up_to<16 do
            up_to[#up_to+1]=w
            local up=U.valid(w.GetParent and w:GetParent())
            if up and name_of(up)==rname then
                for _,x in ipairs(up_to) do keep[name_of(x)]=x end
                break
            end
            w=up
        end
    end
    return keep
end
local function vis_of(w)
    local ok,v=pcall(function() return w:GetVisibility() end)
    return ok and tostring(v) or '?'
end
local function class_of(w)
    local ok,c=pcall(function() return U.text(w:GetClass():GetFName()) end)
    return ok and c or '?'
end
-- SB's real item in the panel (every box of keep drawn, none switched by detail): what SB does not draw then. all:
-- root's children already read (List.empty_off's walk), else read here.
local function learn(root,keep,detail,all)
    for _,w in pairs(keep) do
        if not w:IsVisible() or (detail and detail.ours(w)) then return false end
    end
    local off={}
    for _,c in ipairs(all or kids(root)) do
        if detail and detail.ours(c) then return false end
        if not keep[name_of(c)] and not c:IsVisible() then off[name_of(c)]=true end
    end
    List.SB_ITEM[name_of(root)]=off
    return true
end
-- SB's own row or tile in panel d: what SB does not draw on a real item learned (nothing while SB shows its
-- empty-slot message). true when learned.
-- Measured in game (equip/frame 31-38 ms once a window idle on the grid): a panel learned is learned again only
-- when it or its Overlay_Root changed, or List.AGAIN s later (a safety); the key is their addresses, no string.
List.AGAIN=5
function List.learn(d)
    local a=d and id_of(d)
    local r=d and id_of(child(d,List.ROOT))
    local now=List.clock()
    local q=quiet.learn
    if q and q.n and q.d==a and q.r==r and now<q.till then return q.n end -- Learned: not read again for a while.
    local n=List.learn_now(d)
    if not q then q={}; quiet.learn=q end
    q.d,q.r,q.n,q.till=a,r,n,now+List.AGAIN
    return n
end
function List.learn_now(d)
    local root=d and child(d,List.ROOT)
    if not root then return false end
    local keep=chain(root,{child(d,'Text_ItemName'),child(d,'Text_Desc')})
    return next(keep)~=nil and learn(root,keep,nil)
end
-- Measured in game (l_detail up to 59 ms at the first write of a list open, 14-15 ms a write): Overlay_Root's
-- children and our blocks' boxes up to it (BP data: SB never adds one) are walked once a List.AGAIN s per root and
-- blocks (their addresses), not at each write; a kept widget no longer valid walks again. Said once a Lua load.
List.tree={}
local function tree_of(root,blocks,say)
    local t,now=List.tree,List.clock()
    local at,b1,b2,n=id_of(root),id_of(blocks[1]),id_of(blocks[2]),#blocks
    local fresh=t.at==at and t.b1==b1 and t.b2==b2 and t.n==n and now<t.till
    if fresh then
        for _,w in pairs(t.keep) do if not U.valid(w) then fresh=false; break end end
        for _,c in ipairs(t.all) do if not U.valid(c) then fresh=false; break end end
    end
    if fresh then
        if say and not List.tree_said then
            List.tree_said=true
            say('equip detail: Overlay_Root walked once a List.AGAIN s, not each write')
        end
        return t.keep,t.all,t.rname
    end
    local keep=chain(root,blocks)
    List.tree={at=at,b1=b1,b2=b2,n=n,keep=keep,all=kids(root),rname=name_of(root),till=now+List.AGAIN}
    return keep,List.tree.all,List.tree.rname
end
function List.empty_off(d,detail,blocks,kind,say)
    local root=child(d,List.ROOT)
    if not root then return 0 end
    local keep,all,rname=tree_of(root,blocks,say)
    if not next(keep) then return 0 end
    if Debug.on and say and kind and not List.DUMPED[kind] then -- sbo closet debug
        List.DUMPED[kind]=true
        local parts={}
        for _,c in ipairs(all) do
            parts[#parts+1]=('%s %s %s%s'):format(U.text(c:GetFName()) or '?',class_of(c),vis_of(c),
                keep[name_of(c)] and ' (ours)' or '')
        end
        say(("equip detail: %s: Overlay_Root's children (name class visibility): %s"):format(kind,
            #parts>0 and table.concat(parts,', ') or 'none'))
    end
    learn(root,keep,detail,all)
    local item=List.SB_ITEM[rname]
    local msg,shut={},{}
    for _,c in ipairs(all) do
        if item and item[name_of(c)] and not keep[name_of(c)] and c:IsVisible() then msg[#msg+1]=c end
    end
    for _,w in pairs(keep) do shut[#shut+1]=w end
    local n=detail.show(shut)+detail.hide(msg)
    if say and kind and n>0 then -- One line a kind and outcome.
        local names={}
        for _,c in ipairs(msg) do names[#names+1]=U.text(c:GetFName()) or '?' end
        local line=("equip detail: %s: SB's empty-slot message %s"):format(kind,not item
            and 'not known (no real item of SB seen yet): nothing Hidden'
            or #names>0 and 'Hidden: '..table.concat(names,', ') or 'not drawn')
        if not List.DUMPED[line] then List.DUMPED[line]=true; say(line) end
    end
    return n
end

-- Measured in game (after Take picture the pictured row kept its old dark icon for 12 s and more on the Drone, Earrings
-- and Lily lists; Mai's Custom row took the new one once the selection moved away). The working explanation (no Ghidra
-- read or game log shows it): SB's list entry draws the selected row's look in widgets of its own, set when the row is
-- selected (S1: its name). A regen would not set them again. A same-item check in SB's entry fits as well. The fix
-- does not depend on it: a drawn entry with no Image of the old texture is made again.
-- Every Image in entry e (nested user widgets too, at most REBRUSH_CAP widgets) whose brush draws the texture at
-- was (an IconAssetPath, Texture2D'<path>') takes tex (UImage.SetBrushFromTexture, its size kept). How many took it.
List.REBRUSH_CAP=200
local IMAGE='/Script/UMG.Image'
local HIDDEN=2 -- ESlateVisibility Hidden.
-- Each widget of entry e's tree in tree order (nested user widgets too, at most List.REBRUSH_CAP widgets): fn(v, depth,
-- image, at, s), image true for a UImage (its children not walked), at and s its place (place_of). The reads go
-- through named functions under pcall: no closure a widget.
-- Measured in game (l_names 54 to 65 ms, one entry's whole walk in one pass): a walk w={at, seen} goes on where it
-- stopped. walk(e, w, fn, till) -> true at its end, false once List.clock() reached till (nil: no stop; at least one
-- widget a call), nil when a widget on the way down is gone. at: the levels down to the widget under way {v, s (the
-- step into it), k (its next step), n (its children)}. Between two calls the levels hold steps only, no widget: the
-- next call reads its way down again.
local function is_a(v,c) return v:IsA(c) end
local function kids_n(v) return tonumber(v:GetChildrenCount()) or 0 end
local function walk(e,w,fn,till)
    local found,cls=pcall(U.find,IMAGE)
    cls=found and cls or nil
    local at,first=w.at,true
    at[1].v=e
    for d=2,#at do
        at[d].v=Widget.step(at[d-1].v,at[d].s)
        if not at[d].v then return nil end
    end
    while #at>0 and w.seen<List.REBRUSH_CAP do
        local top=at[#at]
        if top.k>top.n then at[#at]=nil
        elseif till and not first and List.clock()>=till then
            for _,l in ipairs(at) do l.v=nil end
            return false
        else
            first=false
            local s=top.k<top.n and top.k or -1 -- After its children: a user widget's own tree.
            top.k=top.k+1
            local v=Widget.step(top.v,s)
            if v then
                w.seen=w.seen+1
                local ok,yes=false,false
                if cls then ok,yes=pcall(is_a,v,cls) end
                local img=ok and yes==true
                fn(v,#at-1,img,at,s)
                if not img then
                    local okc,n=pcall(kids_n,v)
                    at[#at+1]={v=v,s=s,k=0,n=okc and n or 0}
                end
            end
        end
    end
    return true
end
local function walk_new() return {at={{k=0,n=0}},seen=0} end -- From the entry: its own tree is its one step.
local function each_widget(e,fn) walk(e,walk_new(),fn) end
local function place_of(at,s)
    local out={}
    for d=2,#at do out[#out+1]=at[d].s end
    out[#out+1]=s
    return out
end
-- (review: List.lit walked the selected entry again at each selection, up to
-- List.REBRUSH_CAP widgets): an entry's Images, found by one each_widget walk, kept by the entry's address while they
-- live. List.stars and List.lit read them, so an entry is walked once for both.
-- Review of 3c50eee8 (closet/thumbs.lua's note: IsValid passes on a reused pointer): a record {full, imgs,
-- names} keeps the full names of its entry and of each Image read when it was made. It is used only while each still
-- has that name (closet/thumbs.lua's same), so a widget the engine put at a freed entry's address never takes its
-- Images. A lookup reads the names: one for a new selection or a new set of drawn entries, none on the reads after it.
-- say(line): one line a Lua load when a record is dropped that way.
-- places: each Image's place in the entry's tree (Widget.at).
List.IMAGES={}
-- The walks of entries' Images under way, by the entry's address: {e, w (walk's), r (the record so far)}. They go on a
-- step a frame (List.walk_on: closet/equip/page.lua steps the list's filling) and at each read that asks for them.
List.WALKS={}
local NONE={} -- Never written: an empty list to walk with no table made.
local function still(r,e,say)
    local live=U.valid(e) and full(e)==r.full
    for i=1,live and #r.imgs or 0 do
        local w=U.valid(r.imgs[i])
        if not (w and full(w)==r.names[i]) then live=false; break end
    end
    if not live and say and not List.reused_said then
        List.reused_said=true
        say("equip: an entry's kept Images dropped: the entry or an Image is no longer the widget walked")
    end
    return live
end
local function cached(e,say)
    local at=id_of(e)
    local r=at~=nil and List.IMAGES[at] or nil
    if r and not still(r,e,say) then List.IMAGES[at],r=nil,nil end
    return r,at
end
-- One step of the walk x of the entry at address at, List.BUDGET s long (paced) or to its end: the record, kept; nil
-- while it goes on, or when the entry or a widget on the way down is gone (the walk dropped, as when a read raises).
local function walk_step(x,at,paced)
    local r,ended=x.r,nil
    if at~=nil then List.WALKS[at]=nil end
    if U.valid(x.e) and full(x.e)==r.full then
        ended=walk(x.e,x.w,function(v,_,img,levels,s)
            if not img then return end
            local i=#r.imgs+1
            r.imgs[i],r.names[i],r.places[i]=v,full(v),place_of(levels,s)
        end,paced and List.clock()+List.BUDGET or nil)
    end
    if ended==false and at~=nil then List.WALKS[at]=x end
    if not ended then return nil end
    if at~=nil then List.IMAGES[at]=r end
    return r
end
-- Entry e's Images. paced: nil while their walk goes on (List.WALKS).
local function images_of(e,say,paced)
    local r,at=cached(e,say)
    if r then return r end
    local x=at~=nil and List.WALKS[at] or nil
    if not (x and full(e)==x.r.full) then
        x={e=e,w=walk_new(),r={full=full(e),imgs={},names={},places={}}}
    end
    return walk_step(x,at,paced and at~=nil)
end
-- A step of one walk under way.
function List.walk_on()
    local at,x=next(List.WALKS)
    if x then walk_step(x,at,true) end
end
-- true when entry e's Images are known (no walk to read them).
function List.known(e,say) return cached(e,say)~=nil end
-- Measured in game (l_names 54 to 65 ms for each of 20 entry widgets): a list makes its entries from one Blueprint
-- class, so they have one tree: the places where one entry's walk found what we look for serve the others. By the
-- class's full name, then by what is looked for ('grade': SB's stars, 'icon': the row's picture): {{place, name}, ...}.
-- Data only, no widget. An entry where a place reads another widget or not what is looked for drops them: it is walked.
-- shortcut: an Image that drew no grade texture in the entry walked is not looked for in the next ones; walk each
-- entry again if a game check shows a star left.
List.PLACES={}
local function fname(v) return U.text(v:GetFName()) end
local function places_of(e)
    local ok,c=pcall(function() return full(e:GetClass()) end)
    if not (ok and c) then return {} end -- No class read: nothing kept.
    List.PLACES[c]=List.PLACES[c] or {}
    return List.PLACES[c]
end
-- Entry e's Images for which hit(v) holds: {full, imgs, names} as List.IMAGES's; nil while their walk goes on (paced).
local function picked(e,what,hit,say,paced)
    local out={full=full(e),imgs={},names={}}
    local known=places_of(e)
    local r=cached(e,say)
    if not r and known[what] then
        for i,p in ipairs(known[what]) do
            local v=Widget.at(e,p.place)
            local ok,name=pcall(fname,v)
            if not (v and ok and name==p.name and hit(v)) then known[what]=nil; break end
            out.imgs[i],out.names[i]=v,full(v)
        end
        if known[what] then return out end
        out.imgs,out.names={},{}
    end
    r=r or images_of(e,say,paced)
    if not r then return nil end
    local places={}
    for i,v in ipairs(r.imgs) do
        if hit(v) then
            out.imgs[#out.imgs+1],out.names[#out.names+1]=v,r.names[i]
            local ok,name=pcall(fname,v)
            places[#places+1]={place=r.places[i],name=ok and name or nil}
        end
    end
    if #places>0 then known[what]=places end
    return out
end
-- The object path of the texture Image v draws ('Texture2D /G/x' -> '/G/x'), or nil.
local function res_full(v) return full(U.valid(v.Brush.ResourceObject)) end
local function path_of(v)
    local ok,res=pcall(res_full,v)
    return ok and res and res:match('^%S+ (.+)$') or nil
end
local function set_tex(v,tex) v:SetBrushFromTexture(tex,false) end
-- out (a list, or nil): the Images given the new picture are added to it (after a picture: the selected entry's
-- Images are the ones List.lit makes white).
function List.rebrush(e,was,tex,out)
    local path=type(was)=='string' and (was:match("^%w+'(.*)'$") or was) or nil
    if not (path and path~='' and tex) then return 0 end
    local n=0
    each_widget(e,function(v,_,img)
        if img and path_of(v)==path and pcall(set_tex,v,tex) then
            n=n+1
            if out then out[#out+1]=v end
        end
    end)
    return n
end
-- Measured in game (the selected row of ours drew its picture almost black, Mai on the Custom list, Lily - FFXV Cindy
-- on Lily's list; the same picture drew lit with the row not selected): SB's selected style darkens the row's icon (its
-- white glyphs turn dark on the white highlight). Which widget and property SB's Blueprint changes is not in the exe
-- (List.dump names them with sbo closet debug on). A picture: an icon (IconAssetPath) that is not the row's glyph
-- (placeholder) nor one of SB's UI textures (/Game/Art/UI/, as closet/equip/icons.lua's stock rule). Glyphs keep SB's
-- style.
-- (AiK : War Aegis before its picture and AiK Ocean String, selected, drew their hanger white on SB's white
-- highlight, invisible): an outfit pack whose OutfitImage (row.icon) is one of SB's UI textures shows a framed square
-- of it (closet/equip/icons.lua frames it for an outfit:'s 'closet icons: AiK_CH58_9788 (FullOutfit): framed',
-- OutfitImage NanoSuit_Icon_BS_42). That square is SB's outline: it keeps SB's style as a glyph, unless Make preview
-- made it (its .made mark, closet/thumbs.lua Thumbs.made_file). SB's DLC UI textures (/Game/DLC_2/Art/UI/,'s
-- CustomiableCoolingSuit_P) count as SB's UI textures too. The files are looked for under the mod's folder (main.lua's
-- M.folder, read from this file's path, List.FOLDER); a fit's answer is kept while Thumbs.REV stays (a mark written
-- bumps it). List.thumbs: closet/thumbs.lua, required at the first look (its load reads the game's UEHelpers); false
-- when it did not load. row: the row of icon (nil: no square checked). say(line): one line a Lua load.
local UI_ART='/Art/UI/'
local here=package.searchpath and package.searchpath('closet.equip.list',package.path)
List.FOLDER=here and here:match('^(.*)[\\/]Scripts[\\/]') or nil
List.thumbs=nil
local outlines={} -- [fit] = {rev, yes}
local function outline(row,say)
    local img=row and row.fit and type(row.icon)=='string' and row.icon or ''
    if not (List.FOLDER and img:find(UI_ART,1,true)) then return false end
    if List.thumbs==nil then
        local ok,t=pcall(require,'closet.thumbs')
        List.thumbs=ok and t or false
    end
    local T=List.thumbs
    if not T then return false end
    local k=outlines[row.fit]
    if k and k.rev==T.REV then return k.yes end
    local root=List.FOLDER
    local yes=T.fs.exists(T.framed_file(root,row.fit)) and not T.fs.exists(T.made_file(root,row.fit))
    outlines[row.fit]={rev=T.REV,yes=yes}
    if yes and say and not List.outline_said then
        List.outline_said=true
        say(("equip: %s's framed square is SB's outline (its OutfitImage %s, no Make preview): it keeps SB's "..
            'selected style, not made white'):format(tostring(row.fit),img))
    end
    return yes
end
function List.picture(icon,glyph,row,say)
    return type(icon)=='string' and icon~='' and icon~=glyph and not icon:find(UI_ART,1,true)
        and not outline(row,say)
end
-- Each Image of entry e that draws the picture at icon (an IconAssetPath) with a ColorAndOpacity that is not white
-- takes white (its alpha kept). UImage.SetColorAndOpacity(FLinearColor) writes ColorAndOpacity at +0x1d0 [V Ghidra
-- 26123051: exec 0x143d46db0 (native pair 0x1461e9ec0, name 0x1461df248), MOVUPS [RDI+0x1d0] at 0x143d46e6c; its
-- param InColorAndOpacity, record 0x1461fb218, is an FLinearColor (0x142bb0340) at 0; the property ColorAndOpacity,
-- record 0x1461ea198, an FLinearColor at +0x1d0]. st: {imgs (the Images found by the first call's walk; later calls
-- read only them; the caller drops them when the selection or its entry changes)}. say: one line a Lua load with the
-- colour read and the brush tint (FSlateBrush.TintColor, an FSlateColor at +0x20, record 0x145fe2008; its
-- SpecifiedColor an FLinearColor at 0, record 0x145fe1f60). How many changed.
-- Review (moved to the row left behind): no colour is given back. SB's own style sets the unselected
-- look when the selection leaves (the picture drew lit on a row not selected); a colour of ours written after
-- it drew the row left behind dark. Nothing is written at stop either: the freed entries draw SB's rows next.
local function rgba(c) return tonumber(c.R),tonumber(c.G),tonumber(c.B),tonumber(c.A) end
local function color_of(v) return rgba(v.ColorAndOpacity) end
local function tint_of(v) return rgba(v.Brush.TintColor.SpecifiedColor) end
local function set_color(v,c) v:SetColorAndOpacity(c) end
local function lit_now(r,g,b) return r~=nil and g~=nil and b~=nil and r>=0.99 and g>=0.99 and b>=0.99 end
-- paced: nil while the entry's walk goes on (nothing drawn yet: asked again at a later read).
local function drawing(e,icon,say,paced)
    local path=type(icon)=='string' and (icon:match("^%w+'(.*)'$") or icon) or nil
    if not path then return NONE end
    local r=picked(e,'icon',function(v) return path_of(v)==path end,say,paced)
    return r and r.imgs
end
function List.lit(e,icon,st,say,paced)
    if not st.imgs then
        st.imgs=drawing(e,icon,say,paced)
        if not st.imgs then return nil end
    end
    local n=0
    for _,v in ipairs(st.imgs) do
        local ok,r,g,b,a=pcall(color_of,v)
        if ok and r~=nil and not lit_now(r,g,b) and U.valid(v) then
            if pcall(set_color,v,{R=1,G=1,B=1,A=a or 1}) then n=n+1 end
            if say and not List.lit_said then
                List.lit_said=true
                local okt,tr,tg,tb=pcall(tint_of,v)
                say(('equip: our picture on the selected entry drew ColorAndOpacity %.2f,%.2f,%.2f (brush tint %s): '..
                    'white'):format(r,g,b,okt and tr and ('%.2f,%.2f,%.2f'):format(tr,tg or 0,tb or 0) or '?'))
            end
        end
    end
    return n
end
-- Stars (each row of ours drew SB's three stars, as SB's rows): the Images of entry e whose brush draws SB's
-- grade texture, grade_<n> (the detail panel's 'grade' Image draws grade_3 [V log 16:31:03, WB_DetailSelect
-- tree]; the entry's own star widget is Blueprint data, its name not read: List.dump names it), Hidden on an entry of
-- ours (hide) and given back on SB's row. An entry's tree is walked on its first row of ours, once while its Images
-- live (List.GRADES by its address, a record as List.IMAGES's); hid ([Image address] = its visibility, List.STARS by
-- default) keeps what was Hidden: a record made again drops what hid kept at its Images' addresses (a
-- value kept for a freed Image is never given to the one at its address). How many changed and how many
-- grade Images the entry has. say(line): as List.IMAGES's.
List.GRADE='^grade_%d+$'
List.GRADES={}
List.STARS={} -- The Images Hidden by List.stars for every list: an entry moves between rows.
local function res_name(v) return U.text(U.valid(v.Brush.ResourceObject):GetFName()) end
local function vis(v) return v:GetVisibility() end
local function set_vis(v,x) v:SetVisibility(x) end
local function is_grade(v)
    local ok,name=pcall(res_name,v)
    return ok and type(name)=='string' and name:find(List.GRADE)~=nil
end
-- paced: nil while the entry's walk goes on (its stars are Hidden by a later call). icon: the row's IconAssetPath, or
-- nil: an entry just walked also gives the places of its picture for List.lit, so no later one is walked for it.
function List.stars(e,hide,hid,say,paced,icon)
    hid=hid or List.STARS
    local at=id_of(e)
    local r=at~=nil and List.GRADES[at] or nil
    if r and not still(r,e,say) then List.GRADES[at],r=nil,nil end
    if not (r or hide) then return 0,0 end -- Never hidden here: nothing to give back.
    if not r then
        r=picked(e,'grade',is_grade,say,paced)
        if not r then return nil end
        for _,v in ipairs(r.imgs) do hid[id_of(v)]=nil end
        if at~=nil then List.GRADES[at]=r end
        if icon and not places_of(e).icon and cached(e) then drawing(e,icon,say) end
    end
    local g=r.imgs
    local n=0
    for _,w in ipairs(g) do
        local wa=id_of(w)
        local ok,v=pcall(vis,w)
        if ok and hide and v~=HIDDEN and pcall(set_vis,w,HIDDEN) then
            hid[wa]=v; n=n+1
        elseif ok and not hide and v==HIDDEN and hid[wa]~=nil and pcall(set_vis,w,hid[wa]) then
            hid[wa]=nil; n=n+1
        end
    end
    return n,#g
end
-- And the stars (sbo closet debug on): entry e's widget tree in lines of 25 through say, each widget's depth,
-- name, class, visibility, ColorAndOpacity, a Border's ContentColorAndOpacity, an Image's brush tint and texture.
local function name_of_w(v) return U.text(v:GetFName()) end
local function class_name(v) return U.text(v:GetClass():GetFName()) end
local function content_of(v) return rgba(v.ContentColorAndOpacity) end
local function colour(f,v)
    local ok,r,g,b,a=pcall(f,v)
    return ok and r and ('%.2f,%.2f,%.2f,%.2f'):format(r,g or 0,b or 0,a or 1) or nil
end
function List.dump(e,what,say)
    local parts={}
    each_widget(e,function(v,depth,img)
        local okn,name=pcall(name_of_w,v)
        local okc,cls=pcall(class_name,v)
        local okv,vv=pcall(vis,v)
        local s=('%d %s %s v%s'):format(depth,okn and tostring(name) or '?',okc and tostring(cls) or '?',
            okv and tostring(vv) or '?')
        local c,k=colour(color_of,v),colour(content_of,v)
        if c then s=s..' c'..c end
        if k then s=s..' content '..k end
        if img then
            local okr,res=pcall(res_name,v)
            s=s..' tint '..tostring(colour(tint_of,v))..' brush '..tostring(okr and res or '?')
        end
        parts[#parts+1]=s
    end)
    say(('equip: %s selected entry tree, %d widget(s) (debug, and stars): depth name class visibility colour'):format(
        what,#parts))
    for i=1,#parts,25 do
        local j=math.min(#parts,i+24)
        say(('equip: %s entry %d-%d: %s'):format(what,i,j,table.concat(parts,'; ',i,j)))
    end
end

-- Task OL8f (game test of ec0cc68b4: 4 of 22 double clicks on SB's suit list wore nothing. No drawn entry read
-- IsHovered in the 0.6 s after them, while SB had selected the clicked row): the row a press on SB's list was on.
-- IsHovered is a bit Slate keeps, not a test of the pointer's place [V Ghidra 26123051: UWidget.IsHovered's exec
-- 0x1437d49b0 calls the widget's virtual +0x280 = 0x143d03ef0, which asks its Slate widget's virtual +0x1d0 =
-- 0x140edd710: bit 0 of the byte +0x30]. The widget's mouse enter sets it (0x142c94bff). A mouse move Slate makes
-- itself while a button holds the capture skips the enter (0x142cdbc1f, 0x142cdbc24) yet stores the widgets under the
-- pointer as seen (0x142cea240) [V Ghidra 26123051], so the row under the pointer can stay unhovered. Inferred: that is
-- what happened in the 4 misses.
-- So the row is SB's selected one when the pointer's place can be on it. A row not selected yet selects itself on the
-- left button's down: 0x143cd2e80, the row's mouse down (vtable 0x1461d48b0 +0x58), asks its list whether it is
-- selected (+0x10, 0x143cd2fdb) and selects it if not (+0x28, 0x143cd3005) [V Ghidra 26123051]. A hover must name the
-- same row when one is read. Two signs that name different rows give none.
-- One case needs no place: the press moved the selection onto the row that reads hovered. RegionList.ROWS is measured
-- on 16:9 screenshots, so SB may draw its list elsewhere on another screen.
-- r: x, y the pointer (nil: not known), first, last the drawn entries' indexes, total the items, filled those that are
-- no blank of SB's, sel the selection (-1: none), hovers the entries that read hovered, was (self.pressed). R:
-- RegionList.ROWS. Answers the row's index, or nil and why. Then what was read. Last true when the press was on no row
-- for sure: the pointer known off the rows, no hover, no move of the selection.
-- The list may rest on a part of a row (a wheel notch moves it by a part [V Ghidra 26123051: 0x142e26300]) that no read
-- gives, so the place names one row or two neighbours (lo to hi).
-- shortcut: in every list that can scroll (more items than the 8.3 to 8.65 rows of its view), at its top too, the 10
-- units between two rows cannot be told from the rows. A double click there wears the selected row beside it, or takes
-- it off, with no hover and no move of the selection. To refuse it the DLL must read the part of a row scrolled away:
-- the double +0x418 of the table view at UListViewBase +0x208 counts rows (written at 0x142e2513b, its fraction handed
-- to the row panel at 0x142e251fb) [V Ghidra 26123051]. None of the ListView's functions gives it to Lua
-- (closet/equip/region_list.lua, After a scroll).
function List.pressed(r,R)
    local x,y,s=r.x,r.y,r.sel
    local h=r.hovers[1]
    for _,i in ipairs(r.hovers) do if i==s then h=i end end
    local known=type(x)=='number' and type(y)=='number'
    local on=known and x>=R.x and x<R.x+R.w and y>=R.y and y<R.bottom[2]
    local lo,hi,gap,place=nil,nil,false,known and 'off the rows' or 'not known'
    if on and r.first then
        -- How far past its first drawn row the list can rest: at most to its end.
        local part=math.max(0,math.min(1,r.total-(R.bottom[1]-R.y)/R.pitch-r.first))
        local d=(y-R.y)/R.pitch
        local slack=h==s and R.gap/R.pitch or 0 -- ROWS is measured on screenshots: a hover may be just off an edge.
        lo,hi=r.first+math.floor(d-slack),r.first+math.floor(d+part+slack)
        gap=part==0 and (d-math.floor(d))*R.pitch>=R.pitch-R.gap
        place=lo==hi and tostring(lo) or lo..' or '..hi
    end
    local line=('pointer %s, entries %s to %s of %d drawn, row by place %s, hovered %s, SB selected %d'):format(
        known and ('%.0f,%.0f'):format(x,y) or 'not known',tostring(r.first),tostring(r.last),r.total,place,
        #r.hovers>0 and table.concat(r.hovers,' ') or 'none',s)
    local moved=r.was==true or r.was and r.was~=s -- The press moved the selection: it was on a row.
    if moved and r.was~=-1 and h==s and s>=0 and s<r.filled then return s,nil,line end
    local shown=h==s or moved
    local cause=nil
    if known and not lo or not (known or h) or lo and lo>=r.filled then cause='no row under the pointer'
    elseif s<0 then cause='SB selected no row'
    elseif h and h~=s then cause='the hovered row is not the selected one'
    elseif lo and (s<lo or s>hi) then cause='the row at the pointer is not the selected one'
    elseif not shown and (gap or y>=R.bottom[1] or hi>=r.filled and hi<r.total) then
        cause='the pointer may be on no row'
    end
    if cause then return nil,cause,line,known and not (h or moved) and cause=='no row under the pointer' end
    return s,nil,line
end

function List.new(o)
    local log=o.log
    local hiding=o.hiding or function() return false end
    local icon=o.icon or function() return nil end
    local placeholder=o.placeholder or function() return nil end
    local base=0 -- The engine index of our first row (SB's row count at the fill).
    local cls=nil -- SB's row class, kept for the session.
    local mname,lname=nil,nil -- The master's and the list's full names at the last tick.
    local kept,kind,filled,dirty={},nil,false,false -- Our rows {o,full,row}, their kind, added, refresh asked.
    -- The running fill, or nil: {rows, i (the next row), src (SB's first row), marks ({prop=fn} the page set since),
    -- want (a row id to select once it is in)}.
    local pend=nil
    -- The rows o.rows gave at the last listing {kind, owned, rows, at, said}, and the marks the page set
    -- since (marks_since: {prop=fn}), put on the rows a refill takes from it.
    local listed,marks_since=nil,{}
    local up=false -- State 2 at the last read (kept while a closet page shows).
    local button=nil -- The last focused WB_Equip_LookButtonN off a list.
    local hid=nil -- {full, vis}: SB's detail panel we showed and its own visibility.
    local detail=Detail.new() -- Our texts in SB's detail panel.
    local said=false
    local said_kind=false -- The visible list that read no kind logged.
    local missing={} -- The widget names said not found in this master.
    local last_hover,last_sel=nil,nil
    -- Hovered's and selected's last reads ({p, lv, memo, row, at}), nm_memo the split's memo at the
    -- last read of the drawn entries.
    local hv,sl,nm_memo={},{},nil
    -- The split's memo (split below), here for the reads above it. review: still_read, whether the tick's
    -- read is still (closet/equip/page.lua's: no input for its SENSE s, the pointer still); only a still read rests
    -- SB's items (rests below), a read after input reads them.
    local memo,still_read={},false
    local sort_hot=-math.huge -- Until then no read is still: SB sorted its list (split).
    -- (game check of 43ebf5e7: the Drone's list with its pack row Bayonetta Weapons clicked was filled again each
    -- pass, the highlight went between SB's Pod 042 Pack and our row and our row could not be kept): the id of our row
    -- under the selection at the last read, put back on its row by a refill (SB's rebuild or ours took it off).
    local sel_id=nil
    local fill_si=nil -- SB's SortIndex at the last fill.
    -- The refills of this list open that found it not intact (rf: {n, at, said}): the first one and then one
    -- line a List.SAY s while they go on name their cause, so a game log tells SB's rebuild from ours.
    local rf={n=0,at=-math.huge}
    local aimed,marked=false,false -- aim moved the selection in this list open; aim marked the rows of this fill.
    local gone=nil -- The ItemAlias of SB's row whose Equiped badge a comrade's closet outfit took off.
    -- Raw name keys -> words (closet/equip/names.lua; o.text: the string table, for tests).
    local names=Names.new({log=log,text=o.text})
    local entries_at,items_at={},{} -- The drawn entries' and their items' addresses at the last words pass (no string).
    local redrawn=false -- Our redraw's new entries not read yet (redraw).
    -- Measured in game (list 12.8-17.5 KB a pass with SB's Earring list open): the drawn entries read once a
    -- pass (p, at: the pass and the list's address; e: the valid entries), shared by name_rows and hovered.
    local de={e={}}
    local function each_entry(_,e) e=U.valid(e); if e then de.e[#de.e+1]=e end end
    -- Light below: List.lit's state {imgs, s (the selection's index), e (its entry's address), till}; due: the
    -- drawn entries changed since.
    local lk,lit_due={till=-math.huge},false
    local pass=o.pass or function() return nil end
    -- Closet/timer.lua's lap, the open list read's parts (l_split, l_names, l_hover, l_detail).
    local lap=o.lap or function() end
    local function displayed(lv)
        local p,at=pass(),id_of(lv)
        if p~=nil and de.p==p and de.at==at then return de.e end
        de.p,de.at,de.e=p,at,{}
        local got=pcall(U.each,lv:GetDisplayedEntryWidgets() or {},each_entry)
        if not got then de.p=nil end
        return de.e
    end
    -- The drawn entries made again (a mark, a picture, a name's words). SB pools them and draws them later with other
    -- rows (closet/equip/region_list.lua's regen: the Ghidra read). Game test of 5f30b9edc: a still read read none of
    -- them, so SB's stars stayed on rows of ours and off its own until the wheel or a key. The next read that finds
    -- entries drawn reads them all, a still one too. The pass's kept entries go (de.p), so a read later in it sees the
    -- new ones.
    local function redraw(lv)
        entries_at,items_at,redrawn,de.p={},{},true,nil
        pcall(function() lv:RegenerateAllEntries() end)
    end
    local refilled -- Below: a refill of a list found not intact counted and said.
    local icons_ahead -- Below: our rows' icons up to AHEAD past the last drawn entry.
    local m_named,l_named={},{} -- The master's and SB's ListView's address, full name and its time (named).
    local icons_left,redraw_due=false,false -- Icons still to read after a budget stop; drawn entries to make again.
    local room_waits=0 -- Icon calls in a row that waited for a pass with room.
    -- SB's rows whose ItemName reads a raw key get its words; the drawn entries again when one changed. An entry that
    -- still shows a key (it kept the text it drew) gets its words on its own text block, once a set of drawn entries.
    local rows_n,rows_first,rows_last=nil,nil,nil -- SB's rows at the last names pass: their count, first and last object.
    local rows_at=0 -- The next row of the slice read on a pass over the same rows.
    -- Once every row of these rows was read (swept), the next slice over them comes once a List.QUIET s
    -- (slice_at), not each read.
    local slice_at,swept=-math.huge,false
    local named_at={} -- [address]: SB's rows of this list whose name was read.
    -- Measured in game (l_names 21-28 ms each read while SB rebuilt the Drone's list, whose rows read words): the
    -- drawn entries' trees (about 9 entries of up to Names.MAX widgets) are walked for a kept key only on a list kind
    -- that read a raw key in this list (keyed[kind]: a row's ItemName got words). Said once a kind.
    local keyed,said_words={},{}
    -- Measured in game (l_names 22-27 ms in the pass of a sort change, the drawn entries made again): the drawn
    -- entries' walks run as a queue (walk_q, from walk_i) of List.BUDGET s a pass, at least one entry a pass.
    -- Measured in game ('l_names 6.0', two entries of about 3 ms walked in one pass): the next entry
    -- waits for the next pass once the time so far and the last entry's walk reach List.BUDGET.
    -- (review: the stars' and the names' walks each had their own budget, so a new set of
    -- drawn entries walked two entries in one l_names lap, about 6 ms): the entry walks of a tick (the stars', the
    -- names', our lit picture's first one) share one List.BUDGET from the tick's start (wb.t0). One walk a tick at
    -- least; the next waits once the time since the tick began and the last walk's reach the budget.
    local wb={t0=-math.huge,n=0,last=0}
    local function walk_room()
        if wb.n==0 or List.clock()-wb.t0+wb.last<List.BUDGET then return true end
        if not List.room_said then
            List.room_said=true
            log("equip: a tick's entry walks (stars, names, our picture) share one List.BUDGET, the rest next tick")
        end
        return false
    end
    local function walked(t1) wb.n,wb.last=wb.n+1,List.clock()-t1 end
    local walk_q,walk_i,walk_said={},1,false
    local function walk_step()
        local n=0
        while walk_i<=#walk_q do
            if not walk_room() then
                if not walk_said then
                    walk_said=true
                    log(('equip: drawn entries walked %d a pass over List.BUDGET %.1f ms with the last walk counted, '..
                        'the rest next pass (one budget for every walk of a tick)'):format(n,
                        List.BUDGET*1000))
                end
                return
            end
            local t1=List.clock()
            names.tree(walk_q[walk_i])
            walk_i,n=walk_i+1,n+1
            walked(t1)
        end
    end
    -- Stars (List.stars): on a new set of drawn entries (star_q) each entry of our row hides SB's grade stars and each
    -- entry of SB's row gets back what was Hidden there. Measured in game: the first walk of an entry takes 54 to 65
    -- ms. It runs in steps of List.BUDGET (self.filling), once an entry class (List.PLACES); the entry waits for its
    -- end. The next entry waits for the next read once the tick's walks reach List.BUDGET (walk_room, star_i). One line
    -- a Lua load says how many star Images our entry had.
    local star_q,star_i={},1
    local stars_redrawn=false -- star_q is the entries of a redraw of ours (one line below).
    local function star_step()
        local found,lib=pcall(U.find,ENTRY_LIB)
        if not (found and lib) then star_i=#star_q+1; return end
        while star_i<=#star_q do
            if not walk_room() then return end
            local t1=List.clock()
            local e=star_q[star_i]
            local ok,it=pcall(item_of,lib,e)
            local mine=ok and it and ours(it)
            local known=List.GRADES[id_of(e)]~=nil -- Before the call: it keeps the entry once walked.
            local n,g=0,0
            if ok and it then n,g=List.stars(e,mine,nil,log,true,mine and icon_of(it) or nil) end
            if n==nil then walked(t1); return end -- Its walk goes on: the same entry at the next read.
            star_i=star_i+1
            if ok and it then
                -- A star changed on an entry walked before our redraw: SB drew another row in it. Once a Lua load.
                if stars_redrawn and known and n>0 and not List.redrawn_said then
                    List.redrawn_said=true
                    log(("equip: our redraw gave drawn entries other rows: SB's stars %s on entry %d of %d"):format(
                        mine and 'hidden again' or 'given back',star_i-1,#star_q))
                end
                local said=g>0 and 'stars_said' or 'stars_none_said'
                if mine and not List[said] then
                    List[said]=true
                    log(g>0 and ("equip: SB's grade stars hidden on our rows' entries (%d Image(s) an entry)"):format(g)
                        or "equip: no grade_<n> Image in our row's entry: SB's stars stay (sbo closet debug on dumps it)")
                end
            end
            walked(t1)
        end
        stars_redrawn=false
    end
    local function stars_go() -- A raise ends this set's step, said once a Lua load. A lap of its own.
        lap('l_names')
        local fine,e=pcall(star_step)
        lap('l_stars')
        if fine then return end
        star_i=#star_q+1
        if not List.stars_failed then List.stars_failed=true; log("equip: SB's stars: "..tostring(e)) end
    end
    local function name_rows(lv,sb,k)
        local changed=false
        -- New rows (count, first or last object) are read; a pass over the same rows reads a slice of
        -- List.NAME_SLICE in turn, so a key SB writes again on a kept row (no Ghidra read rules that out) gets its
        -- words within a few passes.: on new rows only the ones not read before, NAME_NEW a pass.
        -- Addresses: the list holds its rows and drawn entries, so none is freed while it is read.
        local first,last=sb[1] and id_of(sb[1].o),sb[#sb] and id_of(sb[#sb].o)
        local new=#sb~=rows_n or first~=rows_first or last~=rows_last
        local now=List.clock()
        if new or not swept or now>=slice_at then
            local from,to=1,#sb
            if not new then
                from=rows_at<=#sb and rows_at or 1
                to=math.min(#sb,from+List.NAME_SLICE-1)
            end
            slice_at=now+List.QUIET
            if new then swept=false end
            local read=0
            for i=from,to do
                local x=sb[i].o
                local at=id_of(x)
                if not (new and named_at[at]) then
                    if names.item(x) then changed=true end
                    named_at[at]=true
                    read=read+1
                    if new and read>=List.NAME_NEW then to=i; break end
                end
            end
            rows_n,rows_first,rows_last,rows_at=#sb,first,last,to+1
            if to>=#sb then swept=true end
        end
        if changed then keyed[k or false]=true; redraw(lv) end
        -- Measured in game (l_names 0.5 KB a pass on the idle Drone list, its drawn entries read at each list
        -- read): a still read over the same rows (the split's memo kept) reads no drawn entry. A scroll is input; SB's
        -- rebuild or our fill makes a new memo. A walk or icon read a budget stopped still reads them.
        if still_read and not changed and not redrawn and nm_memo==memo and walk_i>#walk_q
            and not (filled and icons_left) and star_i>#star_q then
            if not List.still_said then
                List.still_said=true
                log('equip: still list reads read no drawn entry and keep the hover over the same rows')
            end
            return
        end
        nm_memo=memo
        local shown=displayed(lv)
        local same=#shown==#entries_at
        if #shown>0 then stars_redrawn,redrawn=redrawn or stars_redrawn,false end
        -- The items too: a scroll or SB's refill may draw other rows in the same entries, in the same order.
        local found,lib=pcall(U.find,ENTRY_LIB)
        for i=1,#shown do
            local at=id_of(shown[i])
            local ok,it=pcall(item_of,found and lib,shown[i])
            local io=ok and it and id_of(it) or nil
            if entries_at[i]~=at or items_at[i]~=io then
                same=false
                entries_at[i],items_at[i]=at,io
            end
        end
        for i=#shown+1,#entries_at do entries_at[i],items_at[i]=nil,nil end
        if same and not changed then
            if walk_i<=#walk_q then walk_step() end -- The walks a budget stopped go on.
            if filled and icons_left then icons_ahead(lv,shown) end -- The reads a budget stopped go on.
            if star_i<=#star_q then stars_go() end -- The stars a budget stopped go on.
            return
        end
        lit_due=true -- The selected entry looked at again.
        star_q,star_i={},1
        for i,e in ipairs(shown) do star_q[i]=e end
        stars_go()
        if keyed[k or false] then
            walk_q,walk_i={},1
            for i,e in ipairs(shown) do walk_q[i]=e end
            walk_step()
        elseif k and not said_words[k] then
            said_words[k]=true
            log(('equip: %s list reads no raw key: its drawn entries are not walked for one'):format(k))
        end
        if filled then icons_ahead(lv,shown) end
    end
    -- SB's detail title on its own row: a raw key gets its words; its description: its text or an empty line.
    -- Measured in game ('list 29.0' on a list of no closet kind,'l_detail 27.0' on
    -- Lily's list): the walk of the panel's tree (up to 200 widgets) for the Arabic description twin ran on each SB
    -- selection and once a List.QUIET s. The twin is read by its name now (List.DESCS): no walk.
    -- The title and description blocks are read at each read for List.QUIET s after the panel, SB's
    -- selection or the hovered row changed (hot), then once a List.QUIET s (next).
    local tk={next=-math.huge,hot=-math.huge}
    -- Our row's detail writes (the panel's address, the row's id, hot and next as tk's; said).
    local dk={next=-math.huge,hot=-math.huge}
    local function name_title(d)
        if not d then return end
        local now,at=List.clock(),id_of(d)
        if at~=tk.at or last_sel~=tk.sel or last_hover~=tk.hov then
            tk.at,tk.sel,tk.hov,tk.hot=at,last_sel,last_hover,now+List.QUIET
        end
        if now>=tk.hot and now<tk.next then return end
        tk.next=now+List.QUIET
        for _,name in ipairs(List.TITLES) do names.block(child(d,name)) end
        for _,name in ipairs(List.DESCS) do names.desc_block(child(d,name)) end
        if not List.twin_said then
            List.twin_said=true
            log("equip: SB's detail description and its Arabic twin read by name, no walk of the panel")
        end
    end

    -- The live list of the live master, or nil. No walk.
    -- note: say once per master each of WB_Equip_Set and WB_Equip_Inven that does not resolve (the tick's reads).
    -- Made once (a function made at each call was garbage each frame through selected()).
    local function need(note,w,name)
        local x=w and child(w,name)
        if note and w and not x and not missing[name] then
            missing[name]=true
            log('equip: '..name..' not found in this pause menu')
        end
        return x
    end
    -- Measured in game (list 0.5 KB a pass idle): the three widgets kept by the master's address, read again
    -- through the fields once a List.QUIET s (each field read made a new object).
    local wk={}
    local function widgets(note)
        local m=o.master and U.valid(o.master())
        if not m then return nil end
        local at,now=id_of(m),List.clock()
        if at~=nil and wk.at==at and now<wk.till and U.valid(wk.set) and U.valid(wk.inven) and U.valid(wk.lv) then
            return m,wk.set,wk.inven,wk.lv
        end
        local set=need(note,m,'WB_Equip_Set')
        local inven=need(note,set,'WB_Equip_Inven')
        local lv=child(inven,'ListView_Inven')
        if lv then wk.at,wk.set,wk.inven,wk.lv,wk.till=at,set,inven,lv,now+List.QUIET else wk.at=nil end
        return m,set,inven,lv
    end
    -- The list the tick read (its full name checked once a pass there), by address in the reads between.
    local l_at=nil
    local function live_list()
        local _,_,_,lv=widgets()
        if lv and l_at~=nil and id_of(lv)==l_at then return lv end
    end
    -- The items are read once a closet pass (o.pass: its number, nil outside one) and shared by the tick,
    -- hovered, native and worn_alias (GetListItems marshals every row; five reads a pass in). A fill reads again.
    -- Measured in game (l_split 0.6-0.7 KB a pass on an idle open list, 39-78 ms with the collector at a list
    -- open): a read that finds the same objects at the same places as the last split (by address: the list holds
    -- them) keeps its tables, no row table made; the worn row is read again (SB's equip changes a flag, not a row).
    -- Said once a Lua load (List.split_said).
    -- SB's blank entries (List.EMPTY) are read by class when the rows change, never on a pass over the
    -- same rows. empty: the class, false when it does not resolve (said once; every item is then a row, as before).
    local empty,blanks_said=nil,{}
    local function blank(x)
        if empty==nil then
            local ok,c=pcall(U.find,List.EMPTY)
            empty=ok and c or false
            if not empty then log('equip: '..List.EMPTY..' not found: blank entries count as SB rows') end
        end
        if not empty then return false end
        local ok,yes=pcall(x.IsA,x,empty) -- Review: no closure an item at a split.
        return ok and yes==true
    end
    -- Measured in game (l_split 15-29 KB a pass on the 237 rows of an idle Nano Suit list, 1.8 on the Earrings
    -- list): GetListItems marshals every row at each read. A read rests it while SB's row count (GetNumItems), its
    -- SortIndex and the engine index of SB's first row and of our first row (GetIndexForItem) stay as at the last items
    -- read, for at most List.AGAIN s: SB's rebuild, sort or refill moves one of them. [V Ghidra 26123051: GetNumItems'
    -- exec 0x143d4b500 answers the items' count +0x818, blanks included; GetIndexForItem's exec 0x143d4b3e0 compares
    -- the items' pointers (+0x810) and answers -1 for one not there, with no read of the item.] Said once a Lua load.
    local function sort_now()
        local _,_,inven=widgets()
        local ok,v=pcall(sort_of,inven)
        return ok and v or nil
    end
    -- Review: a rest only on a still read (still_read above); a read after input reads the items. One line
    -- a Lua load.
    -- Measured in game (l_split 0.4 KB a pass on the idle Nano Suit Custom list, about one items read a list
    -- read): under a closet page (hiding) SB's hidden list takes none of the user's input (our page has it), so its
    -- reads rest as still reads do. A rest that fails there names its check once a Lua load (the next game check).
    -- Measured in game (l_split 0.4 KB a pass on the idle Custom list, 0.1 on SB's shown lists): under a closet
    -- page the two place reads of the rest (GetIndexForItem, a new engine function each read) come once a List.QUIET
    -- s; each pass reads SB's count and SortIndex and checks that both first rows still live (IsValid: no garbage).
    local function placed(lv,m,hid)
        local now=List.clock()
        if not (hid and m.qt and now<m.qt) then
            m.qt=now+List.QUIET
            return same_rows(lv,m)
        end
        if not List.place_said then
            List.place_said=true
            log("equip: SB's hidden list's first rows' places read once a List.QUIET s under a closet page")
        end
        return tonumber(lv:GetNumItems())==#m.all and (m.sb[1]==nil or U.valid(m.sb[1].o)~=nil)
            and (m.mine[1]==nil or U.valid(m.mine[1].o)~=nil)
    end
    local function rests(lv,at)
        local m=memo
        if not (m.all and m.at==at and List.clock()<m.till) then return false end
        local hid=hiding()
        if not (still_read or hid) then
            if not List.input_said then
                List.input_said=true
                log("equip: SB's list items read at a read after input, rested on still reads only")
            end
            return false
        end
        local ok,same=pcall(placed,lv,m,hid)
        local si=ok and same and sort_now()
        if not (ok and same and si==m.si) then
            if hid and not List.hid_said then
                List.hid_said=true
                log(("equip: SB's hidden list under a closet page read again: %s"):format(not ok
                    and 'its rows did not read: '..tostring(same) or not same and 'its count or first rows moved'
                    or ('its SortIndex %s, was %s'):format(tostring(si),tostring(m.si))))
            end
            return false
        end
        if hid and not still_read and not List.hid_rest_said then
            List.hid_rest_said=true
            log("equip: SB's hidden list under a closet page rests on reads after input too")
        end
        if not List.rest_said then
            List.rest_said=true
            log("equip: SB's list items read once a List.AGAIN s while its count, sort and first rows stay")
        end
        return true
    end
    local function split(lv)
        local p,at=pass(),id_of(lv)
        if p~=nil and memo.p==p and memo.at==at then return memo.sb,memo.mine end
        if rests(lv,at) then memo.p,memo.worn=p,nil; return memo.sb,memo.mine end
        -- Game test of 5f30b9edc: F on SB's own sort is no input of ours. SB's sort step FUN_141dcda10 never clears the
        -- list: it calls FUN_141dcac30 with 0 as its third argument (R8D, 0x141dcdb06), which sends each row's data for
        -- its index (FUN_141fd2830, op 0xb), then a refresh (FUN_141fd2380, op 6). The data is copied into the item
        -- already at that index (FUN_1424df810: the list's items at +0x810), an entry that draws it takes it again
        -- and the refresh starts at the list's top (FUN_143cb0090) [V Ghidra 26123051]. So the items stay at their
        -- places whatever SB's row count (this memo stays): the still reads kept our old row, its text in SB's panel
        -- and the old stars. The reads for a List.QUIET s after a sort are read as after input: SB selects its row and
        -- draws its entries again in them. One line a Lua load.
        local si=sort_now()
        if memo.at==at and memo.si~=nil and si~=memo.si then
            if still_read and not List.sorted_said then
                List.sorted_said=true
                log(("equip: SB's sort (SortIndex %s to %s) with no input: the list read as after input for %.1f s")
                    :format(tostring(memo.si),tostring(si),List.QUIET))
            end
            sort_hot,still_read=List.clock()+List.QUIET,false
        end
        local xs=items_of(lv)
        local all=memo.at==at and memo.all or NONE
        -- Measured in game (l_split 3 to 7 ms with the collector at list opens; over engine-like fakes 20 KB a
        -- read of a 276-row list while our fill adds its chunks): the leading items at the same places as at the last
        -- split keep their tables and their kind (mine, blank), so only the items after them are read for their kind.
        local keep,n=0,math.min(#all,#xs)
        while keep<n and all[keep+1].at==id_of(xs[keep+1]) do keep=keep+1 end
        if keep==#all and keep==#xs and memo.all then
            memo.p,memo.worn,memo.si,memo.till=p,nil,si,List.clock()+List.AGAIN
            if not List.split_said then
                List.split_said=true
                log('equip: list rows unchanged since the last read: their tables kept')
            end
            return memo.sb,memo.mine
        end
        if keep>0 and not List.prefix_said then
            List.prefix_said=true
            log('equip: the list rows at their places since the last read keep their tables and kinds')
        end
        -- The last split's list of all rows is cut back to the kept ones and goes on (no new list a read); its list of
        -- SB's rows too when SB's rows are the same.
        local rows=keep>0 and all or {}
        for i=#rows,keep+1,-1 do rows[i]=nil end
        local mine,blanks,nsb,fresh={},0,0,false
        for i,x in ipairs(xs) do
            local r=rows[i]
            if i>keep then
                r={o=x,i=i,at=id_of(x)}
                if ours(x) then r.mine=true elseif blank(x) then r.blank=true else fresh=true end
                rows[i]=r
            end
            if r.mine then mine[#mine+1]=r
            elseif r.blank then blanks=blanks+1
            else nsb=nsb+1 end
        end
        local sb=memo.sb
        if fresh or not sb or nsb~=#sb or keep==0 then
            sb={}
            for _,r in ipairs(rows) do if not (r.mine or r.blank) then sb[#sb+1]=r end end
        end
        memo={p=p,at=at,sb=sb,mine=mine,all=rows,blanks=blanks,si=si,till=List.clock()+List.AGAIN}
        return sb,mine
    end
    -- SB's texts back. sb_row: SB's own row is hovered, SB set the panel's visibility for it: left alone. Else
    -- (off the list, stop) the visibility SB had back while the panel still reads ours.
    local function show_detail(set,sb_row)
        detail.give_back()
        if not hid then return end
        local d=child(set,'WB_DetailSelect')
        if not sb_row and d and full(d)==hid.full and d:GetVisibility()==SHOWN then d:SetVisibility(hid.vis) end
        hid=nil
    end
    local function off(set)
        up,aimed=false,false
        show_detail(set)
        lk.imgs,lk.s,lk.e=nil,nil,nil -- Off the list SB's style draws its entries; no colour written.
        return nil
    end
    -- The focused SB LookButton (only WB_Equip_LookButton1..7 by name), noted off a list.
    -- Measured in game (7 to 14 focus calls each read off a list): the tab and its seven buttons kept by the
    -- master's address; nothing asked while the tab holds no focus; the last noted button asked first.
    local bk={}
    local function focused_button(b) return b and (b:HasKeyboardFocus() or b:HasFocusedDescendants()) end
    local function note_button(set,m)
        local at=id_of(m)
        local main=bk.at==at and U.valid(bk.main)
        if not main then
            main=child(set,'WB_Equip_MainTab')
            bk={at=at,main=main}
            for n=1,7 do bk[n]=child(main,'WB_Equip_LookButton'..n) end
        end
        if not main or not main:HasFocusedDescendants() then return end
        if button and focused_button(U.valid(bk[button])) then return end
        for n=1,7 do
            if focused_button(U.valid(bk[n])) then button=n; return end
        end
    end
    local function same_set(a,b)
        for x in pairs(a) do if not b[x] then return false end end
        for x in pairs(b) do if not a[x] then return false end end
        return true
    end
    local function intact(sb,mine)
        if not (filled or pend) or #mine~=#kept then return false end
        local last_sb=sb[#sb] and sb[#sb].i or 0
        for k,m in ipairs(mine) do
            if m.i<last_sb or id_of(m.o)~=kept[k].at then return false end -- Held by the list: never freed.
        end
        return true
    end
    -- Up to List.CHUNK rows (and List.BUDGET s) of the running fill into lv (SB's row's props read once a step); the fill ends with the
    -- icons of the drawn rows and a selection asked meanwhile.
    -- t0: the clock its budget counts from (default now). Measured in game (l_hover 9-12 ms at list opens, the fill
    -- step's budget on top of the tick's reads before it): the list's tick hands its own start.
    local function step_fill(lv,t0)
        local p=pend
        t0=t0 or List.clock()
        -- Measured in game (list 120-155 ms on a sort step): a fill runs in stages, each frame to List.BUDGET s:
        -- SB's rows' aliases read, our rows listed (o.rows), our old rows taken out (from the end, so kept and the
        -- list stay alike), then the new ones added. Our old rows stay drawn until the new ones are listed.
        if p.stage=='owned' then
            local sb=p.sb
            while p.j<=#sb do
                if p.j>1 and List.clock()-t0>=List.BUDGET then return end
                local x=U.valid(sb[p.j].o)
                p.j=p.j+1
                local a=x and U.text(x.ItemAlias)
                if a then p.owned[a]=true end -- nil: not read.
            end
            p.stage='rows'
            if List.clock()-t0>=List.BUDGET then return end
        end
        if p.stage=='rows' then
            -- Review of 3ccb8ce8: o.rows (closet/equip/rows.lua over the model) runs whole in its frame. Offline it
            -- takes about 3.5 ms for 600 fits (list_test.lua the_rows_stage_of_600_fits_fits_the_budget); a game
            -- frame where it takes more than List.BUDGET is logged with its time and row count.
            local r0=List.clock()
            local l=listed
            if l and l.kind==kind and r0<l.at+List.RELIST and same_set(l.owned,p.owned) then
                p.rows,p.stage=l.rows,'remove' -- No listing again.
                for prop,fn in pairs(marks_since) do if p.marks[prop]==nil then p.marks[prop]=fn end end
                if not l.said then
                    l.said=true
                    log(('equip: %s list filled again with the rows of its last listing (%d rows): not listed again')
                        :format(tostring(kind),#l.rows))
                end
            else
                p.rows,p.stage=o.rows(kind,p.owned) or {},'remove'
                listed,marks_since={kind=kind,owned=p.owned,rows=p.rows,at=r0},{}
                local took=List.clock()-r0
                if took>List.BUDGET then log(('equip: our %s rows listed in %.1f ms (%d rows)'):format(tostring(kind),
                    took*1000,#p.rows)) end
            end
            if List.clock()-t0>=List.BUDGET then return end
        end
        if p.stage=='remove' then
            filled=false
            while #kept>0 do
                if List.clock()-t0>=List.BUDGET then return end
                local m=kept[#kept]
                kept[#kept]=nil
                local x=U.valid(m.o)
                if x then lv:RemoveItem(x) end
            end
            -- The next split reads the items again (no rest); the rows still at their places keep their
            -- tables.
            p.stage,memo.p,memo.till='add',nil,-math.huge
            if List.clock()-t0>=List.BUDGET then return end
        end
        local src=p.src and U.valid(p.src)
        local props=src and List.props(src)
        for k=1,List.CHUNK do
            if k>1 and List.clock()-t0>=List.BUDGET then break end
            local row=p.rows[p.i]
            if not row then break end
            p.i=p.i+1
            local x=List.make_row(cls,lv,props)
            if x then
                x.ItemName=FText(row.text or '')
                x.ItemAlias=FName('None')
                x.IconAssetPath=placeholder(row) or x.IconAssetPath
                x.Equiped=row.worn==true
                x.bFavorites=row.fav==true
                x.SlotType=List.SLOT[kind]
                x.RedDotState=2 -- No red dot: SB's normal rows read 2.
                for prop,fn in pairs(p.marks) do
                    local v=fn(row)==true
                    x[prop]=v
                    if prop=='Equiped' then row.worn=v or nil end -- The page reads row.worn.
                end
                lv:AddItem(x)
                kept[#kept+1]={o=x,full=full(x),at=id_of(x),row=row}
                if p.want==row.id then lv:BP_SetSelectedItem(x); p.want=nil; hv,sl={},{} end
            end
        end
        if p.i<=#p.rows then return end
        -- Game check (test-all, 9 Dec: the idle 1111-row Nano Suit list filled again each 1.3 s, 'our rows moved
        -- (1105 in the list, 1111 kept)'): SB's blank padding keeps the item count while our chunks go in, so a
        -- rested split still holds a read from before them; the next split after the fill reads the items again.
        pend,filled,memo.p,memo.till=nil,true,nil,-math.huge
        icons_ahead(lv,nil)
    end
    local function fill(lv,sb,mine,t0)
        -- Our rows as the list holds them now (SB's refill moved them, a fill stopped before): kept names them, the
        -- entries known by address keep their rows, so the removal stage takes each out.
        if not intact(sb,mine) then
            local by={}
            for _,k in ipairs(kept) do if k.at~=nil then by[k.at]=k end end
            local now={}
            for i,m in ipairs(mine) do local at=id_of(m.o); now[i]=by[at] or {o=m.o,at=at} end
            kept,filled=now,false
        end
        -- The items read again at the next split (no rest), the rows at their places keep their tables.
        dirty,memo.p,memo.till=false,nil,-math.huge
        -- Our row selected at the last read gets the selection back, unless SB sorted its list since the last
        -- fill (SB's sort selects its own row: the preview follows it).
        -- That selection starts no rebuild of SB's [V Ghidra 2 Dec 2026]: SBO_EquipInven_SelectRow
        -- (0x141dcd260) on an index past its native count (cmp [inven+0x200] at 0x141dcd32b) only calls
        -- SBO_EquipInven_SetIndicator (call at 0x141dcd3f6: the bar and detail notifications). SB's list refresh
        -- FUN_141dcb0b0 has one direct caller, the equip logic's handler FUN_141db2df0 (call at 0x141db31e0), which
        -- then selects SB's own stored row (FUN_141fd25d0 of inven+0x2b8): the highlight and studio jump to SB's row.
        local _,_,inven=widgets()
        local got,si=pcall(function() return inven and tonumber(inven.SortIndex) end)
        si=got and si or nil
        local want=pend and pend.want or (si==fill_si and sel_id) or nil
        fill_si=si
        pend=nil
        local src=sb[1] and sb[1].o
        cls=src and U.valid(src:GetClass()) or U.valid(cls)
        if not cls then
            if not said then said=true; log('equip: no row class yet') end
            return
        end
        base=#sb
        marked=false
        pend={stage='owned',sb=sb,j=1,owned={},i=1,src=src,marks={},want=want}
        step_fill(lv,t0)
    end
    -- The engine index of the last drawn entry of lv (shown: its drawn entries, else read now), -1 with none drawn,
    -- nil when it does not read (every row then gets its icon, as before the lazy icons).
    local function last_drawn(lv,shown)
        local found,lib=pcall(U.find,ENTRY_LIB)
        if not (found and lib) then return nil end
        local last=-1
        local ok=pcall(function()
            if not shown then
                shown={}
                U.each(lv:GetDisplayedEntryWidgets() or {},function(_,e) shown[#shown+1]=U.valid(e) end)
            end
            for _,e in ipairs(shown) do
                local it=U.valid(lib:GetListItemObject(e))
                local i=it and tonumber(lv:GetIndexForItem(it))
                if i and i>last then last=i end
            end
        end)
        return ok and last or nil
    end
    -- Measured in game (list 47 ms, the fill's icon reads and a redraw): the reads stop at closet/pace.lua's budget
    -- after one row and go on at the next read; the entries are made again in a call with no read.
    function icons_ahead(lv,shown)
        local last=last_drawn(lv,shown) or math.huge
        local read=false
        icons_left=false
        Pace.start(List.clock)
        local fine,e=pcall(function()
            for k,kk in ipairs(kept) do
                local at=base+k-1
                if at>last+List.AHEAD then break end
                if not kk.iconed then
                    if read and Pace.over() then icons_left=true; return end
                    if not read and o.room and not o.room() and room_waits<List.ROOM_WAIT then
                        room_waits,icons_left=room_waits+1,true
                        if not List.room_said then
                            List.room_said=true
                            log("equip: our rows' icon reads wait for a pass with room")
                        end
                        return
                    end
                    room_waits=0
                    read,kk.iconed=true,true
                    local x=U.valid(kk.o)
                    local p=x and icon(kk.row)
                    if p then
                        x.IconAssetPath=p
                        redraw_due=redraw_due or at<=last
                    end
                end
            end
        end)
        Pace.stop()
        if not fine then error(e,0) end
        if redraw_due and read then icons_left=true -- Drawn at the next read.
        elseif redraw_due then redraw_due=false; redraw(lv) end
    end

    -- A refill of a list found not intact counted and its cause said (the first one of a list open, then one line
    -- a List.SAY s while they go on): SB rebuilt its list (none of our rows in it) or our rows moved.
    function refilled(sb,mine)
        if not (filled or #kept>0) then return end -- The list's first fill.
        local now=List.clock()
        rf.n=rf.n+1
        if rf.said and now<rf.at+List.SAY then return end
        local cause=#mine==0 and "SB rebuilt its list (none of our rows in it)"
            or ('our rows moved (%d in the list, %d kept)'):format(#mine,#kept)
        log(('equip: %s list filled again %d time(s)%s: %s, %d SB row(s); the selection on %s at the last read')
            :format(tostring(kind),rf.n,rf.said and (' in %.1f s'):format(now-rf.at) or '',cause,#sb,
            tostring(sel_id or "SB's row")))
        rf.n,rf.at,rf.said=0,now,true
    end
    local self={}
    function self.row_class() return U.valid(cls) end
    -- SB's item is the one SB has equipped: its badge is on, or a comrade's closet outfit took it off (sb_badge).
    local function sb_own(x) return x.Equiped==true or gone~=nil and U.text(x.ItemAlias)==gone end
    -- Our row at the selection and its index, or nil and SB's index (-1: none). Task OL8 (Test-all 2026-12-20, SB's
    -- Exospine list: hover draws a thin outline only, it is not the selection; the detail panel shows the selection):
    -- the hovered entry is read (the detail's hot reads) but never stands in for the selection.
    -- Our row at the selection (the pad's and keys' cursor), or nil. No walk of the list's items (only our kept rows),
    -- so page.lua reads it every frame.
    -- Measured in game (f_send 0.5 KB a pass on the idle Drone list: the hold's level read the selection each
    -- frame): read once a pass; still (the page: no input for its SENSE s) it keeps the last read while the list and
    -- its rows stay (the split's memo) and no selection write of ours came since.
    function self.selected(still)
        local lv=live_list()
        if not lv then return nil end
        local p=pass()
        still=still and List.clock()>=sort_hot
        if sl.lv==l_at and sl.memo==memo and (p~=nil and sl.p==p or still) then sl.p=p; return sl.row end
        local sel=U.valid(lv:BP_GetSelectedItem())
        local row,own=nil,false
        if sel and ours(sel) then
            local at=id_of(sel) -- The list holds it: an address names it.
            for _,k in ipairs(kept) do if k.at==at then row=k.row; break end end
        elseif sel then own=sb_own(sel) end
        sl.p,sl.lv,sl.memo,sl.row,sl.own=p,l_at,memo,row,own
        return row
    end
    -- True when the selection is the row SB itself has equipped (sb_own). selected's read, so page.lua asks it every
    -- frame.
    function self.own_selected(still)
        if not live_list() then return false end
        return self.selected(still)==nil and sl.own==true
    end
    -- True when SB's row at engine index i (0-based, as hovered's) is the one SB itself has equipped.
    function self.own_at(i)
        local lv=live_list()
        if not (lv and i and i>=0) then return false end
        for _,s in ipairs((split(lv))) do
            if s.i==i+1 then return sb_own(s.o) end
        end
        return false
    end
    -- still: the caller's read is still (closet/equip/page.lua's tick: no input for its SENSE s, the pointer still).
    -- Review of a9b2b694: a third value, the selection's index (-1: none); the mouse moves only the hover.
    function self.hovered(still)
        local lv=live_list()
        if not lv then return nil,-1 end
        -- Measured in game (l_hover and read 0.3 KB a pass each on the idle Drone list: the page's read and the
        -- tick each walked the drawn entries' hover): one read a pass; a still read over the same rows keeps the last
        -- (the pointer and the list still, no input). Our own selection writes drop it. Review of 240e9ec5: the
        -- caller says whether its read is still, not the last list tick: a press after a move reads the row now.
        if still~=true and still_read then -- A read after input: SB's items read too (rests) until the next tick.
            still_read=false
            if not List.hover_said then
                List.hover_said=true
                log("equip: a press after a move reads the list's hover now, not the last still tick's")
            end
        end
        local p=pass()
        still=still==true and List.clock()>=sort_hot
        if hv.lv==l_at and hv.memo==memo and (p~=nil and hv.p==p or still) then
            hv.p=p
            return hv.row,hv.at,hv.s
        end
        local h
        local found,lib=pcall(U.find,ENTRY_LIB) -- U.find keeps it while it lives.
        lib=found and lib or nil
        if lib then
            for _,e in ipairs(displayed(lv)) do
                if U.valid(e) and e:IsHovered() then
                    local it=U.valid(lib:GetListItemObject(e))
                    if it then h=lv:GetIndexForItem(it) end
                end
            end
        end
        local sel=U.valid(lv:BP_GetSelectedItem())
        local s=sel and lv:GetIndexForItem(sel) or -1
        last_hover,last_sel=h,s
        local at=s
        local n=self.native()
        local ks=s>=n and kept[s-n+1]
        sel_id=ks and ks.row.id or nil
        local k=at>=n and kept[at-n+1]
        hv.p,hv.lv,hv.memo,hv.row,hv.at,hv.s=p,l_at,memo,k and k.row or nil,at,s
        return hv.row,at,s
    end
    -- Measured in game (a click with the pointer jumped onto a row, no move the list saw, wore the selected row): the
    -- row a press at x, y was on, read at the press (List.pressed decides). Ours (nil for SB's) and its engine index.
    -- nil, -1 and the cause when no row is shown pressed. Last what was read, for the log. rows: RegionList.ROWS. was:
    -- the selection's index before the press (nil: not known), true when the press is already shown to be on a row.
    -- Fifth: List.pressed's last.
    function self.pressed(x,y,rows,was)
        local lv=live_list()
        local found,lib=pcall(U.find,ENTRY_LIB)
        if not (lv and found and lib) then return nil,-1,'its list is gone','nothing read' end
        local n=self.native()
        local r={x=x,y=y,was=was,hovers={},total=tonumber(lv:GetNumItems()) or 0}
        r.filled=r.total-(memo and memo.blanks or 0) -- SB's blank entries come last.
        for _,e in ipairs(displayed(lv)) do
            local it=U.valid(e) and U.valid(lib:GetListItemObject(e))
            local i=it and tonumber(lv:GetIndexForItem(it)) or -1
            if i>=0 then
                r.first,r.last=math.min(i,r.first or i),math.max(i,r.last or i)
                if e:IsHovered() then r.hovers[#r.hovers+1]=i end
            end
        end
        local sel=U.valid(lv:BP_GetSelectedItem())
        r.sel=sel and tonumber(lv:GetIndexForItem(sel)) or -1
        local i,cause,line,none=List.pressed(r,rows)
        local k=i and i>=n and kept[i-n+1]
        if i and i>=n and not k then i,cause=nil,'no row under the pointer' end
        return k and k.row or nil,i or -1,cause,line,none
    end
    -- SB's own row count (items without our mark), 0 off a list.
    function self.native()
        local lv=live_list()
        if not lv then return 0 end
        local sb=split(lv)
        return #sb
    end
    -- SB's sort mode now (WB_Equip_Inven's SortIndex), or nil off a list or when it does not read.
    function self.sort_index() return sort_now() end
    -- The ItemAlias of SB's own row at engine index i (0-based, as hovered's), or nil (one of ours, or none).
    function self.alias_at(i)
        local lv=live_list()
        if not (lv and i and i>=0) then return nil end
        for _,s in ipairs((split(lv))) do
            if s.i==i+1 then return U.text(s.o.ItemAlias) end
        end
        return nil
    end
    -- SB's worn row's ItemAlias and its engine index (0-based), or nil.
    function self.worn_alias()
        local lv=live_list()
        if not lv then return nil end
        local sb=split(lv)
        -- The Equiped flags are read once a pass (the page reads the worn row twice: hover and rules).
        if memo.sb==sb and memo.p~=nil and memo.worn then return memo.worn[1],memo.worn[2] end
        local worn={}
        for _,s in ipairs(sb) do
            if s.o.Equiped==true then worn={U.text(s.o.ItemAlias),s.i-1}; break end
        end
        if memo.sb==sb then memo.worn=worn end
        return worn[1],worn[2]
    end
    -- SB's badge on a comrade's list. on: one of ours is worn, SB's badge goes off (gone keeps its alias; another
    -- alias is SB's own equip after it and stays). Off: gone's badge back unless SB marked another row. True when a
    -- badge changed.
    local function sb_badge(lv,on)
        local changed=false
        if on then
            for _,s in ipairs((split(lv))) do
                local a=U.text(s.o.ItemAlias)
                if s.o.Equiped==true and (gone==nil or a==gone) then gone=a; s.o.Equiped=false; changed=true end
            end
        elseif gone then
            local back=nil
            for _,s in ipairs((split(lv))) do
                if s.o.Equiped==true then back=nil; break end
                if U.text(s.o.ItemAlias)==gone then back=s.o end
            end
            if back then back.Equiped=true; changed=true end
            gone=nil
        end
        if changed then memo.worn=nil end
        return changed
    end
    -- prop set to fn(row)==true on each of our rows that still lives in the live list (the page's worn and
    -- favourite marks). No read of a freed list. On a comrade's list an Equiped mark moves SB's badge (sb_badge). The
    -- drawn entries made again when a value changed. True when an SB badge changed.
    -- (Lily's worn Cindy row had SB's E marker, yet the panel had no Equipped badge and SB's bar said
    -- Equip): an Equiped mark keeps row.worn too, which the page reads for the row's layout and SB's bar. One line a
    -- Lua load.
    function self.mark(prop,fn)
        local lv=live_list()
        if not lv then return end
        if pend then pend.marks[prop]=fn end -- Rows the running fill adds later take it too.
        marks_since[prop]=fn -- A refill from the last listing takes it too.
        local changed,any=false,false
        for _,k in ipairs(kept) do
            local x=U.valid(k.o)
            if x and full(x)==k.full then
                local v=fn(k.row)==true
                if x[prop]~=v then x[prop]=v; changed=true end
                if prop=='Equiped' then k.row.worn=v or nil end
                any=any or v
            end
        end
        if prop=='Equiped' and not List.worn_said then
            List.worn_said=true
            log("equip: our rows' worn state follows the Equiped mark: the panel and SB's bar read it")
        end
        local sb=prop=='Equiped' and Comrades.is(kind) and sb_badge(lv,any)
        if sb then changed=true end
        if changed then redraw(lv) end
        return sb==true
    end
    -- The comrade's closet outfit fit (nil: none) on its Clothes list once our rows are in: our row of fit marked
    -- Equiped and SB's badge off once a fill, the selection on our row and scrolled into view once a list open (the
    -- page then previews it). Display only. True when an SB badge changed (the page reads SB's worn row again).
    function self.aim(fit)
        local lv=filled and Comrades.is(kind) and live_list()
        if not lv then return false end
        if not fit then
            local back=sb_badge(lv,false)
            if back then redraw(lv) end
            return back
        end
        -- Review of 8e457337 (perf): nothing to do once aimed and marked; no row walk on an idle pass. The walk compares
        -- addresses (id_of), no full-name string a row.
        if aimed and marked then return false end
        local mine,took=nil,false
        for _,k in ipairs(kept) do
            if k.row.fit==fit and not mine then
                local x=U.valid(k.o)
                if x and id_of(x)==k.at then mine=x end
            end
        end
        if not mine then return false end
        if not marked then
            marked=true
            took=self.mark('Equiped',function(r) return r.fit==fit end)
        end
        if aimed then return took end
        aimed=true
        lv:BP_SetSelectedItem(mine)
        hv,sl={},{}
        -- Game check of d2520ba1c: ScrollItemIntoView left Lily's worn row (the 9th) half under the list's bottom edge.
        -- The scroll offset counts rows (closet/equip/region_list.lua follow): the row on the last whole one.
        local at=tonumber(lv:GetIndexForItem(mine))
        if at and at>=0 then pcall(function() lv:SetScrollOffset(math.max(0,at-List.FULL+1)) end)
        else pcall(function() lv:BP_ScrollItemIntoView(mine) end) end
        log(('equip: %s list opens on the worn %s row%s'):format(tostring(kind),fit,
            gone and (", SB's "..gone..' badge off') or ''))
        return took
    end
    -- List.lit: the selected entry of our row whose icon is a picture draws it white, at each change of the
    -- selection or of the drawn entries (name_rows), then at each read for List.LIT_FOR s (SB's selected style may come
    -- over a few frames). The entry left behind keeps SB's style (List.lit). A still list reads nothing but a walk the
    -- budget made wait. With sbo closet debug on the first selected entry of ours is dumped once a Lua load
    -- (List.dump).
    local function light(lv)
        local now=List.clock()
        if not lit_due and (still_read or lk.s==last_sel and now>=lk.till) then return end
        lit_due=false
        local s=last_sel or -1
        local n=self.native()
        local k=s>=n and kept[s-n+1] or nil
        local x=k and U.valid(k.o)
        local entry=nil
        local found,lib=pcall(U.find,ENTRY_LIB)
        if x and found and lib then
            for _,e in ipairs(displayed(lv)) do
                local ok,it=pcall(item_of,lib,e)
                if ok and it and id_of(it)==k.at then entry=e end
            end
        end
        local eat=entry and id_of(entry)
        if lk.s~=s or lk.e~=eat then
            if lk.imgs and #lk.imgs>0 and not List.left_said then
                List.left_said=true
                log("equip: the entry our picture left keeps SB's style, no colour given back")
            end
            lk.imgs,lk.s,lk.e,lk.till=nil,s,eat,now+List.LIT_FOR
        end
        if not entry then return end
        if Debug.on and not List.dumped then List.dumped=true; List.dump(entry,tostring(kind)..' list',log) end
        local ok,icon=pcall(icon_of,x)
        if not (ok and List.picture(icon,placeholder(k.row),k.row,log)) then return end
        -- The entry's first walk shares the tick's budget (walk_room); one that waits is due at the
        -- next read, a still one too.
        local walk=not lk.imgs and not List.known(entry,log)
        if walk and not walk_room() then lit_due=true; return end
        local t1=List.clock()
        if List.lit(entry,icon,lk,log,true)==nil then lit_due=true end
        if walk then walked(t1) end
    end
    -- On an open Nano Suit, comrade Clothes, Earring or Face Decorations list: our rows added when missing (none on
    -- Face Decorations), the detail panel written on ours; the kind.
    -- still (closet/equip/page.lua: no input for its SENSE s, the pointer and the wheel still): Measured in game (
    -- list 0.3 KB a pass idle on the top screen, the seven LookButtons asked at each read while a tile of ours held the
    -- focus) off a list the focused LookButton is not asked (the focus moves with input; the reads as the page comes
    -- up count as input).
    function self.tick(still)
        local t_tick=List.clock() -- A fill step's budget counts the tick's reads before it.
        wb.t0,wb.n,wb.last=t_tick,0,0 -- The tick's entry walks share one budget from here.
        still_read=still==true and t_tick>=sort_hot
        local m=o.master and U.valid(o.master())
        if m and named(m,m_named)~=mname then self.forget(); mname,missing=m_named.full,{} end
        local _,set,inven,lv=widgets(true)
        if not m then hid=nil; return off(nil) end
        if not lv then if not still then note_button(set,m) end; return off(set) end -- The Hair Salon: no WB_Equip_Inven.
        -- Under a closet page the state stays as before it: a region page shows SB's list frame over the grid itself.
        if not hiding() then up=inven:IsVisible() end
        if not up then
            if not still then note_button(set,m)
            elseif not List.button_said then
                List.button_said=true
                log('equip: the focused LookButton not asked on still reads off a list')
            end
            return off(set)
        end
        if named(lv,l_named)~=lname then
            kept,filled,lname,pend,named_at,listed,keyed=({}),false,l_named.full,nil,{},nil,{}
            walk_q,walk_i={},1
            -- Review: List.lit's Images kept by the old list's entry address are dropped with that list.
            if lk.imgs and not List.lk_said then
                List.lk_said=true
                log("equip: SB's list changed: our lit picture's Images go with the old list")
            end
            lk,lit_due={till=-math.huge},false
        end
        l_at=id_of(lv)
        local sb,mine=split(lv)
        local k=sb[1] and List.BY_SLOT[tonumber(sb[1].o.SlotType)]
        if not sb[1] then k=List.BUTTONS[button] end
        lap('l_split')
        -- Measured in game (l_names 2.8 KB a pass on the Earrings Custom page): under a closet page SB's list is
        -- hidden (closet/equip/page.lua): its drawn entries are read for neither names nor the hover. The first read
        -- after the page closes reads them.
        local hide=hiding()
        if hide and not List.hide_said then
            List.hide_said=true
            log("equip: SB's hidden list under a closet page: its drawn entries not read")
        end
        if not hide then name_rows(lv,sb,k) end
        lap('l_names')
        if not k then
            if not said_kind then -- What the read saw, once a Lua load (the refused camera of fix).
                said_kind=true
                log(('equip: list shows but no kind: SlotType %s of the first of %d SB rows, focused LookButton %s')
                    :format(sb[1] and tostring(sb[1].o.SlotType) or 'none',#sb,tostring(button or 'none')))
            end
            off(set)
            -- A list of no closet kind (an Exospine or Gear list): SB's detail title still gets words for a raw key.
            name_title(not hiding() and child(set,'WB_DetailSelect'))
            return nil
        end
        if (memo.blanks or 0)>0 and not blanks_said[k] then -- One line a kind a Lua load.
            blanks_said[k]=true
            log(("equip: %s list holds %d blank row(s) of SB's (SBListViewEmptyItem) after %d SB row(s): not SB rows")
                :format(k,memo.blanks,#sb))
        end
        -- Another list (LB/RB) opens on its own worn row.
        -- Review of 8e457337: the badge taken off on the last kind's list is not this list's.
        if k~=kind then kind,filled,pend,aimed,gone,sel_id,rf=k,false,nil,false,nil,nil,{n=0,at=-math.huge} end
        -- A running fill goes on (its stages keep the list as it found it); a list not intact after it is filled again.
        if dirty then fill(lv,sb,mine,t_tick)
        elseif not pend and not intact(sb,mine) then
            refilled(sb,mine)
            fill(lv,sb,mine,t_tick)
        elseif pend then step_fill(lv,t_tick) end
        if pend and not List.tick_budget_said then
            List.tick_budget_said=true
            log("equip: a fill step's budget counts the list tick's reads before it")
        end
        local row=not hide and self.hovered(still_read) or nil
        if not hide then
            local fine,e=pcall(light,lv)
            if not fine and not List.light_said then
                List.light_said=true
                log('equip: our picture not lit on the selected entry: '..tostring(e))
            end
        end
        lap('l_hover')
        local d=not hide and child(set,'WB_DetailSelect') or nil
        -- No write under a closet page: it hid the panel (page.lua) and our selected row would show it again.
        if row and d and not hiding() then
            -- Measured in game (l_detail 8-9 KB a pass idle on our row, up to 15 ms a read): our row's panel is
            -- written at each read for List.QUIET s after the row or the panel changed (SB's refill writes over it
            -- then), then once a List.QUIET s.
            local now,at=List.clock(),id_of(d)
            if at~=dk.at or row.id~=dk.id then dk.at,dk.id,dk.hot=at,row.id,now+List.QUIET end
            if now<dk.hot or now>=dk.next then
                dk.next=now+List.QUIET
                -- A rest write past the hot window writes only when SB wrote over ours (List.holds).
                if now<dk.hot or not List.holds(d,row,log) then
                    List.detail(d,detail,row,function(vis) hid=hid or {full=full(d),vis=vis} end,'custom',log)
                end
            elseif not dk.said then
                dk.said=true
                log("equip: our row's detail panel rests between writes once a List.QUIET s")
            end
        else dk.id=nil end -- Off our row or under a closet page: the next write on our row at once.
        if not row then
            show_detail(set,true); name_title(not hiding() and d)
            List.learn(not hiding() and d) -- SB's row: what SB does not draw on a real item.
        end
        lap('l_detail')
        return kind
    end
    function self.refresh() dirty,listed=true,nil end
    -- (game check of 43ebf5e7: after Take picture on Lily's Cindy row the highlight went to row 1, SB's Rainy Day,
    -- and the studio showed it): Make preview's new icon of fit goes on our rows of fit in place (o.icon), with no
    -- refill, so the selection stays on the row pictured. A row whose icon is not read yet reads it at its turn.
    -- With tex (the new picture's texture) each drawn entry of those rows takes it on the Images that drew the old
    -- icon (List.rebrush); the entries are made again only when a drawn entry had none. The count of rows given it.
    function self.reicon(fit,tex)
        local lv=live_list()
        if not lv then return 0 end
        local n,was=0,{}
        for _,k in ipairs(kept) do
            local x=k.iconed and k.row.fit==fit and U.valid(k.o)
            local p=x and icon(k.row)
            if p then
                local ok,old=pcall(function() return U.text(x.IconAssetPath) end)
                was[id_of(x)]=ok and old or false
                x.IconAssetPath=p; n=n+1
            end
        end
        local drawn,brushed,bare=0,0,0
        local lit=nil -- After a picture: the selected entry and its Images given the new picture.
        if n>0 and tex then
            local found,lib=pcall(U.find,ENTRY_LIB)
            local oks,sel=pcall(function() return U.valid(lv:BP_GetSelectedItem()) end)
            local sat=oks and sel and id_of(sel) or nil
            for _,e in ipairs(found and lib and displayed(lv) or {}) do
                local ok,it=pcall(function() return U.valid(lib:GetListItemObject(e)) end)
                local old=ok and it and was[id_of(it)]
                if old~=nil then
                    local imgs=id_of(it)==sat and {} or nil
                    local m=old and List.rebrush(e,old,tex,imgs) or 0
                    drawn,brushed=drawn+1,brushed+m
                    if m==0 then bare=bare+1 end
                    if imgs and #imgs>0 then lit={e=e,imgs=imgs} end
                end
            end
        end
        local regen=n>0 and (not tex or bare>0)
        if regen then redraw(lv)
        elseif lit then
            -- After a picture (the selected row pictured drew its new picture dark until the
            -- selection moved): the selected entry's Images that took the picture draw white now, then at the next
            -- reads for List.LIT_FOR s (light), as after a change of the selection.
            lk.imgs,lk.s,lk.e,lk.till,lit_due=lit.imgs,last_sel or -1,id_of(lit.e),List.clock()+List.LIT_FOR,true
            pcall(List.lit,lit.e,nil,lk,log)
            if not List.relit_said then
                List.relit_said=true
                log('equip: the selected entry given a new picture draws it white at once (after a picture)')
            end
        end
        log(('equip: %s icon read again on %d row(s) of the list, no refill; %d drawn entry(ies), %d Image(s) given the '
            ..'new picture, %d with none%s'):format(tostring(fit),n,drawn,brushed,bare,
            regen and ': entries made again' or ''))
        return n
    end
    -- A fill runs (closet/equip/page.lua steps it each frame); fill_step adds its next chunk to the live list.
    -- A walk of an entry's Images goes on the same way (List.WALKS).
    function self.filling() return pend~=nil or next(List.WALKS)~=nil end
    -- Review of 8e457337: aim took SB's badge off on a comrade's list and a refill runs (SB's fresh rows carry SB's
    -- badge again until aim marks the filled list). Answers the alias of that badge, else false: the page takes another
    -- alias for SB's equip after a press of the player's only (pace.settle_new).
    function self.settling() return gone~=nil and not filled and gone end
    function self.fill_step()
        List.walk_on()
        local lv=pend and live_list()
        if lv then step_fill(lv) end
    end
    -- The selection put on our row with this id in the live list (after a refill made new row objects); none: nothing.
    function self.select_id(id)
        if not live_list() then return end
        for _,k in ipairs(kept) do
            local x=k.row.id==id and U.valid(k.o)
            if x and full(x)==k.full then
                live_list():BP_SetSelectedItem(x)
                hv,sl={},{}
                return
            end
        end
        if pend then pend.want=id end -- Not in yet: selected when the running fill adds it.
    end
    -- Every kept object dropped with no engine call (the master may be freed); the row class stays.
    function self.forget()
        kept,kind,filled,dirty,lname,hid,up,rows_n,l_at,memo,pend=({}),nil,false,false,nil,nil,false,nil,nil,{},nil
        de,entries_at,items_at,redrawn,slice_at,walk_q,walk_i={e={}},{},{},false,-math.huge,{},1
        wk,bk,named_at,listed,marks_since,keyed={},{},{},nil,{},{}
        tk={next=-math.huge,hot=-math.huge}
        dk={next=-math.huge,hot=-math.huge}
        detail.forget()
        last_hover,last_sel=nil,nil
        hv,sl,nm_memo={},{},nil
        aimed,marked,gone=false,false,nil
        sel_id,rf,sort_hot=nil,{n=0,at=-math.huge},-math.huge
        lk,lit_due={till=-math.huge},false -- No engine call: the master and its entries may be freed.
        star_q,star_i={},1
        -- Review of 3c50eee8: the entries' records and the stars Hidden (List.IMAGES, GRADES, STARS) end with the list:
        -- a new pause menu (the tick's master change; the engine frees the old one's entries) or sbo off (stop). A
        -- region page's forget keeps them: SB's list and the stars it gives back may live on.
        List.WALKS={}
        if next(List.IMAGES) or next(List.GRADES) or next(List.STARS) then
            List.IMAGES,List.GRADES,List.STARS={},{},{}
            if not List.dropped_said then
                List.dropped_said=true
                log("equip: the entries' kept Images and Hidden stars dropped with the list")
            end
        end
    end
    -- Our rows out of SB's live list, its detail panel's visibility back, then forget.
    function self.stop()
        local _,set,_,lv=widgets()
        if lv and full(lv)==lname then
            for _,k in ipairs(kept) do
                local x=U.valid(k.o)
                if x and full(x)==k.full then lv:RemoveItem(x) end
            end
        end
        if set then show_detail(set) end
        self.forget()
    end
    return self
end

return List
