# Emergency Awakening native candidate

Uses the format-2 scenario manifest, start event, persistent store, timers, panels, windows and hotkeys demonstrated by Squadron Space CEO (90646e4). Ctrl+H opens engineering controls. Oxygen, hull, fuel and battery are scenario-local values, not actual game ship properties. Salvage caches are abstract button actions; loss freezes the survival model rather than destroying the ship. The real-time model intentionally differs from the Python ten-second action turns.

CI checks Lua with a mocked game API and produces a candidate ZIP. Neither the start-data override nor the native runtime has been validated in the installed game. Do not treat the artifact as a verified release. Lab validation must use an isolated ModKit session and preserve personal saves.
