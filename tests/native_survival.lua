local start,tick,open,click,salvaged,icarus
local spawned=0
local docked=nil
local range=10
local victories=0
store={}
game={
 stations=function() return {{id=7,name="Test station",alive=true,sector=1}} end,
 ship_info=function() return {sector=1,docked_at=docked} end,
 distance=function() return {km=range} end,
 on=function(event,fn) if event=="start" then start=fn elseif event=="salvaged" then salvaged=fn end end,
 spawn_wreck=function(t) assert(t.near=="player"); spawned=spawned+1; return true end,
 every=function(n,fn) assert(n==1); tick=fn end,
 message=function() end,
 panel_set=function(t) assert((t.id=='hellion' or t.id=='icarus') and t.set.oxygen); return false end,
 panel=function() end,
 hotkey=function(t) if t.id=='icarus_controls' then icarus=t.on_press else open=t.on_press end end,
 window=function(t) assert(t.pause==false); click=t.on_action end,
 window_set=function(t) assert(t.id=='icarus_controls' and t.set.status); return true end,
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

store={}; start(); icarus(); local i=store.icarus
assert(i.seconds==60 and i.outcome=="active")
docked=7; range=0; for n=1,12 do tick() end
assert(i.samples==12); docked=nil; range=5; tick(); assert(i.outcome=="active")
i.seconds=119; docked=7; range=0; tick(); assert(i.periapsis_seen)
docked=nil; range=1; local heat=i.heat; tick(); assert(i.outcome=="active" and i.heat>heat)
range=5; tick(); assert(i.outcome=="rescued")
store={}; start(); icarus(); i=store.icarus; i.seconds=119; i.heat=99; docked=7; range=0; tick(); assert(i.outcome=="lost" and i.warning=="critical")
start(); assert(store.icarus==i)
print("Icarus orbital hazard tests passed")
