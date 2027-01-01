# Integration gate

The simulation uses normalized resource units, not physical pressure or verified game fields. Before native packaging, inspect the installed game mod schema and supported hooks using Galaxy Unwritten Lab. Record game version and exact evidence for reading ship state, advancing simulation time, exposing warnings, persisting state and applying repair effects. Do not invent hooks or modify saves directly.

If writable hooks are unavailable, implement a clearly labeled external companion simulation instead. Use a versioned adapter boundary and fail closed on unsupported versions. Never claim a game playtest from standalone CI.

## Provenance
OpenHellion is a reference for gameplay concepts only. Its repository contains mixed licensing and separate asset terms. Do not import code or assets without per-file rights review and required notices.
