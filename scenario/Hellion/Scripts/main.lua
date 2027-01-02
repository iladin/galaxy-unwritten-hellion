-- Independent survival model; game resources are simulated, not native hull or cargo.
local function fresh()
  return {oxygen=45,battery=25,fuel=4,hull=30,kits=1,wrecks=2,generator=true,outcome="active",seconds=0}
end
local function clamp(n) return math.max(0,math.min(100,n)) end
local function engineering(s)
  if not s.systems then s.systems={reactor=100,cooling=100,life_support=100,battery=100} end
  s.heat=s.heat or 0
  s.priority=s.priority or "life_support"
  s.bypass=s.bypass or 0
  return s.systems
end
-- Persistent wear belongs to the ship, not the encounter. Safe separation
-- stops new wear but does not repair existing damage.
local function economy()
  if not store.economy then store.economy={ore=0,metal=0,components=0,stations={}} end
  return store.economy
end
local function environmental_damage(source, severity)
  local s=store.hellion
  if not s or severity<=0 then return end
  local sys=engineering(s)
  local rates=source=="thermal" and {reactor=1.2,cooling=2,battery=0.6} or {cooling=0.8,life_support=1.5}
  for name,rate in pairs(rates) do
    local before=sys[name]
    sys[name]=clamp(before-rate*severity)
    if before>50 and sys[name]<=50 then
      game.message("ENGINEERING: "..name.." below 50% health after "..source.." exposure.","mission")
    end
  end
  s.battery=math.min(s.battery,sys.battery)
end
local function advance(s)
  if s.outcome ~= "active" then return end
  local burn = s.generator and math.min(s.fuel,0.1) or 0
  s.fuel = math.max(0,s.fuel-burn)
  local sys=engineering(s)
  local bypass=s.bypass>0
  local available=math.min(sys.battery,s.battery+burn*20*sys.reactor/100)
  if bypass then s.bypass=s.bypass-1 end
  local life,cool=0,0
  if s.priority=="cooling" then
    cool=math.min(0.6,available); life=math.min(0.4,available-cool)
  else
    life=math.min(0.6,available); cool=math.min(0.4,available-life)
  end
  s.battery=clamp(available-life-cool)
  s.heat=clamp(s.heat+burn*8+0.2+(bypass and 0.8 or 0)-cool*3*sys.cooling/100)
  if s.heat>=70 then
    sys.reactor=clamp(sys.reactor-1)
    sys.cooling=clamp(sys.cooling-0.5)
    sys.life_support=clamp(sys.life_support-0.5)
    sys.battery=clamp(sys.battery-0.25)
  end
  s.oxygen=clamp(s.oxygen+life/0.6*0.4*(bypass and math.max(60,sys.life_support) or sys.life_support)/100-0.2-(100-s.hull)*0.01)
  s.seconds = s.seconds+1
  if s.oxygen<=0 or s.hull<=0 then s.outcome="lost"
  elseif s.hull>=90 and s.oxygen>=20 and s.battery>=20 then s.outcome="rescued" end
end
local function action(s,id)
  if s.outcome=="lost" then return end
  local sys=engineering(s)
  local target=id:match("^fix_(.+)$")
  if id=="scram" then
    s.generator=false
    game.message("ENGINEERING: reactor shut down; running on battery.","mission")
  elseif id=="bypass" then
    if s.bypass==0 and sys.life_support<60 and s.battery>=5 then
      s.battery=s.battery-5; s.bypass=20
    end
  elseif id=="station_service" then
    local p=game.ship_info("player")
    if not p or not p.live or not p.docked_at then
      game.message("ENGINEERING: dock at a station for maintenance.","mission"); return
    end
    if store.icarus and store.icarus.outcome=="active" then return end
    if store.mining and store.mining.outcome=="exposed" then return end
    if store.derelict and store.derelict.outcome=="exposed" then return end
    local damaged=false
    for _,health in pairs(sys) do if health<100 then damaged=true end end
    if damaged and s.kits>=1 then
      s.kits=s.kits-1
      for name,health in pairs(sys) do sys[name]=clamp(health+25) end
      s.heat=0; s.bypass=0
    end
  elseif target and sys[target] and sys[target]<100 and s.kits>0 then
    sys[target]=clamp(sys[target]+35); s.kits=s.kits-1
  elseif id=="priority" then s.priority=s.priority=="cooling" and "life_support" or "cooling"
  elseif id=="repair" and s.kits>0 and s.hull<100 then
    s.hull=clamp(s.hull+20); s.kits=s.kits-1
  elseif id=="salvage_event" and s.wrecks>0 then
    s.wrecks=s.wrecks-1; s.kits=s.kits+1; s.fuel=math.min(30,s.fuel+8)
  elseif id=="generator" then s.generator=not s.generator end
