# Galaxy Unwritten: Hellion

An independent survival expansion prototype inspired by [OpenHellion](https://github.com/OpenHellion/OpenHellion). Not affiliated with either game. No upstream code or assets are included.

[Project website](https://iladin.github.io/galaxy-unwritten-hellion/) · [Native scenario](scenario/README.md) · [CI builds](https://github.com/iladin/galaxy-unwritten-hellion/actions)

## Native scenario candidate
Emergency Awakening, Icarus, mining exposure, persistent subsystem damage, field maintenance, derelict expeditions, survival infrastructure, and optional crew support and telemetry are implemented in Lua. Native compatibility remains experimental.

## Standalone Python prototype 0.1
A deterministic ship survival simulator: oxygen, battery, fuel, hull integrity, leaks, emergency repair and generator management. This Python component is a standalone simulation, separate from the experimental Lua scenario.

Run with Python 3.11+: `python -m hellion`. Test with `python -m unittest discover -s tests -v`.

## Roadmap
- 0.1: survival core, native API discovery, damaged ship scenario.
- 0.2: salvage and repair economy.
- 0.3: station construction and resource processing.
- 0.4: optional [Squadron](https://github.com/iladin/galaxy-unwritten-squadron) crew and [Telemetry](https://github.com/iladin/galaxy-unwritten-telemetry) integration (in the scenario, see [its guide](scenario/README.md#crew-and-telemetry)).
- 1.0: validated survival campaign.

Native integration must be verified against actual game APIs before advertising compatibility. Use Galaxy Unwritten Lab for reviewed, isolated game playtests; public CI must not use private runners or personal saves.
