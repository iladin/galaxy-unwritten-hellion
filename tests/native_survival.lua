local start,tick,open,click,salvaged,icarus,mined
local timers={}
local px=0
local spawned=0
local docked=nil
local range=10
local victories=0
local fleet={{id=1,name="Wayfarer",hull=100,sector=1,flown=true}}
local ship_km={}
local settings={telemetry=true,companion_notes=true}
local notes,note_calls,exported,exports={},0,nil,0
local export_ok=true
local crew_dock,refuse_keys
local messages={}
local crew
local every2={}
store={}
game={
 stations=function() return {{id=7,name="Test station",alive=true,sector=1}} end,
 ship_info=function(id) if id~="player" then return {id=id,docked_at=crew_dock} end; return {id=1,name="Wayfarer",class="Wayfarer",hull=100,shield=50,speed=12,sector=1,docked_at=docked,live=true,x=px,y=0,z=0} end,
 distance=function(place) if place.ship then return {km=ship_km[place.ship],jumps=ship_km[place.ship] and 0 or 2} end; return {km=range} end,
 fleet=function() return fleet end,
 station=function(id) return {id=id,name="Test station"} end,
 sector=function(id) return {id=id,name="Test sector",owner="Helion"} end,
 time=function() return 42 end,
 credits=function() return 500 end,
 setting=function(id) assert(settings[id]~=nil,"unknown setting "..id); return settings[id] end,
 ai_note=function(t) assert(t.key and (not t.text or #t.text<=400)); notes[t.key]=t.text; note_calls=note_calls+1; return true end,
 export=function(t) if not export_ok then return nil,"too often" end; exported=t; exports=exports+1; return "file" end,
 on=function(event,fn) if event=="start" then start=fn elseif event=="salvaged" then salvaged=fn elseif event=="mined" then mined=fn end end,
 spawn_wreck=function(t) assert(t.near=="player"); spawned=spawned+1; return true end,
 every=function(n,fn) if n==2 then every2[#every2+1]=fn; return end; assert(n==1); timers[#timers+1]=fn; tick=function() for _,f in ipairs(timers) do f() end end end,
 message=function(text) messages[#messages+1]=text end,
 panel_set=function(t) assert((t.id=='hellion_mining' and t.set.dust) or ((t.id=='hellion' or t.id=='icarus') and t.set.oxygen)); return false end,
 panel=function() end,
 hotkey=function(t) if refuse_keys then return nil,"taken" end; if t.id=='icarus_controls' then icarus=t.on_press elseif t.id=='derelict_controls' then derelict=t.on_press elseif t.id=='crew_controls' then crew=t.on_press elseif t.id=='economy_controls' then infrastructure=t.on_press else open=t.on_press end; return 1 end,
 window=function(t) assert(t.pause==false); click=t.on_action end,
 window_set=function(t) assert((t.id=='icarus_controls' or t.id=='crew_controls') and t.set.status); return true end,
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

-- Crew support: only another own ship, close by, and always at the cost of supplies.
local function near(a,b) return math.abs(a-b)<0.00001 end
store={}; docked=nil; px=0; start(); s=store.hellion; s.outcome="rescued"; e=store.economy
crew(); click{id="assign"}; assert(store.crew==nil)
fleet[2]={id=20,name="Far",hull=100,sector=2}
fleet[3]={id=30,name="Lancer",hull=100,sector=1}; ship_km[30]=4
fleet[4]={id=40,name="Mason",hull=100,sector=1,builder=true}; ship_km[40]=1
click{id="damage_control"}; assert(store.crew==nil)
click{id="assign"}; local c=store.crew
assert(c.ship==30 and c.duty=="life_support")
click{id="damage_control"}; s.systems.cooling=59.9; s.systems.reactor=40; e.components=1
tick(); assert(c.status=="out of range" and s.systems.reactor==40 and e.components==1)
ship_km[30]=3; tick()
assert(near(s.systems.reactor,40.25) and e.components==0 and c.status=="repairing reactor")
for n=1,79 do tick() end
assert(near(s.systems.reactor,60) and near(s.systems.cooling,59.9) and near(c.parts,0))
tick(); assert(c.status=="out of components" and near(s.systems.cooling,59.9))
e.components=1; tick(); assert(near(s.systems.cooling,60)); tick(); assert(near(s.systems.cooling,60) and e.components==0)
fleet[3].hull=20; s.systems.reactor=10; tick(); assert(c.status=="too damaged" and s.systems.reactor==10)
fleet[3].hull=100; crew_dock=7; tick(); assert(c.status=="docked")
crew_dock=nil; start(); assert(store.crew==c)
-- Oxygen goes to the Icarus expedition while it runs, and costs fuel; without fuel there is none.
click{id="life_support"}; icarus(); i=store.icarus; i.oxygen=50; range=10; s.fuel=0.05; s.oxygen=50
tick(); assert(near(i.oxygen,50.8) and near(s.fuel,0) and s.oxygen==50 and c.status=="transferring oxygen")
tick(); assert(near(i.oxygen,51.3) and c.status=="in range")
-- After the emergency is over there is nothing to transfer.
store.icarus=nil; s.fuel=4; tick(); assert(s.fuel==4)
-- A crew ship that is gone is released once, and a lost game gets no more help.
fleet[3]=nil; fleet[4]=nil; tick(); assert(store.crew==nil); tick()
fleet[3]={id=30,name="Lancer",hull=100,sector=1}; crew(); click{id="assign"}; click{id="damage_control"}
s.outcome="lost"; e.components=5; s.systems.reactor=10; tick(); assert(s.systems.reactor==10 and e.components==5)
click{id="release"}; assert(store.crew==nil)
print("Crew range, supply costs, loss and persistence passed")

-- Companion notes: words that change only when the situation does; the switch takes them away.
store={}; start(); s=store.hellion
assert(notes.hellion:find("Alarms: none",1,true))
local calls=note_calls; tick(); tick(); assert(note_calls==calls)
s.oxygen=15; tick(); assert(notes.hellion:find("oxygen low",1,true) and note_calls==calls+1)
crew(); click{id="assign"}; tick(); assert(notes.hellion:find("Lancer",1,true))
settings.companion_notes=false; tick(); assert(notes.hellion==nil)
settings.companion_notes=true; tick(); assert(notes.hellion)

-- Telemetry export: schema 1 fields its reader needs, and the survival state.
local write=every2[1]
write(); local x=exported
assert(#every2==1 and x.schema==1 and x.game_time==42 and x.credits==500)
for _,k in ipairs{"id","name","class","hull","shield","x","y","z","sector","speed"} do assert(x.ship[k]~=nil,k) end
assert(x.sector.name=="Test sector" and x.ship.sector_name=="Test sector" and x.hellion.version==1 and x.hellion.oxygen==s.oxygen)
assert(x.hellion.crew.ship==30 and x.hellion.icarus==nil and x.hellion.alarms:find("oxygen low",1,true))
docked=7; write(); assert(exported.ship.docked_name=="Test station"); docked=nil
mined{amount=5}; write(); assert(exported.hellion.mining.outcome=="exposed")
-- Nothing in it may be a function or refer to the saved tables.
local function plain(v) assert(type(v)~="function"); if type(v)=="table" then for k,w in pairs(v) do assert(type(k)=="string"); plain(w) end end end
plain(exported); exported.hellion.systems.reactor=-1; assert(s.systems.reactor~=-1)
local before=exports; settings.telemetry=false; write(); assert(exports==before)
settings.telemetry=true; export_ok=false; write(); write(); export_ok=true; write(); assert(exports==before+1)
-- A save from before this version has none of the new fields.
store={hellion={oxygen=45,battery=25,fuel=4,hull=30,kits=1,wrecks=0,wrecks_spawned=2,generator=true,outcome="active",seconds=0}}
start(); tick(); write(); assert(exported.hellion.systems.reactor==100)
print("Companion notes, telemetry export and old saves passed")

messages={}; refuse_keys=true; start(); refuse_keys=false
local said=0; for _,m in ipairs(messages) do if m:find("already in use",1,true) then said=said+1 end end
assert(said==5)
for name,show in pairs(hellion_windows) do store.icarus=nil; docked=nil; show(); assert(name) end
print("Refused keys are reported and every screen opens")