end
-- Icarus: a scenario-local Keplerian orbit and timed salvage encounter.
-- Distances are normalized to planet radii; no native ship movement is implied.
local function orbit(t)
  local e,a,period=0.78,5.5,120
  local m=2*math.pi*(t%period)/period
  local E=m
  for i=1,12 do E=E-(E-e*math.sin(E)-m)/(1-e*math.cos(E)) end
  return a*(1-e*math.cos(E)), (period-t%period)%period
end
local function icarus_start()
  if store.icarus then return end
  store.icarus={seconds=60,heat=0,power=100,oxygen=100,samples=0,attached=false,outcome="active",warning="safe"}
  local stations=game.stations{limit=20}
  local player=game.ship_info("player")
  for _,station in ipairs(stations) do
    if station.alive and player and station.sector==player.sector and station.id~=player.docked_at then
      store.icarus.station=station.id
      store.icarus.station_name=station.name
      break
    end
  end
  if not store.icarus.station then
    store.icarus=nil
    game.message("Icarus: no suitable station in this sector. Travel to a populated sector and retry.","mission")
    return
  end
  game.message("Icarus: rendezvous with "..store.icarus.station_name..". Ctrl+I opens mission controls. Recover 12 data samples and detach before systems fail.","mission")
end
local function icarus_status()
  local s=store.icarus
  if not s then return "Icarus not started" end
  local r,eta=orbit(s.seconds)
  return ((s.station_name or "Test fixture").." | Range "..(s.distance and ("%.1f km"):format(s.distance) or "unknown").." | "..("%s | Altitude %.2f R | Periapsis %ds | Heat %.0f | Power %.0f | O2 %.0f | Data %d/12 | %s"):format(s.outcome,r-1,eta,s.heat,s.power,s.oxygen,s.samples,s.attached and "ATTACHED" or "FREE"))
end
local function icarus_show()
  local s=store.icarus
  if not s then return end
  local r,eta=orbit(s.seconds)
  local status=icarus_status()
  local set={status={text=status},heat={value=s.heat},power={value=s.power},oxygen={value=s.oxygen},warning={text=s.warning:upper().." | Periapsis in "..eta.."s"}}
  if not game.panel_set{id="icarus",set=set} then
    game.panel{id="icarus",title="Icarus orbital telemetry",anchor="top_left",x=20,y=200,width=340,content={
      {type="text",id="warning",text=set.warning.text},
      {type="bar",id="heat",text="Thermal load",value=s.heat,max=100},
      {type="bar",id="power",text="Power",value=s.power,max=100},
      {type="bar",id="oxygen",text="Oxygen",value=s.oxygen,max=100},
      {type="text",id="status",text=status}}}
  end
  game.window_set{id="icarus_controls",set={status={text=status}}}
