#!/usr/bin/env python3
"""Re-run the adversarial review cases against the current checker."""
import os, subprocess, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CHECK = ROOT / "priv/ci/check_agent_conventions.exs"

CASES = [
    # name, files, expected rules
    ("crash-mask", {"mix.exs": 'defmodule M do\n  def project, do: [extras: ["missing.md"]]\nend\n',
                    "test/c_test.exs": 'defmodule CTest do\n  use ExUnit.Case\n  test "w", do: Process.sleep(10)\nend\n'},
     {"AC011", "AC012"}),
    ("script-data-src", {"lib/v.html.heex": '<script data-src="x.js">alert(1)</script>\n'}, {"AC004"}),
    ("script-upper", {"lib/v.html.heex": '<SCRIPT> alert(1) </SCRIPT>\n'}, {"AC004"}),
    ("e-lower-sigil", {"lib/v.ex": 'defmodule V do\n  def t, do: ~e"""<div>x</div>"""\nend\n'}, {"AC007"}),
    # Known limits, documented in the checker header: these are not detected.
    ("sleep-apply(limit)", {"test/c_test.exs": 'defmodule C do\n  test "w", do: apply(Process, :sleep, [10])\nend\n'}, set()),
    ("css-upper", {"assets/css/app.css": '.a { @APPLY flex; }\n'}, {"AC001"}),
    ("layout-rogue", {"lib/rogue/components/layouts.ex": 'defmodule R do\n  def f(a), do: flash_group(a)\nend\n'}, {"AC003"}),
    # A module literally named after the banned client is reported (accepted false positive).
    ("stub-name(fp)", {"lib/http_stub.ex": 'defmodule MyApp.HTTPoison.Fake do\n  def get(_u), do: {:ok, %{}}\nend\n'}, {"AC002"}),
    ("data-phx-update", {"lib/v.html.heex": '<div data-phx-update="append"></div>\n'}, set()),
    ("prose-text", {"lib/v.html.heex":
        '<p>flash_group live_redirect phx-update="append" Enum.each form_for( Heroicons. ~E" docs</p>\n'}, set()),
    ("real-violations", {"lib/v.html.heex": '<Layouts.flash_group flash={@flash} />\n<div phx-update="append"></div>\n<script>x()</script>\n'},
     {"AC003", "AC004", "AC006"}),
    ("embedded-h", {"lib/v.ex": 'defmodule V do\n  def f(assigns) do\n    ~H"""\n    <%= Enum.each(@i, fn i -> i end) %>\n    """\n  end\nend\n'}, {"AC010"}),
    ("extras-untracked-ok", {"mix.exs": 'defmodule M do\n  def project, do: [extras: ["docs/A.md"]]\nend\n', "docs/A.md": "# A\n"}, set()),
]


def run(files):
    with tempfile.TemporaryDirectory() as d:
        d = Path(d)
        for rel, content in files.items():
            p = d / rel
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(content)
        env = dict(os.environ, CONVENTIONS_ROOT=str(d))
        proc = subprocess.run(["elixir", str(CHECK)], cwd=ROOT, env=env,
                              capture_output=True, text=True)
        return proc.returncode, proc.stdout + proc.stderr


failures = []
for name, files, expected in CASES:
    code, out = run(files)
    found = {r for r in [f"AC{n:03d}" for n in range(1, 13)] if f"[{r}]" in out}
    ok = found == expected and ("** (" not in out)
    print(f"{name:22} exit={code} found={sorted(found) or '-'} expected={sorted(expected) or '-'} {'PASS' if ok else 'FAIL'}")
    if not ok:
        failures.append((name, out[:600]))

print(f"\n{len(CASES)-len(failures)}/{len(CASES)} passed")
for name, out in failures:
    print(f"--- {name}\n{out}")
raise SystemExit(1 if failures else 0)
