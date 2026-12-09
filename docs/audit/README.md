# エージェント指示の監査記録

対象リビジョン: `9b8bdcc` と、その後の未コミット修正（`revision` は audit.json に記録）
作成日: 2026-12-05

このディレクトリは instruction-audit の記録物です。

## 状態（実測）

| 工程 | ゲート | 状態 | 根拠 |
| --- | --- | --- | --- |
| 0 棚卸し・ベースライン | scope / inventory / baseline | PASS | `evidence/inventory.json`, `evidence/measure.json`, `evidence/precommit.log` |
| 1 不整合の解消 | consistency | PASS | `evidence/phase1-consistency.txt` |
| 2 既存違反の解消 | readiness | PASS | `evidence/phase2-readiness.txt` |
| 3 検査の実装と有効化 | enforcement | PASS | `evidence/mutation/`（12/12） |
| 4 指示の削減と集約 | consolidation | PASS | `evidence/phase4-consolidation.txt` |
| 5 比較実験 | evaluation | NOT_APPLICABLE | 強制手段のない記述の削除を行わないため対象外。`evidence/aggregate.json` は事後登録として ERROR |
| 6 最終検証 | final_quality / review | PASS | `evidence/precommit.log`, `evidence/review-resolution.md` |
| 7 知識保存 | knowledge | PASS | `KNOWLEDGE.md` |

`gate-phase0.json` から `gate-phase7.json` が各工程の判定、`aggregate.json` が比較実験の集計です。

## 再現手順

```sh
python3 docs/audit/run_mutation.py
python3 docs/audit/build_records.py

cd ~/.commandcode/skills/instruction-audit
python3 scripts/audit.py validate inventory docs/audit/inventory.json   # 任意
python3 scripts/audit.py gate docs/audit/audit.json docs/audit/constraints.json --phase 4
python3 scripts/audit.py aggregate docs/audit/plan.json docs/audit/results.json
```

## 検証の内容

- 変異テスト（Phase 3）: AC001–AC012 の各ルールについて、その違反だけを含む最小 fixture を
  実チェッカーに通すと exit 1 と該当 ID が出る。同じ fixture を「そのルールだけ無効化した
  チェッカー」に通すと exit 0 になる。実チェッカーは変更しない（sha256 を各ログに記録）。
- 通常ゲート: `mix precommit`（512 passed / 13 properties / 499 tests）。
- クリーンチェックアウト: `git archive HEAD` したコピーで `agent conventions: ok`。

## 比較実験について

`agents-usage-rules` の削除は撤回し、削減対象を静的検査で強制済みの AC001–AC012 に限定した。
そのため比較実験は不要（`NOT_APPLICABLE`）で、パイロット記録は参考として残している。
`aggregate` は「Trial predates registration」で ERROR になるが、これは事後登録を正しく検出した結果であり、
事前登録の証跡としては使わない。

## 残る限界

- 検査は既知の回避可能な書き方を持つ（`priv/ci/check_agent_conventions.exs` のヘッダに列挙）。
- CI のリモート実行と branch protection は未設定・未確認。
- 第三者レビューを継続運用する仕組みは未導入。
