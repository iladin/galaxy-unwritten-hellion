"""Standalone deterministic survival prototype; no game API assumptions."""
from dataclasses import dataclass, replace
import math

@dataclass(frozen=True)
class Ship:
    oxygen: float = 100
    battery: float = 100
    fuel: float = 30
    hull: float = 70
    repair_kits: int = 2
    alive: bool = True

def tick(ship: Ship, seconds: float = 1, generator: bool = True) -> Ship:
    if not math.isfinite(seconds) or not 0 <= seconds <= 1:
        raise ValueError("tick must be between zero and one second")
    if not ship.alive or seconds == 0:
        return ship
    burn = min(ship.fuel, 0.1 * seconds) if generator else 0
    battery = max(0, min(100, ship.battery + burn * 20 - seconds))
    leak = (100 - ship.hull) * 0.01
    oxygen = max(0, min(100, ship.oxygen + (0.4 if battery > 0 else 0) * seconds - (0.2 + leak) * seconds))
    return replace(ship, oxygen=oxygen, battery=battery, fuel=ship.fuel-burn, alive=oxygen > 0 and ship.hull > 0)

def repair(ship: Ship) -> Ship:
    if not ship.alive or ship.repair_kits <= 0 or ship.hull >= 100:
        return ship
    return replace(ship, hull=min(100, ship.hull+20), repair_kits=ship.repair_kits-1)

if __name__ == "__main__":
    ship = Ship()
    for second in range(120):
        if second == 30:
            ship = repair(ship)
        ship = tick(ship)
    print(ship)
