---
id: HC-44
title: Local-first Trunk-Based Development の段階導入
status: To Do
assignee: []
created_date: '2026-12-07T15:41:15Z'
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
- [ ] #1 ADR に対象・trunk・到達段階・未確認事項が記録されている
- [ ] #2 PR #18 を main に統合し、ローカル検証入口が mix verify に一本化されている
- [ ] #3 PR #19 を分割して main に統合し、長命ブランチが残っていない
- [ ] #4 タスク毎 worktree と短命ブランチの規約が正本に反映されている
- [ ] #5 統合制御のローカル入口が、失敗・未実行・基点ずれで停止することを実測している
- [ ] #6 リスク別レビューと形式検証の適用条件が規約に反映されている
- [ ] #7 証跡の保存先・管理者・失効条件が規約に記録されている
- [ ] #8 未到達の段階（無保護・deploy なし・第三者レビュー）が明記されている
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 テストが通る
- [ ] #2 ドキュメントを更新する
- [ ] #3 既存機能の回帰がない
<!-- DOD:END -->
