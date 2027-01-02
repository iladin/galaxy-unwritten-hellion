# Galaxy Unwritten: Hellion

An independent survival expansion prototype inspired by [OpenHellion](https://github.com/OpenHellion/OpenHellion). Not affiliated with either game. No upstream code or assets are included.

![Hellion: 90 seconds of air](docs/img/share.jpg)

**[Subscribe on the Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3868466616)**

[Project website and playable first emergency](https://iladin.github.io/galaxy-unwritten-hellion/) · [Native scenario](scenario/README.md) · [CI builds](https://github.com/iladin/galaxy-unwritten-hellion/actions)

## Native scenario
Emergency Awakening, Icarus, mining exposure, persistent subsystem damage, field maintenance, derelict expeditions, survival infrastructure, optional crew support and telemetry, and a six-chapter [campaign](scenario/README.md#campaign) are implemented in Lua. Native compatibility remains experimental.

## Standalone Python prototype 0.1
A deterministic ship survival simulator: oxygen, battery, fuel, hull integrity, leaks, emergency repair and generator management. This Python component is a standalone simulation, separate from the experimental Lua scenario.

Run with Python 3.11+: `python -m hellion`. Test with `python -m unittest discover -s tests -v`.

## Roadmap
- 0.1: survival core, native API discovery, damaged ship scenario.
- 0.2: salvage and repair economy.
- 0.3: station construction and resource processing.
- 0.4: optional [Squadron](https://github.com/iladin/galaxy-unwritten-squadron) crew and [Telemetry](https://github.com/iladin/galaxy-unwritten-telemetry) integration (in the scenario, see [its guide](scenario/README.md#crew-and-telemetry)).
- 0.5 (in the scenario since version 0.4.0): six-chapter survival campaign.
- 1.0: the campaign played through and balanced by people.

Native integration must be verified against actual game APIs before advertising compatibility. Use Galaxy Unwritten Lab for reviewed, isolated game playtests; public CI must not use private runners or personal saves.

## Releasing

Describe the new version at the top of [CHANGELOG.md](CHANGELOG.md), raise the number in `scenario/Hellion/mod.json` and push to `main`.
[The release workflow](.github/workflows/release.yml) then adds the tag, the notes and the ZIP. A push without a new number releases nothing. The Steam Workshop is not touched: publish there separately, from the same commit.