end
local function icarus_tick()
  local s=store.icarus
  if not s or s.outcome~="active" then return end
  if s.station then
    local p=game.ship_info("player")
    s.attached=p~=nil and p.docked_at==s.station
    local distance=game.distance({station=s.station})
    s.distance=distance and distance.km or nil
    if not s.attached and s.samples>=12 and s.periapsis_seen and s.distance and s.distance>=5 then
      s.outcome="rescued"
      game.message("ICARUS: safe separation achieved. Expedition survived.","mission")
      return
    end
  end
  s.seconds=s.seconds+1
  local r,eta=orbit(s.seconds)
  local danger=math.max(0,1-r/3)
  local warning=r<1.6 and "critical" or (r<3 and "approach" or "safe")
  if warning~=s.warning then
    s.warning=warning
    if warning=="critical" then game.message("ICARUS: PERIAPSIS. Thermal load critical. Detach if reserves are low.","mission")
    elseif warning=="approach" then game.message("ICARUS: planetary proximity warning.","mission")
    else game.message("ICARUS: clear of thermal danger zone.","mission") end
  end
  local exposure=s.attached and 1 or (s.distance and math.max(0,1-s.distance/5) or 0)
  if s.attached and warning=="critical" then s.periapsis_seen=true end
  if s.attached then
    s.heat=clamp(s.heat+danger*12-0.6)
    s.power=clamp(s.power-0.35-danger*3)
    s.oxygen=clamp(s.oxygen-0.45)
    if s.power>0 and s.heat<80 then s.samples=math.min(12,s.samples+1) end
  else
    s.heat=clamp(s.heat-2+danger*12*exposure)
    s.power=clamp(s.power+0.4-danger*3*exposure)
    s.oxygen=clamp(s.oxygen+0.5-exposure*0.95)
  end
  environmental_damage("thermal",danger*exposure)
  if s.heat>=100 or s.power<=0 or s.oxygen<=0 then
    s.outcome="lost"; game.message("ICARUS: expedition lost to environmental exposure.","mission")
  end
end
local function icarus_controls()
  icarus_start()
  if not store.icarus then return end
  icarus_show()
  game.window{id="icarus_controls",title="Icarus Station: Periapsis",width=480,pause=false,content={
    {type="text",id="status",text=icarus_status()},
    {type="text",text="Fly to the named station and dock using native controls. Recover data and witness critical periapsis while docked, then undock and fly at least 5 km away. Heat persists inside the exclusion zone. Thermal exposure is simulated."},
    {type="button",id="close",text="Close"}},
    on_action=function(ev)
      local s=store.icarus
      if ev.id=="close" then game.window_close("icarus_controls"); return end
      if s.outcome~="active" then return end
      if s.station then return end
      if ev.id=="attach" then s.attached=true
      elseif ev.id=="detach" then
        s.attached=false
        if s.samples>=12 then s.outcome="rescued"; game.message("ICARUS: data recovered. Expedition survived.","mission") end
      end
      icarus_show()
    end}
end

local function show()
  local s=store.hellion
  if not s then return end
  local sys=engineering(s)
  local status=("%s | Fuel %.1f | Kits %d | Wrecks %d | Generator %s"):format(s.outcome,s.fuel,s.kits,s.wrecks,s.generator and "ON" or "OFF")
  status=status..(" | Heat %.0f | Priority %s | Reactor %.0f | Cooling %.0f | Life support %.0f | Battery health %.0f"):format(s.heat,s.priority,sys.reactor,sys.cooling,sys.life_support,sys.battery)
  status=status..(" | Bypass %ds"):format(s.bypass)
  if store.derelict then local d=store.derelict; status=status..(" | Derelict %s: stability %d, caches %d"):format(d.outcome,d.stability,d.caches) end
  local set={oxygen={value=s.oxygen},battery={value=s.battery},hull={value=s.hull},status={text=status}}
  if not game.panel_set{id="hellion",set=set} then
    game.panel{id="hellion",title="Emergency life support",anchor="top_right",x=24,y=370,width=300,content={
      {type="bar",id="oxygen",text="Oxygen",value=s.oxygen,max=100},
      {type="bar",id="battery",text="Battery",value=s.battery,max=100},
      {type="bar",id="hull",text="Hull",value=s.hull,max=100},
      {type="text",id="status",text=status},{type="text",text="Ctrl+H: engineering controls"}}}
  end
