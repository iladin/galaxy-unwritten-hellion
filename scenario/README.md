# Emergency Awakening native candidate

Uses the format-2 scenario manifest, start event, persistent store, timers, panels, windows and hotkeys demonstrated by Squadron Space CEO (90646e4). Ctrl+H opens engineering controls. Oxygen, hull, fuel and battery are scenario-local values, not actual game ship properties. Salvage caches are abstract button actions; loss freezes the survival model rather than destroying the ship. The real-time model intentionally differs from the Python ten-second action turns.

CI checks Lua with a mocked game API and produces a candidate ZIP. Neither the start-data override nor the native runtime has been validated in the installed game. Do not treat the artifact as a verified release. Lab validation must use an isolated ModKit session and preserve personal saves.

## Icarus Station: Periapsis

Ctrl+I starts an optional persistent environmental encounter. A 120-second simulated Keplerian orbit drives proximity warnings and thermal load; attaching recovers data while consuming reserves. Depart with 12 samples to survive. No enemies are required. This is a scenario-local prototype: no native orbital motion, physical docking, planetary rendering or sound is implemented. The flight HUD and open control window receive live telemetry each game second. Mock tests cover recovery, critical exposure and persistence.

Icarus now selects a real nearby station in the player's sector. Native docking determines exposure and data recovery; native undocking and at least 5 km separation are required to finish. The station is an existing world object, not a newly spawned orbiting station. The thermal hazard and orbital phase remain simulated. No native hull damage is claimed.

The expedition requires a docked critical periapsis observation, not just data collected at apoapsis. Undocking does not remove thermal exposure: it falls linearly with actual station distance until 5 km. Emergency Awakening's separate timer pauses during an active Icarus expedition to avoid conflicting endings. These are scenario-local hazards, not native hull damage.

Mining now starts a persistent abrasive-dust exposure encounter on native mined events. The hazard follows the last mining location; retreat 3 km or dock/change sector to cool down. Failure costs 25 simulated emergency oxygen if that scenario is active. Native cargo, hull and mining equipment are not modified. Failure currently ends the mining encounter for that save.

## Emergency engineering
Ctrl+H switches power priority between oxygen and cooling and repairs reactor, cooling, life support or battery health for one kit each. Heat above 70 causes cascading degradation. Battery health caps available charge; reactor health limits generation; cooling and life support health reduce their effectiveness. Existing saves initialize missing subsystem state at full health. All effects are scenario-local; no native propulsion or equipment damage is implemented. Initial balance: 35 health per repair, 70 heat threshold.

Environmental wear persists in the shared engineering state even after an encounter ends or Emergency Awakening is won. Icarus thermal exposure damages reactor, cooling and battery in proportion to orbital danger and distance exposure; dust above 30% damages cooling and life support while inside the mining hazard. Safe separation stops wear, not damage. Crossing 50% subsystem health triggers a warning. Repairs remain available after rescue, but not after Emergency Awakening loss. These are simulated ship systems, not native equipment damage.

Field maintenance: Ctrl+H emergency shutdown cuts fuel consumption and generator heat; restart with the existing generator toggle. A life support bypass costs five battery points, lasts 20 active engineering ticks, raises effective life support to at least 60% and adds heat. It cannot stack. Docked maintenance costs one salvage kit, restores 25 health to each subsystem and clears heat and bypass; unavailable while Icarus or mining exposure is active. Maintenance uses simulated supplies and native docking, not native station services. Bypass only affects active Emergency Awakening simulation.

Derelict expeditions (Ctrl+D): arm, open a native salvage container while undocked, and recover up to three simulated caches. Each cache costs 12 stability; exposure costs two stability per second and causes persistent dust wear. Escape 3 km or leave the sector to bank one kit and four fuel per cache. Collapse loses unbanked supplies and inflicts 20 simulated hull damage. Expedition state persists. Native wreck identity and physical destruction are not modeled; the first salvage event anchors the hazard at the player's position.

Survival infrastructure (Ctrl+E): safely retreat from mining to bank ore; emergency salvage and escaped derelicts yield components. Dock at an existing native station to construct persistent local refinery, workshop, oxygen and power modules. Refining and refills consume fuel; fabrication consumes metal and components. Construction is simulated and immediate, not native station geometry. No passive production or free supplies. Modules persist per sector and station ID.

## Crew and telemetry
Both are optional, and both can be switched off on the game's Mods page.

Crew support (Ctrl+K): assign the nearest of your other ships and choose its duty. It helps only while it is alive, undocked, above 25% hull and within 3 km of you. Life support transfer moves 0.3 oxygen per second to your ship, or to the Icarus expedition while one runs, for 0.05 fuel. Damage control repairs the weakest subsystem up to 60% for one component per 20 points. Hellion never orders the ship: fly it with the map's follow order, an AI companion, or a [Squadron](https://github.com/iladin/galaxy-unwritten-squadron) pilot. Without a second ship nothing changes.

Companion notes: with `game.ai_note`, companions can read the current alarms and the crew ship's duty as information. Squadron's own pilots do not read these notes yet, so they fly the crew ship but do not talk about it.

Telemetry: every two seconds the scenario writes `Saved/ModData/iladin.hellion.json`, on this computer only. Its first part is export schema 1 of [Telemetry](https://github.com/iladin/galaxy-unwritten-telemetry), so `python telemetry.py --export-file <that file>` reads it without the separate telemetry mod, for your ship and sector. It does not list nearby ships and stations. The `hellion` part (version 1) holds the survival state: reserves, subsystems, alarms, supplies, hazards and crew. Telemetry does not show that part yet; a stream overlay can read it from the file.
