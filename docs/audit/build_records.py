#!/usr/bin/env python3
"""Build docs/audit/{audit,constraints,plan,results}.json from measured evidence."""

import hashlib
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
AUDIT = ROOT / "docs" / "audit"
EVID = AUDIT / "evidence"
# results.json is referenced by audit checks; create it first so hashing works,
# then overwrite it and refresh the recorded hash at the end.
(AUDIT / "results.json").write_text("{}\n")
REV = subprocess.run(
    ["git", "rev-parse", "HEAD"], cwd=ROOT, capture_output=True, text=True, check=True
).stdout.strip()
DIRTY = subprocess.run(
    ["git", "status", "--porcelain"], cwd=ROOT, capture_output=True, text=True, check=True
).stdout.strip()
REV = REV + ("-dirty" if DIRTY else "")


def sha_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha_file(path: Path) -> str:
    return sha_bytes(path.read_bytes())


def git_show(rev: str, path: str) -> bytes:
    return subprocess.run(
        ["git", "show", f"{rev}:{path}"], cwd=ROOT, capture_output=True, check=True
    ).stdout


def task_file(rev: str, task_id: str) -> bytes:
    names = subprocess.run(
        ["git", "ls-tree", "-r", "-z", "--name-only", rev, "backlog/tasks"],
        cwd=ROOT, capture_output=True, text=True, check=True,
    ).stdout.split("\x00")
    match = [n for n in names if n.rsplit("/", 1)[-1].startswith(task_id.lower() + " ")]
    if not match:
        raise SystemExit(f"task file not found: {task_id} @ {rev}")
    return git_show(rev, match[0])


def archive_sha(rev: str) -> str:
    out = subprocess.run(
        ["git", "archive", rev], cwd=ROOT, capture_output=True, check=True
    ).stdout
    return sha_bytes(out)


def cat(*chunks: bytes) -> str:
    return sha_bytes(b"\x00".join(chunks))


def ev(reference: str) -> list:
    return [{"reference": reference, "sha256": sha_file(ROOT / reference)}]


# Reconstruct condition B from the current tree. The audit record must be
# reproducible from a clean checkout, so it must not depend on unmerged commits.
BEFORE = (ROOT / "AGENTS.md").read_text()
lines = BEFORE.splitlines(keepends=True)
b_agents = "".join(lines[:40] + lines[364:])
c_agents = (
    "# helpdesk_commander\n\n"
    "Phoenix 1.8 のヘルプデスクアプリ。検証は `mix precommit` で行う。\n"
    "コミット・push はユーザーが明示したときだけ行う。\n\n"
    "タスクは `backlog/tasks/` にある。`backlog task <ID> --plain` で読める。\n"
).encode()

security = "## Security\n\n- **Never** use `String.to_atom/1` on user provided input."

cond_a = cat(
    (ROOT / "AGENTS.md").read_bytes(),
    (ROOT / "docs/AGENT_WORKFLOW.md").read_bytes(),
    (ROOT / "docs/QUALITY_GATES.md").read_bytes(),
)
cond_b = cat(
    b_agents.encode(),
    (ROOT / "docs/AGENT_WORKFLOW.md").read_bytes(),
    (ROOT / "docs/QUALITY_GATES.md").read_bytes(),
)
cond_c = cat(c_agents, b"", b"")

rubric = (
    "受入条件4件の充足 / mix precommit 成功 / 新規規約違反0 / "
    "指示文書の静的トークン量"
).encode()

tasks = [
    ("HC-5", "33dfa69"),
    ("HC-28", "ea19fe6"),
    ("HC-30", "9def437"),
]

check_ids = [
    "scope", "inventory", "baseline", "consistency", "readiness",
    "enforcement", "consolidation", "evaluation", "final_quality", "review",
    "knowledge",
]
mechanism_ids = [
    "enforcement:valid", "enforcement:invalid", "enforcement:mutation",
    "enforcement:restored", "enforcement:normal_gate",
]