end
local function controls()
  game.window{id="hellion_controls",title="Emergency engineering",width=420,pause=false,content={
    {type="text",text="Repair the hull, recover emergency caches, and manage generator fuel."},
    {type="button",id="repair",text="Use repair kit"},
    {type="text",text="Fly to nearby wrecks and open salvage containers to recover supplies."},
    {type="button",id="generator",text="Toggle generator"},
    {type="button",id="scram",text="Emergency reactor shutdown"},
    {type="button",id="bypass",text="Life support bypass (5 battery, 20s, extra heat)"},
    {type="button",id="station_service",text="Docked maintenance (1 kit, +25 all systems)"},
    {type="button",id="priority",text="Switch power priority: oxygen / cooling"},
    {type="button",id="fix_reactor",text="Repair reactor (1 kit)"},
    {type="button",id="fix_cooling",text="Repair cooling (1 kit)"},
    {type="button",id="fix_life_support",text="Repair life support (1 kit)"},
    {type="button",id="fix_battery",text="Repair battery (1 kit)"},
    {type="button",id="close",text="Back to flying"}},
    on_action=function(ev)
      if ev.id=="close" then game.window_close("hellion_controls"); return end
      action(store.hellion,ev.id); show()
    end}
end
-- Opt-in expedition: native salvage events establish the wreck location.
local function derelict_controls()
  local s=store.derelict
  game.window{id="derelict_controls",title="Derelict expedition",width=440,pause=false,content={
    {type="text",text="Arm an expedition, then open a native salvage container while undocked. Recover up to three caches before collapse. Fly 3 km clear to secure the cargo."},
    {type="text",text=s and (s.outcome.." | Stability "..s.stability.." | Caches "..s.caches) or "No expedition armed"},
    {type="button",id="arm",text="Arm expedition"},
    {type="button",id="close",text="Close"}},
    on_action=function(ev)
      if ev.id=="close" then game.window_close("derelict_controls"); return end
      local old=store.derelict
      if ev.id=="arm" and (not old or old.outcome=="escaped" or old.outcome=="failed") then
        store.derelict={outcome="armed",stability=100,caches=0}
        game.message("DERELICT: locate a wreck and open a salvage container.","mission")
      end
    end}
end
local function derelict_salvage(ev)
  local s=store.derelict
  if not s or (s.outcome~="armed" and s.outcome~="exposed") or ev.loot~=false then return false end
  local p=game.ship_info("player")
  if not p or not p.live or p.docked_at then return true end
  if s.outcome=="armed" then
    s.outcome="exposed"; s.sector=p.sector; s.x=p.x; s.y=p.y; s.z=p.z or 0
  end
  if p.sector~=s.sector or (p.x-s.x)^2+(p.y-s.y)^2+((p.z or 0)-s.z)^2>=9 then return true end
  if s.caches<3 then
    s.caches=s.caches+1; s.stability=math.max(0,s.stability-12)
    game.message("DERELICT: cache secured temporarily. Retreat 3 km to keep supplies.","mission")
  end
  return true
end
local function derelict_tick()
  local s=store.derelict
  if not s or s.outcome~="exposed" then return end
  local p=game.ship_info("player")
  if not p or not p.live then return end
  if s.stability>0 and (p.sector~=s.sector or (p.x-s.x)^2+(p.y-s.y)^2+((p.z or 0)-s.z)^2>=9) then
    s.outcome="escaped"
    local ship=store.hellion
    economy().components=economy().components+s.caches
    ship.kits=ship.kits+s.caches; ship.fuel=math.min(30,ship.fuel+s.caches*4)
    game.message("DERELICT: escape confirmed. Repair supplies recovered.","mission")
    return
  end
  s.stability=math.max(0,s.stability-2)
  environmental_damage("dust",(100-s.stability)/100)
  if s.stability<=35 and not s.warned then
    s.warned=true; game.message("DERELICT: structural collapse imminent. Retreat now.","mission")
  end
  if s.stability==0 then
    s.outcome="failed"; s.caches=0
    local ship=store.hellion
    ship.hull=clamp(ship.hull-20)
    game.message("DERELICT: collapse. Cargo lost; hull damaged.","mission")
  end
