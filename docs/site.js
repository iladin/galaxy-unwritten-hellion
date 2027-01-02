// Workshop address in one place. Empty until the item exists: the buttons then lead to the install section.
const SHOP = "";
{
  const $ = id => document.getElementById(id);
  if (SHOP) document.querySelectorAll("[data-shop]").forEach(a => a.href = SHOP);
  if (new URLSearchParams(location.search).has("brother")) $("dare").hidden = false;

  $("chapters").innerHTML = [
    ["Emergency Awakening", "Your hull leaks faster than your scrubbers work. Strip two wrecks and seal it before the air is gone."],
    ["Dead Ships", "Board a derelict group that starts to fall apart at your first touch. Grab one cache and run, or get greedy."],
    ["Dust", "Bring home ore. Every rock you cut throws up grit that eats your filters, so know when to back away."],
    ["Foothold", "Turn scrap into a refinery, an air plant and a power module at a station you choose."],
    ["Periapsis", "Stay docked to Icarus while it dives past a planet. Take your samples, then get out of the heat."],
    ["The Long Night", "No grid for four minutes. Win this and you've won the scenario."],
  ].map(([name, text]) => `<li><h3>${name}</h3><p>${text}</p></li>`).join("");

  // The first chapter, as scenario/Hellion/Scripts/main.lua computes it: one step is one second of game time.
  const clamp = n => Math.max(0, Math.min(100, n));
  const FLIGHT = 25, HOLD = 5;      // the trip and the five slow seconds beside the wreck
  const fresh = () => ({oxygen: 45, battery: 25, fuel: 4, hull: 30, kits: 1, wrecks: 2, generator: true, seconds: 0, heat: 0, trip: 0, outcome: "active"});
  function advance(s) {
    const burn = s.generator ? Math.min(s.fuel, .1) : 0;
    s.fuel = Math.max(0, s.fuel - burn);
    const power = Math.min(100, s.battery + burn * 20);
    const life = Math.min(.6, power), cool = Math.min(.4, power - life);
    s.battery = clamp(power - life - cool);
    s.heat = clamp(s.heat + burn * 8 + .2 - cool * 3);
    s.oxygen = clamp(s.oxygen + life / .6 * .4 - .2 - (100 - s.hull) * .01);
    s.seconds++;
    if (s.oxygen <= 0) s.outcome = "lost";
    else if (s.hull >= 90 && s.oxygen >= 20 && s.battery >= 20) s.outcome = "rescued";
  }
  function repair(s) { if (s.kits > 0 && s.hull < 100) { s.hull = clamp(s.hull + 20); s.kits--; } }
  function cache(s) { s.wrecks--; s.kits++; s.fuel = Math.min(30, s.fuel + 8); }
  window.hellion = {fresh, advance, repair, cache, FLIGHT, HOLD};   // for the test against the Lua

  let s = fresh(), timer = null, last = s.oxygen;
  const say = text => $("log").textContent = text;
  function draw() {
    $("air").textContent = Math.ceil(s.oxygen);
    $("m-hull").style.width = s.hull + "%"; $("t-hull").textContent = `${s.hull} of 90 needed`;
    $("m-bat").style.width = s.battery + "%"; $("t-bat").textContent = Math.round(s.battery);
    $("stock").textContent = `Repair kits: ${s.kits}. Fuel: ${s.fuel.toFixed(1)}. Wrecks left: ${s.wrecks}.`;
    const loss = last - s.oxygen; last = s.oxygen;
    if (timer) $("rate").textContent = loss > .001 ? `Gone in ${Math.ceil(s.oxygen / loss)} seconds` : "Holding. Breathe.";
    $("console").classList.toggle("low", s.oxygen < 20);
    $("b-kit").disabled = !timer || !s.kits || s.hull >= 100;
    $("b-fly").disabled = !timer || !s.wrecks || s.trip > 0;
    $("b-fly").textContent = s.trip > HOLD ? `On the way: ${s.trip - HOLD} s` : s.trip > 0 ? "Hold steady" : "Fly to a wreck";
    $("b-gen").disabled = !timer;
    $("b-gen").textContent = s.generator ? "Generator off" : "Generator on";
  }
  function end() {
    clearInterval(timer); timer = null;
    $("b-start").textContent = "Try again";
    if (s.outcome === "rescued") {
      $("rate").textContent = "You made it.";
      say(`Sealed after ${s.seconds} seconds with ${Math.round(s.oxygen)} oxygen left. That was chapter one. There are five more, and they're worse.`);
    } else {
      $("rate").textContent = "Lost.";
      say(`The air ran out after ${s.seconds} seconds. ${s.hull === 30 ? "You never used that repair kit." : "Patch early, and don't wait to fly."}`);
    }
  }
  function tick() {
    if (s.trip > 0 && --s.trip === 0) { cache(s); say("Cache recovered: a repair kit and eight units of fuel."); }
    advance(s);
    if (s.outcome !== "active") end();
    draw();
  }
  $("b-start").onclick = () => {
    clearInterval(timer); s = fresh(); last = s.oxygen;
    timer = setInterval(tick, 1000 / 3);
    $("b-start").textContent = "Start over"; $("rate").textContent = "Leaking";
    say("Alarms. The hull is at 30 and you're losing air every second."); draw();
  };
  $("b-kit").onclick = () => { repair(s); say(`Patched. Hull at ${s.hull}.`); draw(); };
  $("b-fly").onclick = () => { s.trip = FLIGHT + HOLD; say("Burning for the wreck. Nothing to do but watch the gauge."); draw(); };
  $("b-gen").onclick = () => { s.generator = !s.generator; say(s.generator ? "Generator running. It burns fuel." : "Generator off. You're on battery now."); draw(); };
  draw();
}
