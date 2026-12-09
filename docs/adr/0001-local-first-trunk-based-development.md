# Local-first Trunk-Based Development の段階導入

- 日付・決定者・状態: 2026-12-05 / CommandCode エージェント（提案）/ **提案（人間の承認待ち）**
- 対象と現行の検証・統合経路:
  - 対象: `divergen371/helpdesk_commander` 全体。trunk は `main`
  - 現行 CI: `.github/workflows/ci.yml`（coverage, precommit, dialyzer, assets, audit,
    mutation, detection-corpus, summary）、`quality-nightly.yml`、`security-audit.yml`、
    `pullfrog.yml`（手動実行のみ）
  - ローカル入口: `mix verify`（`quality` + `sobelow` + `npm audit` + `deps.audit` + `check_audit`）
  - リモート: default branch `main`。`protect-main` ルールセットが有効で、
    `pullfrog` / `pullfrog-approval` / `Quality gate summary` を必須にする。
    merge queue と CODEOWNERS はなく、deploy ジョブもない
  - 統合状況: PR #18（verify / up_to_date）と PR #19（添付修正）は main に統合済み。
    監査（PR #21）と Trunk 運用は分割して統合中。`prototype/ticket-detail-liveview` は未使用

## 決定と理由

段階導入とし、今回は **段階 1〜3 を到達目標**、段階 4〜5 を部分、段階 6 は対象外とする。
既存 CI と PR 運用があるため「新規導入」ではなく「移行」として並走させる。

1. **段階 1（最小検証）**: PR #18 を main に統合し、`mix verify` を唯一のローカル検証入口にした。
   PR #18 の `verify` は `preferred_envs` を欠き dev で test を起動していたため、統合時に補った。
2. **段階 2（作業分離）**: タスクごとに `../helpdesk_commander-worktrees/<task>` を使い、
   ブランチは短命化する（目安 2 日 / 10 コミット）。長命の `fix/` ブランチを常態にしない。
3. **段階 3（統合制御）**: 統合前に「基点が `origin/main` の最新か」「候補 SHA は何か」
   「`mix verify` が成功したか」を確認するローカル入口を用意し、失敗・未実行・基点ずれで止める。
4. **段階 4（レビューと形式検証）**: 添付検疫・認証・CI/規約チェッカーを触る変更は独立レビュー必須。
   形式検証は既存の TLA+（添付ライフサイクル）に限定する。
5. **段階 5（証跡と権限）**: 証跡は CI artifact と `docs/audit/` に置く。`protect-main` は
   Pullfrog の承認を必須にするが、証跡の差し替えを独立に検知する仕組みではないため、
   `docs/audit/` の記録は自己申告として扱う。
6. **段階 6（公開と独立検証）**: 保護ルールセットと Pullfrog 承認は利用できる。deploy と
   独立した証跡保管は無いため、公開は push の承認に留める。

## 採用しなかった案と理由

- 直ちに branch protection と必須チェックを設定する: GitHub 設定変更は明示承認が必要で、
  ローカル検証の実測が先。今回は段取りのみ。
- Git フック主体で統合を止める: 同一ユーザーが無効化でき、補助にしかならない。
- 新規リポジトリ/新 trunk で始める: 既存 CI・PR・履歴があり、移行の方が安全。

## 並走結果と維持する CI 項目

- 並走は未実施。移行対象のローカル検証を既存 CI と同じ候補で照合するまで、**全 CI ジョブを維持**する。
- 未確認: CI のリモート実行、必須チェック、deploy、独立レビュー。
- `mix verify` の中身は PR #18 の実装を正本とし、CI の検証項目と差異が出たら CI を残す。

## 適用・復旧条件と承認

- 適用は段階ごと。各段階の到達は設定・差分・実行記録で説明できることを条件とする。
- 復旧: 追加した規約と入口を削除または無効化し、既存の `mix precommit` と PR 運用に戻す。
- 以下の操作は**個別の明示承認**を要する: GitHub の branch protection / required checks 変更、
  push、deploy、`prototype/` ブランチの削除。

## 未決事項

1. 必須チェックを precommit / coverage / dialyzer / summary のどれにするか
2. マージ方式を squash のみに絞るか
3. `mix verify` を正本の入口にするか
4. ブランチ寿命を強制するか目安に留めるか
5. PR #19 の分割単位（監査記録 / 規約チェッカー / テーマ移行 / extras 修正）
6. レビュー担当（人間 / 別ベンダーエージェント / Pullfrog 手動）
7. 証跡の保存先と管理者（`docs/audit/` を正本にするか）
8. `prototype/ticket-detail-liveview` の扱い（削除 / アーカイブ）
