# Remya Launcher benchmark

`run.py` holds the app's configuration and limits. The measuring code is shared by
every Remya app and lives in the sibling Core checkout under
[`tool/benchmark/`](https://github.com/remya-apps/remya-core/tree/main/tool/benchmark).
Each release commits one result as `results/<version>.json`.

```bash
python benchmark/run.py                      # print the result
python benchmark/run.py --output result.json # also save it
```

It measures the installed release build and exits with 1 when a metric exceeds
its limit. The `benchmark` phase of the `remya-release` skill runs it on each
candidate, saves the result and updates the README's Performance section. A
release cannot be published without a passing result for the same bundle.

## Metrics

| Name | Meaning |
| --- | --- |
| `on_demand` | `remya_launcher --toggle` with fast startup off: a new process each time. |
| `resident` | The same command with fast startup on: the prewarmed process answers. |
| `memory` | Median PSS of the prewarmed app and its child processes over 60 idle seconds, after three opens. |
| `cpu` | Mean CPU of the prewarm unit's cgroup in the same window, as a percentage of one core. |

Startup times are medians of 10 opens after one discarded warm-up. The clock
starts before the command is launched and stops when the launcher window has
committed Flutter content at its final size, read from the Wayland protocol log.
It excludes the compositor's own presentation delay.

## Conditions

Run it in the workstation's Hyprland session with AC power, the usual three
displays and no builds or other heavy load. Windows open and close repeatedly
for about four minutes, so leave the keyboard and mouse alone. The run switches
the app's `resident-startup` preference and restores it and the prewarm unit at
the end. Compare results only between runs with the same displays.
