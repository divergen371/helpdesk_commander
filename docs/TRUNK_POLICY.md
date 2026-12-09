# Trunk 運用規約

状態: 提案（人間の承認待ち）。正本はこのファイル。ADR は
[0001-local-first-trunk-based-development.md](../adr/0001-local-first-trunk-based-development.md)。

- 対象範囲・trunk・到達段階: このリポジトリ全体、trunk は `main`。到達段階は 1〜3（4〜5 は部分、6 は対象外）
- 正本の管理者・承認者: リポジトリ所有者。変更は PR とレビューで行う。GitHub 設定・push・deploy は操作ごとに明示承認
- 常時維持する性質: `main` は `mix verify` が成功した候補のみを受け入れる。候補は最新の `origin/main` の子孫である
- タスク開始と worktree の所有・分離: 1 タスク 1 worktree。作業ディレクトリは
  `../helpdesk_commander-worktrees/<task>` に置き、リポジトリ内部や `/tmp` には作らない。
  ブランチは短命（目安 2 日・10 コミット）に保ち、長命ブランチを常態にしない
- 検証入口と承認済みポリシー: `mix verify`（`mix quality` + `mix deps.audit` + `priv/ci/check_audit.exs`）。
  規約検査は `priv/ci/check_agent_conventions.exs`。バージョンは `mix.lock` と `.tool-versions` で固定
- 独立レビューと形式検証: 添付の検疫ライフサイクル、認証、CI・規約チェッカー、`mix.exs` の依存変更は
  独立レビューを必須とする。状態遷移を変える変更は TLA+ モデル検査（`spec/attachment_lifecycle.tla`）を回す
- 統合入口: `priv/ci/check_integration.exs` が「基点が進んでいないか」「未コミット変更がないか」
  「`VERIFY_CMD` が成功したか」を確認し、失敗・未実行・基点ずれで exit 1 にする
- 証跡: 実行コマンドと終了コードを `EVIDENCE_PATH` に JSON で残す。保存先は CI artifact と
  `docs/audit/evidence/`。管理者はリポジトリ所有者。`protect-main` は必須チェックを強制するが、
  証跡の差し替えや基準変更を独立に検知する仕組みではないため、この証跡は自己申告として扱う
- CI・PR・公開・デプロイ: 既存の `.github/workflows/ci.yml` を維持する。`protect-main` ルールセットが
  有効で、PR と `pullfrog` / `pullfrog-approval` / `Quality gate summary` を必須にする。
  merge queue・CODEOWNERS・deploy ジョブは無い。保護設定の変更は明示承認を要する
- 停止・復旧・期限付き例外: 統合制御が止めたら、基点を取り直すか検証を通してから再実行する。
  規約を撤回するときは、このファイルと ADR を同じコミットで戻す

## 条項と強制手段

| 条項 | 強制手段 | 強制範囲 | 残る回避経路 | 動作確認の証跡 |
| --- | --- | --- | --- | --- |
| 候補は最新の `origin/main` の子孫 | `priv/ci/check_integration.exs` | ローカルで実行した主体 | ローカル入口の実行を省略できる（リモートは `protect-main` が PR を要求） | `test/ci/integration_check_test.exs` |
| 検証が成功した候補のみ統合 | `mix verify` と `check_integration.exs` | 同上 | 同上、CI 未設定 | 同上 |
| 規約違反を検出する | `priv/ci/check_agent_conventions.exs` | `mix precommit` と夜間 CI | 既知の回避可能な書き方（検査ヘッダ） | `docs/audit/evidence/mutation/` |
| 添付検疫の状態遷移を壊さない | TLA+ と再スキャン実体テスト | 該当変更 | モデルを回さない判断 | `spec/attachment_lifecycle.tla` |
| 1 タスク 1 worktree | 規約のみ | 人間とエージェントの判断 | 手順の省略 | なし（自己申告） |
