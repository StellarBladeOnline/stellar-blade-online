-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title look's engine calls (online/entry/look/engine.lua) on SB's title movie: its player is found by the name
-- hash each time, never by StaticFindObject's walk and never kept (another object can sit at its address after a map
-- change), and SB's picture is scaled so the movie just covers the screen.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local PLAYER,LAYOUT='/Game/Art/UI/Widget/Lobby/TitleMediaPlayer.TitleMediaPlayer',
    '/Script/UMG.Default__WidgetLayoutLibrary'
local live=nil -- The player in memory.
local size,dpi={X=3840,Y=2160},1
package.loaded['core.unreal']={
    valid=function(x) return x end,
    text=function(x) return x end,
    value_of=function(x) return x end,
    controller=function() return 'pc' end,
    object_at=function(path,pc) assert(path==PLAYER and pc=='pc') return live,true end,
    find=function(path)
        assert(path==LAYOUT)
        return {GetViewportSize=function(_,pc) assert(pc=='pc') return size end,
            GetViewportScale=function() return dpi end}
    end,
}
function StaticFindObject(path) error('walked for '..path) end
local E=require('online.entry.look.engine')
assert(E.PLAYER==PLAYER)
assert(E.movie_url()==nil and E.movie_open('a')==false,'not loaded yet')
local function media(url)
    return {GetUrl=function() return {ToString=function() return url end} end}
end
live=media('one') assert(E.movie_url()=='one')
live=media('two') assert(E.movie_url()=='two','the player of now, not a kept one')
-- WB_Lobby's picture: 4608x2700 units, 30 below the middle, at scale 1.03; ours has to cover the screen and no more.
local set,called=nil,0
local lobby={BinkMedia={SetRenderScale=function(_,v) assert(v.X==v.Y) set=v.X end},
    GetFName=function() return 'WB_Lobby_C_0' end,RefreshTitleMovie=function() called=called+1 end}
local menu={GetOuter=function() return {GetOuter=function() return lobby end} end}
local function near(a,b) return math.abs(a-b)<1e-6 end
E.movie_fit(menu,true) assert(near(set,3840/4608),'16:9: '..set)
size,dpi={X=1920,Y=1080},0.5
E.movie_fit(menu,true) assert(near(set,3840/4608),'1080p: '..set)
size,dpi={X=3440,Y=1440},2/3
E.movie_fit(menu,true) assert(near(set,5160/4608),'21:9: '..set)
size,dpi={X=2560,Y=1600},2/3
E.movie_fit(menu,true) assert(near(set,2460/2700),'16:10: the picture sits 30 low: '..set)
E.movie_fit(menu,false) assert(set==1.03,'as SB has it')
E.movie_stock(menu) assert(called==1)
-- A menu that is not in SB's title widget is not touched.
lobby.BinkMedia=nil
assert(not pcall(E.movie_fit,menu,true))
print('engine_test ok')
