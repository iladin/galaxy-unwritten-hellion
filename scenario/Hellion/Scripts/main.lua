-- Independent survival model; game resources are simulated, not native hull or cargo.
local function fresh()
  return {oxygen=45,battery=25,fuel=4,hull=30,kits=1,wrecks=2,generator=true,outcome="active",seconds=0}
end
local function clamp(n) return math.max(0,math.min(100,n)) end
local function advance(s)
  if s.outcome ~= "active" then return end
  local burn = s.generator and math.min(s.fuel,0.1) or 0
  s.fuel = math.max(0,s.fuel-burn)
  s.battery = clamp(s.battery+burn*20-1)
  s.oxygen = clamp(s.oxygen+(s.battery>0 and 0.4 or 0)-0.2-(100-s.hull)*0.01)
  s.seconds = s.seconds+1
  if s.oxygen<=0 or s.hull<=0 then s.outcome="lost"
  elseif s.hull>=90 and s.oxygen>=20 and s.battery>=20 then s.outcome="rescued" end
end
local function action(s,id)
  if s.outcome~="active" then return end
  if id=="repair" and s.kits>0 and s.hull<100 then
    s.hull=clamp(s.hull+20); s.kits=s.kits-1
  elseif id=="salvage_event" and s.wrecks>0 then
    s.wrecks=s.wrecks-1; s.kits=s.kits+1; s.fuel=math.min(30,s.fuel+8)
  elseif id=="generator" then s.generator=not s.generator end
end
local function show()
  local s=store.hellion
  if not s then return end
  local status=("%s | Fuel %.1f | Kits %d | Wrecks %d | Generator %s"):format(s.outcome,s.fuel,s.kits,s.wrecks,s.generator and "ON" or "OFF")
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
    {type="button",id="close",text="Back to flying"}},
    on_action=function(ev)
      if ev.id=="close" then game.window_close("hellion_controls"); return end
      if ev.id=="repair" or ev.id=="generator" then action(store.hellion,ev.id); show() end
    end}
end
game.on("start",function()
  if not store.hellion then store.hellion=fresh(); game.message("Emergency Awakening: Ctrl+H opens engineering controls.","mission") end
  game.hotkey{key="Ctrl+H",id="hellion_controls",text="Emergency engineering",on_press=controls}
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
  if ev.loot==false and store.hellion then action(store.hellion,"salvage_event"); show() end
end)
game.every(1,function()
  local s=store.hellion
  if not s then return end
  local before=s.outcome
  advance(s); show()
  if before~=s.outcome then
    if s.outcome=="rescued" then game.victory("Life support stabilized. You survived Emergency Awakening.")
    else game.message("Life support failed. Emergency Awakening lost.","mission") end
  end
end)
