local start,tick,open,click,salvaged,icarus,mined
local timers={}
local px=0
local spawned=0
local docked=nil
local range=10
local victories=0
store={}
game={
 stations=function() return {{id=7,name="Test station",alive=true,sector=1}} end,
 ship_info=function() return {sector=1,docked_at=docked,live=true,x=px,y=0,z=0} end,
 distance=function() return {km=range} end,
 on=function(event,fn) if event=="start" then start=fn elseif event=="salvaged" then salvaged=fn elseif event=="mined" then mined=fn end end,
 spawn_wreck=function(t) assert(t.near=="player"); spawned=spawned+1; return true end,
 every=function(n,fn) assert(n==1); timers[#timers+1]=fn; tick=function() for _,f in ipairs(timers) do f() end end end,
 message=function() end,
 panel_set=function(t) assert((t.id=='hellion_mining' and t.set.dust) or ((t.id=='hellion' or t.id=='icarus') and t.set.oxygen)); return false end,
 panel=function() end,
 hotkey=function(t) if t.id=='icarus_controls' then icarus=t.on_press elseif t.id=='derelict_controls' then derelict=t.on_press elseif t.id=='economy_controls' then infrastructure=t.on_press else open=t.on_press end end,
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

store={}; docked=nil; px=0; start()
mined{ware="ore",amount=5}; assert(store.mining.dust==15)
tick(); assert(store.mining.dust==16)
px=3; tick(); tick(); assert(store.mining.outcome=="clear")
px=0; mined{ware="ore",amount=5}; store.mining.dust=99; tick()
assert(store.mining.outcome=="failed")
print("Mining exposure and physical retreat tests passed")

store={}; start(); open(); s=store.hellion
assert(s.systems.reactor==100 and s.priority=="life_support")
click{id="fix_reactor"}; assert(s.kits==1)
s.systems.cooling=0; s.heat=80; tick()
assert(s.systems.reactor<100 and s.systems.life_support<100 and s.systems.battery<100)
click{id="fix_cooling"}; assert(s.systems.cooling==35 and s.kits==0)
click{id="fix_reactor"}; assert(s.systems.reactor<100 and s.kits==0)
click{id="priority"}; assert(s.priority=="cooling")
start(); assert(store.hellion==s and s.priority=="cooling")
print("Engineering cascade, repair costs and persistence passed")

-- Thermal wear survives successful separation and reload; safe range adds none.
store={}; docked=nil; range=10; start(); icarus(); i=store.icarus; s=store.hellion
tick(); assert(s.systems.cooling==100)
i.seconds=119; docked=7; range=0; tick()
assert(s.systems.cooling<100 and s.systems.reactor<100 and s.systems.battery<100)
local damaged=s.systems.cooling
i.samples=12; docked=nil; range=5; tick()
assert(i.outcome=="rescued" and s.systems.cooling==damaged)
start(); assert(s.systems.cooling==damaged)
-- Dust wears filters and cooling, even after Emergency Awakening is won.
store={}; start(); s=store.hellion; s.outcome="rescued"; px=0
mined{amount=5}; store.mining.dust=80; tick()
assert(s.systems.life_support<100 and s.systems.cooling<100 and s.systems.reactor==100)
local filter=s.systems.life_support
px=3; for n=1,12 do tick() end
assert(store.mining.outcome=="clear" and s.systems.life_support==filter)
open(); click{id="fix_life_support"}; assert(s.systems.life_support==100 and s.kits==0)
print("Persistent environmental wear and post-rescue repairs passed")

store={}; docked=nil; start(); open(); s=store.hellion
s.systems.life_support=10; s.systems.cooling=20
click{id="station_service"}; assert(s.kits==1 and s.systems.cooling==20)
click{id="bypass"}; assert(s.bypass==20 and s.battery==20)
click{id="bypass"}; assert(s.battery==20)
click{id="scram"}; assert(not s.generator)
local fuel=s.fuel; tick(); assert(s.bypass==19 and s.fuel==fuel)
start(); assert(s.bypass==19)
docked=7; click{id="station_service"}
assert(s.kits==0 and s.systems.cooling==45 and s.systems.life_support==35 and s.bypass==0)
click{id="station_service"}; assert(s.systems.cooling==45)
print("Emergency shutdown, bypass and docked maintenance passed")

store={}; docked=nil; px=0; start(); s=store.hellion; s.outcome="rescued"
derelict(); click{id="arm"}; salvaged{loot=false}; salvaged{loot=false}
local d=store.derelict
assert(d.caches==2 and d.stability==76 and s.kits==1)
tick(); assert(d.stability==74 and s.systems.life_support<100)
start(); assert(store.derelict==d)
px=3; tick(); assert(d.outcome=="escaped" and s.kits==3 and s.fuel==12)
tick(); assert(s.kits==3)
px=0; derelict(); click{id="arm"}; salvaged{loot=false}
d=store.derelict; d.stability=2; tick()
assert(d.outcome=="failed" and d.caches==0 and s.hull==10 and s.kits==3)
tick(); assert(s.hull==10)
print("Derelict salvage, escape, collapse and persistence passed")

store={}; docked=nil; px=0; start(); s=store.hellion; s.outcome="rescued"
mined{amount=30}; assert(store.economy.ore==0)
px=3; for n=1,10 do tick() end
local e=store.economy
assert(e.ore==30)
salvaged{loot=false}; salvaged{loot=false}; assert(e.components==2)
infrastructure(); click{id="build_refinery"}; assert(e.ore==30)
docked=7; infrastructure(); click{id="build_refinery"}
assert(e.ore==20 and e.components==1 and e.stations["1:7"].refinery)
click{id="build_refinery"}; assert(e.ore==20)
click{id="refine"}; assert(e.ore==15 and e.metal==2)
click{id="refine"}; assert(e.metal==4)
click{id="build_workshop"}; assert(not e.stations["1:7"].workshop and e.metal==4)
start(); assert(store.economy==e)
e.components=3; click{id="build_workshop"}; assert(e.stations["1:7"].workshop and e.metal==0)
click{id="refine"}; local kits=s.kits; click{id="fabricate"}; assert(s.kits==kits+1 and e.metal==0)
docked=8; click{id="refine"}; assert(e.ore==5)
print("Survival economy, station locality and construction costs passed")