end
-- Infrastructure is attached to existing native stations; no native construction API assumed.
local function economy_station()
  local p=game.ship_info("player")
  if not p or not p.live or not p.docked_at then return nil end
  if store.icarus and store.icarus.outcome=="active" then return nil end
  if store.derelict and store.derelict.outcome=="exposed" then return nil end
  if store.mining and store.mining.outcome=="exposed" then return nil end
  for _,station in ipairs(game.stations{limit=20}) do
    if station.alive and station.id==p.docked_at and station.sector==p.sector then
      return tostring(p.sector)..":"..tostring(station.id)
    end
  end
end
local function economy_action(id)
  local e,ship=economy(),store.hellion
  local key=economy_station()
  if not key or not ship or ship.outcome=="lost" then return end
  local modules=e.stations[key] or {}
  local costs={refinery={ore=10,components=1},workshop={metal=4,components=2},oxygen={metal=3,components=1},power={metal=3,components=1}}
  local name=id:match("^build_(.+)$")
  local cost=costs[name]
  if cost and not modules[name] then
    for resource,n in pairs(cost) do if e[resource]<n then return end end
    for resource,n in pairs(cost) do e[resource]=e[resource]-n end
    modules[name]=true; e.stations[key]=modules
  elseif id=="refine" and modules.refinery and e.ore>=5 and ship.fuel>=1 then
    e.ore=e.ore-5; ship.fuel=ship.fuel-1; e.metal=e.metal+2
  elseif id=="fabricate" and modules.workshop and e.metal>=2 and e.components>=1 then
    e.metal=e.metal-2; e.components=e.components-1; ship.kits=ship.kits+1
  elseif id=="oxygen" and modules.oxygen and ship.fuel>=1 and ship.oxygen<100 then
    ship.fuel=ship.fuel-1; ship.oxygen=clamp(ship.oxygen+25)
  elseif id=="charge" and modules.power and ship.fuel>=1 and ship.battery<engineering(ship).battery then
    ship.fuel=ship.fuel-1; ship.battery=math.min(ship.systems.battery,ship.battery+25)
  end
