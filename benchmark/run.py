#!/usr/bin/env python3
"""Measure launcher startup in both modes and the resident mode's idle cost."""

from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "remya-core/tool/benchmark"))
from result import main
from startup import App, measure

EXECUTABLE = Path.home() / ".local/bin/remya_launcher"
APP = App(
    executable=EXECUTABLE,
    unit="top.remya.launcher.gui.service",
    preference="remya-launcher.resident-startup",
    namespace="remya-launcher",
    open=("--toggle",),
    close=(str(EXECUTABLE), "--toggle"),
    every_output=False,
)
LIMITS = {"on_demand": 600, "resident": 150, "memory": 170, "cpu": 1}
SUMMARY = (
    "Launcher opens in {resident} ms with fast startup, which keeps {memory} MiB resident at "
    "{cpu}% of one CPU core while idle, or in {on_demand} ms on demand "
    "(median of 10 opens with {displays} displays, {machine})."
)

if __name__ == "__main__":
    raise SystemExit(main(EXECUTABLE, lambda: measure(APP), LIMITS, SUMMARY))
