---
requires: rtk
---
## RTK (token-optimized CLI proxy)

Prefix shell commands with `rtk` (including in `&&` chains), e.g. `rtk git status`, `rtk cargo test`, `rtk pnpm install`. Commands without a filter pass through unchanged, so it is always safe. `rtk gain` shows savings; `rtk proxy <cmd>` runs a command unfiltered when debugging.
