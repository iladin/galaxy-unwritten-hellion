# Galaxy Unwritten: Hellion

An independent survival expansion prototype inspired by [OpenHellion](https://github.com/OpenHellion/OpenHellion). Not affiliated with either game. No upstream code or assets are included.

## Prototype 0.1
A deterministic ship survival simulator: oxygen, battery, fuel, hull integrity, leaks, emergency repair and generator management. This is a standalone simulation, not yet an installable Galaxy Unwritten mod.

Run with Python 3.11+: `python -m hellion`. Test with `python -m unittest discover -s tests -v`.

## Roadmap
- 0.1: survival core, native API discovery, damaged ship scenario.
- 0.2: salvage and repair economy.
- 0.3: station construction and resource processing.
- 0.4: optional Squadron crew and Telemetry integration.
- 1.0: validated survival campaign.

Native integration must be verified against actual game APIs before advertising compatibility. Use Galaxy Unwritten Lab for reviewed, isolated game playtests; public CI must not use private runners or personal saves.
