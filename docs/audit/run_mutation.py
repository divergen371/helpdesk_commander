#!/usr/bin/env python3
"""Mutation test for priv/ci/check_agent_conventions.exs.

For each rule AC001-AC012:
  1. build a minimal fixture containing only that violation
  2. run the real checker  -> expect exit 1 and the rule id
  3. run a mutated checker with that rule disabled -> expect exit 0
  4. restore is implicit (the real checker is never modified)

Writes one log per rule into docs/audit/evidence/mutation/ and prints a summary.
"""

import hashlib
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CHECKER = ROOT / "priv" / "ci" / "check_agent_conventions.exs"
OUT = ROOT / "docs" / "audit" / "evidence" / "mutation"

CASES = [
    ("AC001", "check_css_apply", "assets/css/x.css", ".a {\n  @apply px-2;\n}\n"),
    ("AC002", "check_http_clients", "lib/x.ex", 'defmodule X do\n  def f, do: HTTPoison.get("u")\nend\n'),
    ("AC003", "check_flash_group", "lib/x.html.heex", "<Layouts.flash_group flash={@flash} />\n"),
    ("AC004", "check_inline_script", "lib/x.html.heex", "<script>x()</script>\n"),
    ("AC005", "check_live_navigation", "lib/x.ex", 'defmodule X do\n  def f, do: live_redirect(to: "/")\nend\n'),
    ("AC006", "check_phx_update", "lib/x.html.heex", '<div phx-update="append"></div>\n'),
    ("AC007", "check_e_sigil", "lib/x.ex", 'defmodule X do\n  def f, do: ~E"<div></div>"\nend\n'),
    ("AC008", "check_form_for", "lib/x.ex", "defmodule X do\n  def f(d), do: Phoenix.HTML.form_for(d, fn x -> x end)\nend\n"),
    ("AC009", "check_heroicons_module", "lib/x.ex", "defmodule X do\n  def f, do: Heroicons.x()\nend\n"),
    ("AC010", "check_enum_each_in_templates", "lib/x.html.heex", "<%= Enum.each(@x, fn x -> x end) %>\n"),
    ("AC011", "check_extras", "mix.exs", 'defmodule X.MixProject do\n  use Mix.Project\n  def project, do: [app: :x, extras: ["docs/MISSING.md"]]\nend\n'),
    ("AC012", "check_process_sleep", "test/x_test.exs", "defmodule XTest do\n  test \"t\", do: Process.sleep(1)\nend\n"),
]


def run_checker(root: Path, checker: Path):
    env = dict(os.environ, CONVENTIONS_ROOT=str(root))
    proc = subprocess.run(
        ["elixir", str(checker)], cwd=str(ROOT), env=env,
        capture_output=True, text=True,
    )
    return proc.returncode, proc.stdout + proc.stderr


def main() -> int:
    source = CHECKER.read_text()
    checker_sha = hashlib.sha256(source.encode()).hexdigest()
    OUT.mkdir(parents=True, exist_ok=True)

    failures = []
    print(f"checker sha256: {checker_sha}")

    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        for rule_id, func, rel, content in CASES:
            fixture = tmp / rule_id
            (fixture / rel).parent.mkdir(parents=True, exist_ok=True)
            (fixture / rel).write_text(content)

            code, output = run_checker(fixture, CHECKER)
            detected = code == 1 and f"[{rule_id}]" in output

            needle = f"check: &{func}/1"
            if source.count(needle) != 1:
                failures.append(f"{rule_id}: expected exactly one occurrence of {needle!r}")
                continue
            mutated_src = source.replace(needle, "check: fn _ -> [] end")
            # keep only the log; the mutated copy is a throwaway
            mutated = tmp / f"{rule_id}-mutated.exs"
            mutated.write_text(mutated_src)

            mcode, moutput = run_checker(fixture, mutated)
            mutant_clean = mcode == 0

            log = [
                f"rule: {rule_id}",
                f"fixture: {rel}",
                f"checker_sha256: {checker_sha}",
                f"--- real checker (expect exit 1 and [{rule_id}]) ---",
                f"exit: {code}",
                output.rstrip(),
                f"--- mutated checker, {func} disabled (expect exit 0) ---",
                f"exit: {mcode}",
                moutput.rstrip(),
                f"RESULT: {'PASS' if detected and mutant_clean else 'FAIL'}",
            ]
            (OUT / f"{rule_id}.txt").write_text("\n".join(log) + "\n")

            status = "PASS" if detected and mutant_clean else "FAIL"
            print(f"{rule_id}: real_exit={code} mutated_exit={mcode} {status}")
            if status == "FAIL":
                failures.append(rule_id)

    summary = [
        f"checker: {CHECKER.relative_to(ROOT)}",
        f"checker_sha256: {checker_sha}",
        f"rules: {len(CASES)}",
        f"passed: {len(CASES) - len(failures)}",
        f"failed: {len(failures)}",
    ]
    (OUT / "summary.txt").write_text("\n".join(summary) + "\n")
    print("\n".join(summary))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