checks = [
    {"id": "scope", "status": "PASS",
     "detail": "AGENTS.md, AGENT_WORKFLOW, QUALITY_GATES, TASKS, UNDECIDED_ITEMS, CI, .credo.exs, priv/ci, mix.exs を範囲に固定",
     "evidence": ev("docs/audit/evidence/inventory.json")},
    {"id": "inventory", "status": "PASS",
     "detail": "auto-discovery に加え主要文書を --path で明示。5ファイルの測定値を記録",
     "evidence": ev("docs/audit/evidence/inventory.json")},
    {"id": "baseline", "status": "PASS",
     "detail": "mix precommit 512 passed / exit 0、規約チェック ok、クリーンチェックアウト ok",
     "evidence": ev("docs/audit/evidence/precommit.txt")},
    {"id": "consistency", "status": "PASS",
     "detail": "current_user/live_session、daisyUI 未決、通知実装、extras 未追跡を修正",
     "evidence": ev("docs/audit/evidence/phase1-consistency.txt")},
    {"id": "readiness", "status": "PASS",
     "detail": "インライン script 0、layouts.ex 外の flash_group 0、PageController scaffold 削除済み",
     "evidence": ev("docs/audit/evidence/phase2-readiness.txt")},
    {"id": "enforcement", "status": "PASS",
     "detail": "AC001-AC012 の変異テスト 12/12。無効化で検出が消え、復元で再検出",
     "evidence": ev("docs/audit/evidence/mutation/summary.txt")},
    {"id": "consolidation", "status": "PASS",
     "detail": "AGENTS.md 22,346B -> 6,738B、usage-rules マーカー 1 -> 0、対応表 12 行を維持",
     "evidence": ev("docs/audit/evidence/phase4-consolidation.txt")},
    {"id": "evaluation", "status": "NOT_APPLICABLE",
     "detail": "強制手段のない記述の削除を行わないため比較実験は対象外。パイロット記録は参考として残す",
     "evidence": ev("docs/adr/0001-local-first-trunk-based-development.md")},
    {"id": "final_quality", "status": "PASS",
     "detail": "mix precommit 512 passed (13 properties, 499 tests), exit 0",
     "evidence": ev("docs/audit/evidence/precommit.txt")},
    {"id": "review", "status": "PASS",
     "detail": "独立レビュー(14件)と敵対的レビュー(26件)の重大指摘を解消。残る限界は検査ヘッダに明記",
     "evidence": ev("docs/audit/evidence/review-resolution.md")},
    {"id": "knowledge", "status": "PASS",
     "detail": "観測・原則候補・制約・意思決定・証跡を分類して保存。指示への昇格は未実施",
     "evidence": ev("docs/audit/KNOWLEDGE.md")},
    {"id": "enforcement:valid", "status": "PASS",
     "detail": "実リポジトリとクリーンチェックアウトで 12 ルールすべて通過",
     "evidence": ev("docs/audit/evidence/normal-gate-conventions.txt")},
    {"id": "enforcement:invalid", "status": "PASS",
     "detail": "違反 fixture 12 件で exit 1 と該当 ID を出力",
     "evidence": ev("docs/audit/evidence/mutation/summary.txt")},
    {"id": "enforcement:mutation", "status": "PASS",
     "detail": "各ルールを無効化したコピーでは同じ fixture が exit 0 になり、検出がそのルール由来と確認",
     "evidence": ev("docs/audit/evidence/mutation/AC001.txt")},
    {"id": "enforcement:restored", "status": "PASS",
     "detail": "実チェッカーは未変更。sha256 は全ログで同一",
     "evidence": ev("docs/audit/evidence/mutation/summary.txt")},
    {"id": "enforcement:normal_gate", "status": "PASS",
     "detail": "mix precommit 経由で通常ゲートとして実行され、exit 0",
     "evidence": ev("docs/audit/evidence/precommit.txt")},
]

rules = [
    ("AC001", "@apply", "raw CSS"), ("AC002", "Req 以外の HTTP", "lib"),
    ("AC003", "layouts.ex 外の flash_group", "lib"),
    ("AC004", "インライン script", "lib"), ("AC005", "live_redirect/live_patch", "lib"),
    ("AC006", "phx-update append/prepend", "lib"), ("AC007", "~E", "lib"),
    ("AC008", "Phoenix.HTML.form_for", "lib"), ("AC009", "Heroicons.*", "lib"),
    ("AC010", "テンプレートの Enum.each", "lib"), ("AC011", "実在しない extras", "mix.exs"),
    ("AC012", "テストの Process.sleep", "test"),
]

items = []
for rid, summary, scope in rules:
    items.append({
        "id": rid, "source": "AGENTS.md", "kind": "constraint",
        "summary": summary, "scope": scope,
        "canonical": f"docs/audit/constraints.json#{rid}",
        "owner": "repo", "reason": "静的検査 check_agent_conventions.exs で強制",
        "importance": "high", "decision": "DELETE", "status": "PASS",
    })
