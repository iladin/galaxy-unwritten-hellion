"""Emergency Awakening: standalone playable survival scenario."""
from dataclasses import dataclass, replace
from hellion import Ship, tick, repair

@dataclass(frozen=True)
class Mission:
    ship: Ship = Ship(oxygen=45, battery=25, fuel=4, hull=30, repair_kits=1)
    seconds: int = 0
    wrecks: int = 2
    generator: bool = True
    outcome: str = "active"

def step(m: Mission, action: str) -> Mission:
    if m.outcome != "active":
        return m
    if action not in ("wait", "repair", "salvage", "generator"):
        raise ValueError("unknown action")
    s = m.ship
    if action == "repair":
        s = repair(s)
    if action == "salvage" and m.wrecks:
        s = replace(s, fuel=min(30, s.fuel+8), repair_kits=s.repair_kits+1)
        m = replace(m, wrecks=m.wrecks-1)
    if action == "generator":
        m = replace(m, generator=not m.generator)
    for _ in range(10):
        s = tick(s, generator=m.generator)
    outcome = "lost" if not s.alive else "rescued" if s.hull >= 90 and s.oxygen >= 20 and s.battery >= 20 else "active"
    return replace(m, ship=s, seconds=m.seconds+10, outcome=outcome)

def main():
    m = Mission()
    print("EMERGENCY AWAKENING — restore hull, oxygen and power.")
    while m.outcome == "active":
        print(m)
        try:
            action = input("wait / repair / salvage / generator / quit > ").strip().lower()
        except (EOFError, KeyboardInterrupt):
            return
        if action == "quit":
            return
        try:
            m = step(m, action)
        except ValueError as exc:
            print(exc)
    print(m.outcome, m)

if __name__ == "__main__":
    main()
