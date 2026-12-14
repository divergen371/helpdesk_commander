---
id: HC-44
title: Local-first Trunk-Based Development の段階導入
status: Done
assignee:
  - '@commandcode'
created_date: '2026-12-07T15:41:15Z'
updated_date: '2026-12-14T14:16:59Z'
labels:
  - quality
  - ops
milestone: m-1
dependencies: []
references:
  - docs/adr/0001-local-first-trunk-based-development.md
  - docs/audit/README.md
priority: medium
ordinal: 51000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
既存 CI と PR 運用を維持したまま、ローカル検証を正本にして trunk(main) へ小さく統合する運用へ移行する。対象・経路・到達段階・未決事項は docs/adr/0001-local-first-trunk-based-development.md を正本とする。今回は段階 1〜3 を到達目標とし、段階 6（公開・独立検証）は対象外。
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 ADR に対象・trunk・到達段階・未確認事項が記録されている
- [x] #2 PR #18 を main に統合し、ローカル検証入口が mix verify に一本化されている
- [x] #3 PR #19 を分割して main に統合し、長命ブランチが残っていない
- [x] #4 タスク毎 worktree と短命ブランチの規約が正本に反映されている
- [x] #5 統合制御のローカル入口が、失敗・未実行・基点ずれで停止することを実測している
- [x] #6 リスク別レビューと形式検証の適用条件が規約に反映されている
- [x] #7 証跡の保存先・管理者・失効条件が規約に記録されている
- [x] #8 未到達の段階（無保護・deploy なし・第三者レビュー）が明記されている
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 テストが通る
- [x] #2 ドキュメントを更新する
- [ ] #3 既存機能の回帰がない
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. ADR を正本として docs/TRUNK_POLICY.md を作る（段階 1-3、未到達は明記）。
2. 統合制御 priv/ci/check_integration.exs を作り、基点ずれ・dirty・検証失敗・未実行で停止することを実測してテストに固定する。
3. AGENTS.md に Trunk 運用の遵守事項と正本参照、対応表に統合制御の行を追加。
4. Hub: PR #18 の mix verify を取り込み、PR #19 を分割して main へ。GitHub 設定と push は明示承認を要する。
5. mix precommit と check_integration で検証。
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
段階 3 の入口を実装。check_integration.exs は BASE_REF(既定 origin/main)/VERIFY_CMD(既定 mix verify)/STRICT_DIRTY を環境変数で受け、PASS/FAIL/ERROR を JSON で出力。実測: base_ahead(1 commit 先行で FAIL) / dirty_tree(FAIL) / verify_failed(false と存在しないタスクで FAIL) / PASS。テスト test/ci/integration_check_test.exs 5 passed。なお PR #18 の mix verify は quality + deps.audit + check_audit の alias で、未統合のため check_integration の既定 VERIFY_CMD は現状 mix verify が無い環境では失敗する。これは意図した停止（未実行を成功扱いしない）。

【統合完了】PR #20（依存勧告）、#18（mix verify / up_to_date / docs テスト）、#19（添付修正を添付スライスに絞って force-push）、#22（phoenix_live_view 勧告）、#21（監査記録・規約検査）を main に squash 統合。PR #18 は preferred_envs と up_to_date の PR head 比較、mix verify の sobelow/npm audit 追加を経て通過。PR #19 は 19 コミットから添付 5 コミットへ絞り、demote の冪等化、TLA+ の失敗遷移、tla2tools の .mise.toml 移行を追加。本 PR で Trunk 運用（TRUNK_POLICY / check_integration）を統合する。
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Local-first TBD の段階 1-3 を導入した。mix verify を検証入口に一本化（sobelow / npm audit 含む）、PR #18/#19/#20/#21/#22/#23 を分割・統合し長命ブランチを解消、Trail 規約（docs/TRUNK_POLICY.md）とローカル統合制御（priv/ci/check_integration.exs）を追加した。実測: 全 PR が CI と Pullfrog 承認を通過、main の mix precommit 525 passed、監査ゲート phase 0-7 PASS。残件: prototype/ticket-detail-liveview の扱い、ローカル dialyzer PLT の再生成、段階 4-6 の未到達（証跡の独立保護、deploy、第三者レビューの常設化）。
<!-- SECTION:FINAL_SUMMARY:END -->