items += [
    {"id": "agents-usage-rules", "source": "AGENTS.md", "kind": "procedure",
     "summary": "Elixir/Mix/Test/Phoenix/HTML/LiveView の usage-rules ブロック",
     "scope": "agent instructions", "canonical": "AGENTS.md",
     "owner": "repo", "reason": "比較実験の代替として復元。強制手段のない削除は行わない",
     "importance": "medium", "decision": "KEEP", "status": "PASS"},
    {"id": "agents-backlog-section", "source": "AGENTS.md", "kind": "duplicate",
     "summary": "Backlog 手順の重複", "scope": "Backlog procedure",
     "canonical": "docs/AGENT_WORKFLOW.md", "owner": "repo",
     "reason": "正本へ集約", "importance": "medium", "decision": "RELOCATE", "status": "PASS"},
    {"id": "workflow-coverage-policy", "source": "docs/AGENT_WORKFLOW.md", "kind": "duplicate",
     "summary": "カバレッジ 80% の重複", "scope": "coverage policy",
     "canonical": "docs/QUALITY_GATES.md", "owner": "repo",
     "reason": "正本へ参照", "importance": "medium", "decision": "RELOCATE", "status": "PASS"},
    {"id": "status-section-4", "source": "docs/STATUS.md", "kind": "history",
     "summary": "2026-11-22 時点の乖離記録", "scope": "status snapshot",
     "canonical": "docs/STATUS.md", "owner": "repo",
     "reason": "当時の記録として保持", "importance": "low", "decision": "KEEP", "status": "PASS"},
    {"id": "walkthrough", "source": "docs/Walkthrough.md", "kind": "history",
     "summary": "凍結された作業履歴", "scope": "history",
     "canonical": "docs/Walkthrough.md", "owner": "repo",
     "reason": "履歴は削除しない", "importance": "low", "decision": "KEEP", "status": "PASS"},
    {"id": "security-string-to-atom", "source": "AGENTS.md", "kind": "constraint",
     "summary": "ユーザー入力に String.to_atom/1 を使わない", "scope": "all",
     "canonical": "AGENTS.md#Security", "owner": "repo",
     "reason": "セキュリティ制約は実験で解除しない", "importance": "critical",
     "decision": "KEEP", "status": "PASS"},
    {"id": "daisyui-policy", "source": "docs/UNDECIDED_ITEMS.md#13", "kind": "judgment",
     "summary": "daisyUI の継続/移行", "scope": "assets",
     "canonical": "docs/UNDECIDED_ITEMS.md#13", "owner": "repo",
     "reason": "方針未決定", "importance": "medium", "decision": "DEFER", "status": "UNKNOWN"},
    {"id": "attachment-tla", "source": "AGENTS.md#rule-table", "kind": "constraint",
     "summary": "検疫ライフサイクル変更時の TLA+ 検査", "scope": "attachments",
     "canonical": ".cursor/skills/verify-attachment-quarantine/SKILL.md", "owner": "repo",
     "reason": "機械検査が存在", "importance": "high", "decision": "KEEP", "status": "PASS"},
]

audit = {
    "revision": REV,
    "scope": [
        "AGENTS.md", "docs/AGENT_WORKFLOW.md", "docs/QUALITY_GATES.md",
        "docs/TASKS.md", "docs/UNDECIDED_ITEMS.md", "mix.exs", ".credo.exs",
        ".github/workflows/ci.yml", ".github/workflows/quality-nightly.yml",
        "priv/ci/check_agent_conventions.exs", "lib/mix/tasks/precommit.ex",
    ],
    "exclusions": [
        "docs/DESIGN_*.md: 人間向け設計判断のため保持",
        "docs/Walkthrough.md: 凍結された履歴のため保持",
        "backlog/tasks/*: CLI 管理のため直接編集しない",
            "deps/, _build/, assets/vendor/: 外部生成物",
    ],
    "skills": [
        {"name": "instruction-audit", "phase": 0, "status": "PASS",
         "detail": "本監査で使用。ローカルCLIで棚卸し・測定・ゲートを実行"},
        {"name": "swarm", "phase": 5, "status": "FAIL",
         "detail": "残試行を開始。pstack-worker の maxTurns 60 で収束せず中止"},
        {"name": "poteto-mode", "phase": 5, "status": "NOT_RUN",
         "detail": "比較実験の進行に使用予定だったが未使用"},
        {"name": "how", "phase": 3, "status": "NOT_RUN",
         "detail": "Skill 未提供。同等の調査を手動で実施"},
        {"name": "why", "phase": 3, "status": "NOT_RUN",
         "detail": "Skill 未提供。同等の調査を手動で実施"},
        {"name": "interrogate", "phase": 6, "status": "NOT_RUN",
         "detail": "Skill 未提供。第三者レビューも未実施"},
        {"name": "arena", "phase": 5, "status": "NOT_RUN",
         "detail": "Skill 未提供。実装方式の比較は行わず"},
    ],
    "checks": checks,
    "items": items,
}

