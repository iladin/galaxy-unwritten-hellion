local start,tick,open,click
local victories=0
store={}
game={
 on=function(_,fn) start=fn end,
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
click{id="repair"}; click{id="salvage"}; click{id="repair"}; click{id="salvage"}; click{id="repair"}
assert(s.hull==90 and s.wrecks==0 and s.kits==0)
tick(); assert(s.outcome=="rescued" and victories==1)
tick(); start(); assert(store.hellion==s and victories==1)
store={}; start(); open(); click{id="generator"}
for i=1,200 do tick() end
assert(store.hellion.outcome=="lost" and store.hellion.oxygen==0)
print("Native Lua mock survival tests passed")
