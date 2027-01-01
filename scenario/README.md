# Emergency Awakening native candidate

Uses the format-2 scenario manifest, start event, persistent store, timers, panels, windows and hotkeys demonstrated by Squadron Space CEO (90646e4). Ctrl+H opens engineering controls. Oxygen, hull, fuel and battery are scenario-local values, not actual game ship properties. Salvage caches are abstract button actions; loss freezes the survival model rather than destroying the ship. The real-time model intentionally differs from the Python ten-second action turns.

CI checks Lua with a mocked game API and produces a candidate ZIP. Neither the start-data override nor the native runtime has been validated in the installed game. Do not treat the artifact as a verified release. Lab validation must use an isolated ModKit session and preserve personal saves.

## Icarus Station: Periapsis

Ctrl+I starts an optional persistent environmental encounter. A 120-second simulated Keplerian orbit drives proximity warnings and thermal load; attaching recovers data while consuming reserves. Depart with 12 samples to survive. No enemies are required. This is a scenario-local prototype: no native orbital motion, physical docking, planetary rendering or sound is implemented. The flight HUD and open control window receive live telemetry each game second. Mock tests cover recovery, critical exposure and persistence.
