local start,tick,open,click,salvaged
local spawned=0
local victories=0
store={}
game={
 on=function(event,fn) if event=="start" then start=fn elseif event=="salvaged" then salvaged=fn end end,
 spawn_wreck=function(t) assert(t.near=="player"); spawned=spawned+1; return true end,
 every=function(n,fn) assert(n==1); tick=fn end,
 message=function() end,
 panel_set=function(t) assert(t.id=='hellion' and t.set.oxygen); return false end,
 panel=function() end,
 hotkey=function(t) open=t.on_press end,
 window=function(t) assert(t.pause==false); click=t.on_action end,
 window_close=function() end,
 victory=function() victories=victories+1 end
}
dofile("scenario/Hellion/Scripts/main.lua")
start(); open()
local s=store.hellion
assert(s.oxygen==45 and s.hull==30)
tick(); assert(math.abs(s.oxygen-44.5)<0.00001)
assert(spawned==2); click{id="salvage"}; salvaged{loot=true}; assert(s.wrecks==2)
click{id="repair"}; salvaged{loot=false}; click{id="repair"}; salvaged{loot=false}; click{id="repair"}
salvaged{loot=false}
assert(s.hull==90 and s.wrecks==0 and s.kits==0)
tick(); assert(s.outcome=="rescued" and victories==1)
tick(); start(); assert(store.hellion==s and victories==1 and spawned==2)
store={}; start(); open(); click{id="generator"}
for i=1,200 do tick() end
assert(store.hellion.outcome=="lost" and store.hellion.oxygen==0)
print("Native Lua mock survival tests passed")