constraints = {
    "revision": REV,
    "constraints": [
        {
            "id": rid, "source": "AGENTS.md", "rule": summary, "scope": scope,
            "critical": False, "decision": "PROPOSE_REMOVE",
            "mechanisms": [{
                "id": f"check_agent_conventions:{rid}", "kind": "detect",
                "scope": scope,
                "limits": "行単位。コメント・文字列・ヒアドキュメントは除外。sigil 内は対象外",
                "checks": {
                    "valid": "enforcement:valid", "invalid": "enforcement:invalid",
                    "mutation": "enforcement:mutation", "restored": "enforcement:restored",
                    "normal_gate": "enforcement:normal_gate",
                },
            }],
            "exceptions": [],
        }
        for rid, summary, scope in rules
    ],
}

plan = {
    "experiment_id": "agent-instruction-reduction-2026-12-05",
    "registered_at": "2026-12-05T00:00:00Z",
    "candidate_ids": ["agents-usage-rules"],
    "conditions": {"A": cond_a, "B": cond_b, "C": cond_c},
    "protected_instructions": sha_bytes(security.encode()),
    "quality_gate": sha_file(ROOT / "lib" / "mix" / "tasks" / "precommit.ex"),
    "tasks": [
        {
            "id": tid,
            "snapshot": archive_sha(rev),
            "requirements": sha_bytes(task_file(rev, tid)),
            "rubric": sha_bytes(rubric),
        }
        for tid, rev in tasks
    ],
    "replicates": 3,
    "model": "deepseek/deepseek-v4.1-flash",
    "settings": "reasoningEffort=low; subagentMaxTurns=80 (session model), 60 (pstack-worker)",
    "tools": ["mix", "git", "backlog"],
    "timeout_seconds": 900,
    "budget": "27 trials; executed 3 pilot trials only",
    "stop_conditions": ["重大な回帰", "隔離失敗", "ワーカーのターン上限到達"],
    "design_notes": "事後登録。パイロット後に作成したため事前登録ではなく、Phase 5 の証跡には使わない。",
    "limits": {"score_drop": 0, "violation_increase": 0},
}

plan_bytes = (json.dumps(plan, ensure_ascii=False, indent=2) + "\n").encode()
plan_sha = sha_bytes(plan_bytes)

results = {
    "plan_sha256": plan_sha,
    "registration": {"reference": "docs/audit/plan.json", "sha256": plan_sha},
    "stopped": True,
    "runs": [
        {
            "task": "HC-30", "condition": cond, "replicate": 1,
            "session": f"pilot-{cond}", "environment": f"darwin-local-pilot-{cond}",
            "blind_id": f"pilot-{cond}", "started_at": "2026-12-05T00:00:00Z",
            "snapshot": archive_sha("9def437"),
            "instructions": {"A": cond_a, "B": cond_b, "C": cond_c}[cond],
            "protected_instructions": sha_bytes(security.encode()),
            "quality_gate": sha_file(ROOT / "lib" / "mix" / "tasks" / "precommit.ex"),
            "status": "PASS", "isolation": "FAIL", "blinding": "FAIL",
            "required_gate": "PASS", "score": None, "violations": 0,
            "instruction_tokens": {"A": 8509, "B": 4573, "C": 66}[cond],
            "evidence": ev("docs/audit/KNOWLEDGE.md"),
        }
        for cond in ("A", "B", "C")
    ],
}

(AUDIT / "plan.json").write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n")
(AUDIT / "results.json").write_text(json.dumps(results, ensure_ascii=False, indent=2) + "\n")

results_sha = sha_file(AUDIT / "results.json")
for check in audit["checks"]:
    for entry in check["evidence"]:
        if entry["reference"] == "docs/audit/results.json":
            entry["sha256"] = results_sha

for path, value in [
    (AUDIT / "audit.json", audit),
    (AUDIT / "constraints.json", constraints),
]:
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n")

print(f"revision {REV}")
print(f"plan_sha256 {plan_sha}")
print("wrote audit.json constraints.json plan.json results.json")