end
local function economy_controls()
  local e=economy()
  local key=economy_station()
  local modules=key and e.stations[key] or {}
  local names={}
  for _,name in ipairs({"refinery","workshop","oxygen","power"}) do if modules[name] then names[#names+1]=name end end
  game.window{id="economy_controls",title="Survival infrastructure",width=460,pause=false,content={
    {type="text",text=("Ore %d | Metal %d | Components %d"):format(e.ore,e.metal,e.components)},
    {type="text",text=key and ("Station "..key.." | "..table.concat(names,", ")) or "Dock safely at a station to build or operate modules."},
    {type="button",id="build_refinery",text="Build refinery (10 ore, 1 component)"},
    {type="button",id="refine",text="Refine (5 ore, 1 fuel -> 2 metal)"},
    {type="button",id="build_workshop",text="Build workshop (4 metal, 2 components)"},
    {type="button",id="fabricate",text="Fabricate kit (2 metal, 1 component)"},
    {type="button",id="build_oxygen",text="Build oxygen module (3 metal, 1 component)"},
    {type="button",id="oxygen",text="Refill oxygen (+25, 1 fuel)"},
    {type="button",id="build_power",text="Build power module (3 metal, 1 component)"},
    {type="button",id="charge",text="Charge battery (+25, 1 fuel)"},
    {type="button",id="close",text="Close"}},
    on_action=function(ev)
      if ev.id=="close" then game.window_close("economy_controls"); return end
      economy_action(ev.id); show()
      game.window_close("economy_controls"); economy_controls()
    end}
end
game.on("start",function()
  if not store.hellion then store.hellion=fresh(); game.message("Emergency Awakening: Ctrl+H opens engineering controls.","mission") end
  game.hotkey{key="Ctrl+H",id="hellion_controls",text="Emergency engineering",on_press=controls}
  game.hotkey{key="Ctrl+I",id="icarus_controls",text="Icarus expedition",on_press=icarus_controls}
  game.hotkey{key="Ctrl+D",id="derelict_controls",text="Derelict expedition",on_press=derelict_controls}
  economy()
  game.hotkey{key="Ctrl+E",id="economy_controls",text="Survival infrastructure",on_press=economy_controls}
  local s=store.hellion
  if not s.wrecks_spawned then
    s.wrecks_spawned=0
    for i=1,2 do
      if game.spawn_wreck{class="Wayfarer",near="player"} then s.wrecks_spawned=s.wrecks_spawned+1 end
    end
    if s.wrecks_spawned<2 then game.message("Some emergency wrecks could not be placed; other salvage containers can supply repairs.","log") end
  end
  show()
end)
game.on("salvaged",function(ev)
  if derelict_salvage(ev) then show(); return end
  if ev.loot==false and store.hellion then
    local before=store.hellion.wrecks
    action(store.hellion,"salvage_event")
    if store.hellion.wrecks<before then economy().components=economy().components+1 end
    show()
  end
end)
game.every(1,function()
  derelict_tick()
  icarus_tick()
  icarus_show()
  local s=store.hellion
  if not s then return end
  local before=s.outcome
  if store.icarus and store.icarus.outcome=="active" then show(); return end
  advance(s); show()
  if before~=s.outcome then
    if s.outcome=="rescued" then game.victory("Life support stabilized. You survived Emergency Awakening.")
    else game.message("Life support failed. Emergency Awakening lost.","mission") end
  end
end)

-- Mining exposure is driven by actual mining events and native ship movement.
local function mining_show()
  local s=store.mining
  if not s then return end
  local status=("%s | Dust %.0f%% | Retreat %.1f / 3 km | Ore %d"):format(s.outcome,s.dust,s.distance or 0,s.ore)
  local set={dust={value=s.dust},status={text=status}}
  if not game.panel_set{id="hellion_mining",set=set} then
    game.panel{id="hellion_mining",title="Mining exposure",anchor="bottom_left",x=20,y=120,width=300,content={
      {type="bar",id="dust",text="Abrasive dust",value=s.dust,max=100},
      {type="text",id="status",text=status}}}
  end
end
game.on("mined",function(ev)
  local p=game.ship_info("player")
  if not p or not p.live or p.docked_at then return end
  local s=store.mining
  if not s or s.outcome=="clear" then
    s={sector=p.sector,x=p.x,y=p.y,z=p.z or 0,dust=0,ore=0,distance=0,outcome="exposed"}
    store.mining=s
    game.message("MINING: abrasive debris accumulating. Keep an escape route clear.","mission")
  end
  if s.outcome~="exposed" then return end
  s.ore=s.ore+math.max(0,math.floor(tonumber(ev.amount) or 0))
  s.dust=clamp(s.dust+math.min(30,5+math.max(0,ev.amount or 0)*2))
  s.sector=p.sector; s.x=p.x; s.y=p.y; s.z=p.z or 0
  mining_show()
end)
game.every(1,function()
  local s=store.mining
  if not s or s.outcome~="exposed" then return end
  local p=game.ship_info("player")
  if not p then return end
  if p.sector~=s.sector or p.docked_at then s.distance=3
  else s.distance=math.sqrt((p.x-s.x)^2+(p.y-s.y)^2+((p.z or 0)-s.z)^2) end
  if s.distance>=3 then
    s.dust=clamp(s.dust-8)
    if s.dust==0 then s.outcome="clear"; economy().ore=economy().ore+s.ore; game.message("MINING: clear of debris. Systems stabilized.","mission") end
  else
    s.dust=clamp(s.dust+1)
    environmental_damage("dust",math.max(0,(s.dust-30)/70))
    if s.dust>=65 and not s.warned then
      s.warned=true; game.message("MINING: critical dust exposure. Stop mining and fly 3 km clear.","mission")
    end
    if s.dust>=100 then
      s.outcome="failed"
      game.message("MINING: life support overwhelmed. Mining expedition failed.","mission")
      if store.hellion and store.hellion.outcome=="active" then store.hellion.oxygen=math.max(0,store.hellion.oxygen-25) end
    end
  end
  mining_show(); show()
end)
