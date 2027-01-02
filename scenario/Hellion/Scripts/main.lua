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
  elseif not (store.campaign and store.campaign.night) and s.hull>=90 and s.oxygen>=20 and s.battery>=20 then s.outcome="rescued" end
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
-- Wreck sites at known places. Cutting a hull open by hand takes minutes, longer than the emergency's air,
-- so flying slowly beside a wreck recovers its cache too. Each site gives one cache, either way.
local SITE_KM,SITE_SPEED,SITE_SECONDS=0.6,60,5
local function site_distance(site,p)
  if site.sector~=p.sector then return nil end
  return math.sqrt((p.x-site.x)^2+(p.y-site.y)^2+((p.z or 0)-site.z)^2)
end
local guided
local function site_guide()
  local site=store.sites and store.sites[1]
  if site==guided then return end
  guided=site
  if site then game.guide({sector=site.sector,x=site.x,y=site.y,z=site.z},"Recover cache: within 600 m, below 60 m/s")
  else game.guide(nil) end
end
-- offsets: km from the player. Returns how many wrecks were placed.
local function sites_place(offsets)
  local p=game.ship_info("player")
  if not p or not p.live then return 0 end
  -- "Ahead" is away from the nearest station, so that no wreck lies in its walls.
  local ax,ay=1,0
  local station=game.stations{sector=p.sector,limit=1}[1]
  if station and station.x then
    local dx,dy=p.x-station.x,p.y-station.y
    local d=math.sqrt(dx*dx+dy*dy)
    if d>0.01 then ax,ay=dx/d,dy/d end
  end
  store.sites={}
  for _,o in ipairs(offsets) do
    local site={sector=p.sector,x=p.x+o[1]*ax-o[2]*ay,y=p.y+o[1]*ay+o[2]*ax,z=p.z or 0,hold=0}
    if game.spawn_wreck{class="Wayfarer",sector=site.sector,x=site.x,y=site.y,z=site.z} then
      store.sites[#store.sites+1]=site
    end
  end
  return #store.sites
end
local function emergency_wrecks()
  local s=store.hellion
  s.wrecks_spawned=sites_place{{1.5,0},{2.4,1}}
  if s.wrecks_spawned<2 then game.message("Some emergency wrecks could not be placed; other salvage containers can supply repairs.","log") end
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
  local old=store.icarus
  if old and old.outcome~="lost" then return end
  if store.campaign and store.campaign.night then
    game.message("Icarus: not during the Long Night.","mission"); return
  end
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
    store.icarus=old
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
local function icarus_lines(s,eta)
  local where=s.attached and "Docked: recording" or (s.distance and ("%.1f km away"):format(s.distance) or "Out of range")
  local todo=s.samples<12 and "dock at "..(s.station_name or "the station")
    or not s.periapsis_seen and "stay docked through periapsis" or "undock and get 5 km clear"
  return ("%s, samples %d of 12\nPeriapsis in %d s\nNext: %s"):format(where,s.samples,eta,todo)
end
local function icarus_show()
  local s=store.icarus
  if not s then return end
  if s.outcome~="active" then game.panel_close("icarus"); return end
  local r,eta=orbit(s.seconds)
  local text=icarus_lines(s,eta)
  local head=({safe="Clear of the heat",approach="Heat rising",critical="PERIAPSIS"})[s.warning]
  local set={status={text=text},heat={value=s.heat},power={value=s.power},oxygen={value=s.oxygen},warning={text=head}}
  if not game.panel_set{id="icarus",set=set} then
    game.panel{id="icarus",title="Icarus",anchor="bottom_right",x=344,y=270,width=300,content={
      {type="text",id="warning",text=head,size="large"},
      {type="bar",id="heat",text="Heat",value=s.heat,max=100},
      {type="bar",id="power",text="Suit power",value=s.power,max=100},
      {type="bar",id="oxygen",text="Suit oxygen",value=s.oxygen,max=100},
      {type="text",id="status",text=text}}}
  end
  game.window_set{id="icarus_controls",set={status={text=text}}}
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
  -- Only what matters now: the panel has to be read in flight.
  local lines={("Fuel %.1f, kits %d%s"):format(s.fuel,s.kits,s.outcome=="active" and ", wrecks "..s.wrecks or "")}
  if s.outcome=="lost" then lines[1]="LIFE SUPPORT FAILED. Ctrl+J: try again" end
  if store.campaign and store.campaign.night then lines[#lines+1]=("Dawn in %d s"):format(store.campaign.night) end
  if not s.generator then lines[#lines+1]="Generator off" end
  if s.heat>=40 then lines[#lines+1]=("Heat %.0f (damage from 70)"):format(s.heat) end
  if s.priority~="life_support" then lines[#lines+1]="Power goes to cooling first" end
  if s.bypass>0 then lines[#lines+1]=("Bypass %d s"):format(s.bypass) end
  for _,name in ipairs({"reactor","cooling","life_support","battery"}) do
    if sys[name]<99.5 then lines[#lines+1]=("%s at %.0f%%"):format(name:gsub("_"," "),sys[name]) end
  end
  if store.derelict and store.derelict.outcome=="exposed" then
    lines[#lines+1]=("Derelict: stability %d, caches %d"):format(store.derelict.stability,store.derelict.caches)
  end
  if store.crew then lines[#lines+1]="Crew "..store.crew.name..": "..store.crew.status end
  local status=table.concat(lines,"\n")
  local set={oxygen={value=s.oxygen},battery={value=s.battery},hull={value=s.hull},status={text=status}}
  if not game.panel_set{id="hellion",set=set} then
    game.panel{id="hellion",title="Emergency life support",anchor="bottom_right",x=24,y=270,width=300,content={
      {type="bar",id="oxygen",text="Oxygen",value=s.oxygen,max=100},
      {type="bar",id="battery",text="Battery",value=s.battery,max=100},
      {type="bar",id="hull",text="Hull",value=s.hull,max=100},
      {type="text",id="status",text=status},{type="text",text="Ctrl+H engineering, Ctrl+J campaign",color="dim"}}}
  end
end
local function controls()
  game.window{id="hellion_controls",title="Emergency engineering",width=420,pause=false,content={
    {type="text",text="Repair the hull, recover emergency caches, and manage generator fuel."},
    {type="button",id="repair",text="Use repair kit"},
    {type="text",text="Follow the waypoint to each wreck. Hold within 600 m and below 60 m/s for 5 seconds to recover its cache."},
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
    {type="text",text="Arm an expedition while undocked: three wrecks appear 4 km away. Hold within 600 m and below 60 m/s for 5 seconds to take a cache. Fly 3 km clear before the collapse to keep them."},
    {type="text",text=s and (s.outcome.." | Stability "..s.stability.." | Caches "..s.caches) or "No expedition armed"},
    {type="button",id="arm",text="Arm expedition"},
    {type="button",id="close",text="Close"}},
    on_action=function(ev)
      if ev.id=="close" then game.window_close("derelict_controls"); return end
      local old=store.derelict
      if ev.id=="arm" and (not old or old.outcome=="escaped" or old.outcome=="failed") then
        if store.hellion.outcome=="active" then
          game.message("DERELICT: stabilize your own ship first.","mission"); return
        end
        local p=game.ship_info("player")
        if not p or not p.live or p.docked_at then
          game.message("DERELICT: undock first.","mission"); return
        end
        store.derelict={outcome="armed",stability=100,caches=0}
        sites_place{{4,0},{4.4,0.2},{4.4,-0.2}}
        game.message("DERELICT: three wrecks ahead. The structure fails from the first cache on.","mission")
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
    local e=economy()
    e.components=e.components+s.caches
    e.ore=e.ore+s.caches*5; e.banked=(e.banked or 0)+s.caches*5   -- scrap
    store.sites={}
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
    s.outcome="failed"; s.caches=0; store.sites={}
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
-- Optional crew and telemetry. A crew ship is one of the player's own ships, flown by the game,
-- an AI companion or a Squadron pilot. It is never ordered from here: whoever leads it keeps it.
local CREW_KM=3
local DUTIES={life_support="life support transfer",damage_control="damage control"}
local function crew_find(id)
  for _,ship in ipairs(game.fleet()) do
    if ship.id==id and not ship.flown then return ship end
  end
end
-- Returns whether the assigned ship can help now, and the word for the HUD, notes and export.
local function crew_ready(c)
  local ship=crew_find(c.ship)
  local p=game.ship_info("player")
  if not ship then return false,"lost" end
  if not p or not p.live then return false,"waiting" end
  if ship.sector~=p.sector then return false,"in another sector" end
  local info=game.ship_info(c.ship)   -- game.fleet does not say where a ship is docked
  if info and info.docked_at then return false,"docked" end
  if ship.hull<25 then return false,"too damaged" end
  local d=game.distance({ship=c.ship})
  if not d or not d.km then return false,"out of range" end
  c.km=d.km
  if d.km>CREW_KM then return false,"out of range" end
  return true,"in range"
end
local function crew_assign()
  local near
  for _,ship in ipairs(game.fleet()) do
    if not ship.flown and not ship.builder then
      local d=game.distance({ship=ship.id})
      if d and d.km and (not near or d.km<near.km) then near={ship=ship.id,name=ship.name,km=d.km} end
    end
  end
  if not near then
    game.message("CREW: none of your other ships is in this sector.","mission"); return
  end
  store.crew={ship=near.ship,name=near.name,duty="life_support",km=near.km,status="assigned"}
  game.message("CREW: "..near.name.." assigned. It helps within "..CREW_KM.." km of you.","mission")
end
-- Transfers cost the survival supplies they move; nothing is made from nothing.
local function crew_tick()
  local c,s=store.crew,store.hellion
  if not c or not s then return end
  local ready,status=crew_ready(c)
  if status=="lost" then
    store.crew=nil
    game.message("CREW: contact with "..c.name.." lost.","warning"); return
  end
  c.status=status
  if not ready or s.outcome=="lost" then return end
  local sys=engineering(s)
  if c.duty=="life_support" then
    local icarus=store.icarus and store.icarus.outcome=="active" and store.icarus or nil
    local target=icarus or s
    if (icarus or s.outcome=="active") and target.oxygen<100 and s.fuel>=0.05 then
      s.fuel=s.fuel-0.05; target.oxygen=clamp(target.oxygen+0.3); c.status="transferring oxygen"
    end
  elseif c.duty=="damage_control" then
    local worst
    for _,name in ipairs({"reactor","cooling","life_support","battery"}) do
      if sys[name]<60 and (not worst or sys[name]<sys[worst]) then worst=name end
    end
    if worst then
      if (c.parts or 0)<=0 then
        local e=economy()
        if e.components<1 then c.status="out of components"; return end
        e.components=e.components-1; c.parts=20
      end
      sys[worst]=math.min(60,sys[worst]+0.25); c.parts=c.parts-0.25
      c.status="repairing "..worst:gsub("_"," ")
    end
  end
end
local function crew_text()
  local c=store.crew
  if not c then return "No crew ship assigned" end
  return ("%s | %s | %s | %.1f km"):format(c.name,DUTIES[c.duty],c.status,c.km or 0)
end
local function crew_controls()
  game.window{id="crew_controls",title="Crew support",width=460,pause=false,content={
    {type="text",text="One of your other ships can support you while it stays within "..CREW_KM.." km. Fly it with an AI companion, Squadron or the map's follow order."},
    {type="text",id="status",text=crew_text()},
    {type="button",id="assign",text="Assign the nearest ship"},
    {type="button",id="life_support",text="Duty: life support transfer (uses fuel)"},
    {type="button",id="damage_control",text="Duty: damage control to 60% (1 component per 20)"},
    {type="button",id="release",text="Release the crew ship"},
    {type="button",id="close",text="Close"}},
    on_action=function(ev)
      if ev.id=="close" then game.window_close("crew_controls"); return end
      if ev.id=="assign" then crew_assign()
      elseif ev.id=="release" then store.crew=nil
      elseif DUTIES[ev.id] and store.crew then store.crew.duty=ev.id end
      game.window_set{id="crew_controls",set={status={text=crew_text()}}}
    end}
end
local function alarms()
  local s=store.hellion
  local out={}
  if s.outcome=="lost" then return "life support failed" end
  if s.outcome=="active" then
    if s.oxygen<20 then out[#out+1]="oxygen low" end
    if s.battery<10 then out[#out+1]="battery low" end
    if s.generator and s.fuel<=0 then out[#out+1]="generator out of fuel" end
  end
  if s.heat>=70 then out[#out+1]="overheating" end
  for _,name in ipairs({"reactor","cooling","life_support","battery"}) do
    if s.systems[name]<50 then out[#out+1]=name:gsub("_"," ").." damaged" end
  end
  if store.icarus and store.icarus.outcome=="active" then out[#out+1]="Icarus thermal exposure: "..store.icarus.warning end
  if store.mining and store.mining.outcome=="exposed" then out[#out+1]="mining dust: retreat 3 km" end
  if store.derelict and store.derelict.outcome=="exposed" then out[#out+1]="derelict unstable: retreat 3 km" end
  return #out>0 and table.concat(out,"; ") or "none"
end
-- What AI companions read as a mod's information. Words, not numbers, so it changes only when something does.
local last_note
local function crew_note()
  local text
  if game.setting("companion_notes") and store.hellion then
    engineering(store.hellion)
    local c=store.crew
    text="Hellion survival layer (simulated, not the real hull). Alarms: "..alarms().."."
    if c then text=text.." Crew ship "..c.name.." is on "..DUTIES[c.duty].." and helps only within "..CREW_KM.." km of the player's ship: "..c.status.."." end
    text=text:sub(1,400)
  end
  if text==last_note then return end
  if game.ai_note{key="hellion",text=text} then last_note=text end
end
-- The first part is the Telemetry project's export schema 1, so telemetry.py --export-file reads it as it is.
local function telemetry_snapshot()
  local s=store.hellion
  local sys=engineering(s)
  local data={schema=1,game_time=game.time(),credits=game.credits()}
  local p=game.ship_info("player")
  if p then
    data.ship={id=p.id,name=p.name,class=p.class,owner=p.owner,hull=p.hull,shield=p.shield,
      x=p.x,y=p.y,z=p.z,sector=p.sector,speed=p.speed,docked_at=p.docked_at}
    local dock=p.docked_at and game.station(p.docked_at)
    data.ship.docked_name=dock and dock.name
    local sector=game.sector(p.sector)
    data.sector=sector and {id=sector.id,name=sector.name,owner=sector.owner}
    data.ship.sector_name=sector and sector.name   -- where older Telemetry versions look for it
  end
  local e,c=economy(),store.crew
  local i,m,d=store.icarus,store.mining,store.derelict
  data.hellion={version=1,outcome=s.outcome,seconds=s.seconds,alarms=alarms(),
    oxygen=s.oxygen,battery=s.battery,fuel=s.fuel,hull=s.hull,heat=s.heat,kits=s.kits,
    generator=s.generator,priority=s.priority,bypass=s.bypass,
    systems={reactor=sys.reactor,cooling=sys.cooling,life_support=sys.life_support,battery=sys.battery},
    campaign=store.campaign and {chapter=store.campaign.chapter,night=store.campaign.night},
    economy={ore=e.ore,metal=e.metal,components=e.components},
    icarus=i and {outcome=i.outcome,warning=i.warning,heat=i.heat,power=i.power,oxygen=i.oxygen,samples=i.samples},
    mining=m and {outcome=m.outcome,dust=m.dust,ore=m.ore},
    derelict=d and {outcome=d.outcome,stability=d.stability,caches=d.caches},
    crew=c and {ship=c.ship,name=c.name,duty=c.duty,status=c.status,km=c.km}}
  return data
end
local export_problem
local function telemetry_write()
  if not store.hellion or not game.setting("telemetry") then return end
  local file,why=game.export(telemetry_snapshot())
  local problem=not file and tostring(why) or nil
  if problem and problem~=export_problem then print("Hellion telemetry: "..problem) end
  export_problem=problem
end
local function recover(loot)
  if derelict_salvage({loot=loot}) then return end
  if loot==false and store.hellion then
    local before=store.hellion.wrecks
    action(store.hellion,"salvage_event")
    if store.hellion.wrecks<before then economy().components=economy().components+1 end
  end
end
local function site_tick()
  local sites=store.sites
  local p=game.ship_info("player")
  if sites and #sites>0 and p and p.live and not p.docked_at then
    for i,site in ipairs(sites) do
      local km=site_distance(site,p)
      if km and km<=SITE_KM and (p.speed or 0)<SITE_SPEED then
        site.hold=site.hold+1
        if site.hold>=SITE_SECONDS then
          table.remove(sites,i)
          game.message("SALVAGE: cache recovered from the wreck.","mission")
          recover(false)
        end
        break   -- one at a time
      else site.hold=0 end
    end
  end
  site_guide()
end
-- Campaign: six chapters over the survival systems. Everything is checked from the saved state,
-- so work done early counts. The game's mission panel shows the goal; the campaign does not depend on it.
local NIGHT_SECONDS=240
local function copy(v)
  if type(v)~="table" then return v end
  local out={}
  for k,w in pairs(v) do out[k]=copy(w) end
  return out
end
local function foothold()
  for _,m in pairs(economy().stations) do if m.refinery and m.oxygen and m.power then return true end end
  return false
end
local CHAPTERS={
  {name="Emergency Awakening",goal="Recover both wreck caches and repair: hull 90, oxygen 20, battery 20 (Ctrl+H)",
    done=function() return store.hellion.outcome=="rescued" end},
  {name="Dead Ships",goal="Arm a derelict expedition (Ctrl+D), take at least one cache and get 3 km clear",
    done=function() return store.derelict~=nil and store.derelict.outcome=="escaped" end},
  {name="Dust",goal="Bank 30 ore: mine and retreat 3 km, or bring scrap home from derelicts",
    done=function() return (economy().banked or 0)>=30 end},
  {name="Foothold",goal="Dock at one station and build a refinery, oxygen and power there (Ctrl+E)",done=foothold},
  {name="Periapsis",goal="Dock with Icarus (Ctrl+I) through periapsis, collect 12 samples and get 5 km clear",
    done=function() return store.icarus~=nil and store.icarus.outcome=="rescued" end},
  {name="The Long Night",goal="Stock up, then begin the night (Ctrl+J) and stay alive for 4 minutes",
    done=function() return store.campaign.night==0 and store.hellion.outcome=="active" end}}
local function campaign_goal()
  local c=store.campaign
  local chapter=c and CHAPTERS[c.chapter]
  if not chapter then return "Campaign complete" end
  if c.night and c.night>0 then return ("The Long Night: %d seconds to dawn"):format(c.night) end
  return ("Chapter %d of %d, %s: %s"):format(c.chapter,#CHAPTERS,chapter.name,chapter.goal)
end
local mission_wait=0
local function campaign_mission()
  local c=store.campaign
  local chapter=CHAPTERS[c.chapter]
  c.mission=nil
  if not chapter then return end
  local id,why=game.mission{id="hellion_chapter_"..c.chapter,title="Hellion: "..chapter.name,text=chapter.goal,
    start=true,reward={credits=c.chapter*5000},steps={{task=chapter.goal}}}
  c.mission=id
  mission_wait=300   -- at most 30 calls an hour are allowed
  if not id then print("Hellion mission: "..tostring(why)) end
end
local function campaign_checkpoint()
  store.campaign.checkpoint={hellion=copy(store.hellion),economy=copy(economy())}
end
local function campaign_start()
  if not store.campaign then
    store.campaign={chapter=1}
    campaign_checkpoint()
    if store.hellion.outcome~="active" or store.hellion.seconds>0 then   -- a save from before the campaign
      store.campaign.checkpoint={hellion=fresh(),economy=copy(economy())}
    end
  end
  campaign_mission()
end
local function campaign_tick()
  local c,s=store.campaign,store.hellion
  if not c or not s then return end
  local chapter=CHAPTERS[c.chapter]
  if not chapter then return end
  if not c.mission then
    mission_wait=mission_wait-1
    if mission_wait<=0 then campaign_mission() end
  end
  if s.outcome=="lost" then
    if not c.defeated then
      c.defeated=true
      game.defeat("Life support failed in \""..chapter.name.."\". Choose Keep playing and press Ctrl+J to try the chapter again.")
    end
    return
  end
  if not chapter.done() then return end
  if c.mission then game.mission_step(c.mission) end
  game.message("CAMPAIGN: \""..chapter.name.."\" complete.","mission")
  c.chapter=c.chapter+1; c.night=nil
  if c.chapter>#CHAPTERS then
    c.mission=nil; c.checkpoint=nil; s.outcome="rescued"
    local ok,why=game.victory("Dawn. Your ship held, your station held, and so did you. Hellion is survivable.")
    if not ok then print("Hellion victory refused: "..tostring(why)); game.message("CAMPAIGN: complete. Hellion is survivable.","mission") end
    return
  end
  campaign_mission()
  game.message("CAMPAIGN: "..campaign_goal(),"mission")
end
local function hazard_active()
  return (store.icarus and store.icarus.outcome=="active") or (store.derelict and store.derelict.outcome=="exposed")
    or (store.mining and store.mining.outcome=="exposed")
end
local function night_begin()
  local c,s=store.campaign,store.hellion
  if CHAPTERS[c.chapter]~=CHAPTERS[6] or c.night or s.outcome~="rescued" then return end
  if hazard_active() then game.message("CAMPAIGN: finish the expedition first.","mission"); return end
  campaign_checkpoint()
  c.night=NIGHT_SECONDS; s.outcome="active"
  game.message("THE LONG NIGHT: a flare has cut the grid. Air and charge drain fast for 4 minutes.","warning")
end
local function night_tick()
  local c,s=store.campaign,store.hellion
  if not c or not c.night or c.night<=0 or s.outcome~="active" then return end
  s.oxygen=clamp(s.oxygen-0.5); s.battery=clamp(s.battery-0.3); s.heat=clamp(s.heat+0.3)
  if s.oxygen<=0 then s.outcome="lost" else c.night=c.night-1 end
end
local function campaign_retry()
  local c=store.campaign
  if not c or not c.checkpoint or store.hellion.outcome~="lost" then return end
  store.hellion=copy(c.checkpoint.hellion); store.economy=copy(c.checkpoint.economy)
  store.crew=nil; c.night=nil; c.defeated=nil
  if c.chapter==1 then emergency_wrecks() end
  game.message("CAMPAIGN: "..campaign_goal(),"mission")
end
local function campaign_controls()
  local c=store.campaign
  local done={}
  for i,chapter in ipairs(CHAPTERS) do
    done[i]=(i<c.chapter and "Done: " or i==c.chapter and "Now: " or "Later: ")..chapter.name
  end
  game.window{id="campaign_controls",title="Hellion campaign",width=560,pause=false,content={
    {type="text",id="status",text=campaign_goal()},
    {type="separator"},
    {type="text",text=table.concat(done,"\n")},
    {type="button",id="night",text="Begin the Long Night",enabled=c.chapter==6 and not c.night},
    {type="button",id="retry",text="Try this chapter again",enabled=store.hellion.outcome=="lost"},
    {type="button",id="close",text="Close"}},
    on_action=function(ev)
      game.window_close("campaign_controls")
      if ev.id=="night" then night_begin() elseif ev.id=="retry" then campaign_retry() end
      show()
    end}
end
-- A key the player already uses is refused; say so instead of leaving the screen unreachable.
local function key(k)
  local ok,why=game.hotkey(k)
  if not ok then
    print("Hellion key refused: "..k.key.." "..tostring(why))
    game.message(k.text..": the key "..k.key.." is already in use, so this screen has no key.","warning")
  end
end
-- Global in this mod only: lets a play session (gu_modder play lua) open every screen and check its content.
hellion_windows={engineering=controls,icarus=icarus_controls,derelict=derelict_controls,economy=economy_controls,crew=crew_controls,campaign=campaign_controls}
game.on("start",function()
  if not store.hellion then store.hellion=fresh(); game.message("Emergency Awakening: Ctrl+H opens engineering controls, Ctrl+J the campaign.","mission") end
  key{key="Ctrl+H",id="hellion_controls",text="Emergency engineering",on_press=controls}
  key{key="Ctrl+I",id="icarus_controls",text="Icarus expedition",on_press=icarus_controls}
  key{key="Ctrl+D",id="derelict_controls",text="Derelict expedition",on_press=derelict_controls}
  economy()
  key{key="Ctrl+E",id="economy_controls",text="Survival infrastructure",on_press=economy_controls}
  key{key="Ctrl+J",id="campaign_controls",text="Hellion campaign",on_press=campaign_controls}
  key{key="Ctrl+K",id="crew_controls",text="Crew support",on_press=crew_controls}
  if not store.hellion.wrecks_spawned then emergency_wrecks() end
  campaign_start()
  show()
  crew_note(); telemetry_write()
end)
game.every(2,telemetry_write)
game.on("salvaged",function(ev)
  -- A container opened by hand at one of the sites uses that site up.
  local p=game.ship_info("player")
  if ev.loot==false and p then
    for i,site in ipairs(store.sites or {}) do
      local km=site_distance(site,p)
      if km and km<=1 then table.remove(store.sites,i); break end
    end
  end
  recover(ev.loot); show()
end)
game.every(1,function()
  site_tick()
  derelict_tick()
  icarus_tick()
  icarus_show()
  local s=store.hellion
  if not s then return end
  if store.icarus and store.icarus.outcome=="active" then show(); return end
  night_tick(); advance(s); show()
end)

game.every(1,function()
  campaign_tick()
  crew_tick()
  crew_note()
  game.window_set{id="crew_controls",set={status={text=crew_text()}}}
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
  if not s or (s.outcome~="exposed" and s.outcome~="failed") then return end
  local p=game.ship_info("player")
  if not p then return end
  if p.sector~=s.sector or p.docked_at then s.distance=3
  else s.distance=math.sqrt((p.x-s.x)^2+(p.y-s.y)^2+((p.z or 0)-s.z)^2) end
  if s.distance>=3 then
    s.dust=clamp(s.dust-8)
    if s.dust==0 and s.outcome=="failed" then store.mining=nil; game.message("MINING: systems recovered. That ore is lost.","mission"); return end
    if s.dust==0 then s.outcome="clear"; local e=economy(); e.ore=e.ore+s.ore; e.banked=(e.banked or 0)+s.ore; game.message("MINING: clear of debris. Systems stabilized.","mission") end
  elseif s.outcome=="exposed" then
    s.dust=clamp(s.dust+1)
    environmental_damage("dust",math.max(0,(s.dust-30)/70))
    if s.dust>=65 and not s.warned then
      s.warned=true; game.message("MINING: critical dust exposure. Stop mining and fly 3 km clear.","mission")
    end
    if s.dust>=100 then
      s.outcome="failed"
      s.ore=0
      game.message("MINING: life support overwhelmed and the ore is lost. Get 3 km clear before mining again.","mission")
      if store.hellion and store.hellion.outcome=="active" then store.hellion.oxygen=math.max(0,store.hellion.oxygen-25) end
    end
  end
  mining_show(); show()
end)
