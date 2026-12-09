# Phase 6 レビュー指摘の解消結果

日付: 2026-12-05
元の指摘: `review-B.md`（14 件）と敵対的レビュー（26 件）
状態: 重大指摘は解消。既知の限界は検査ヘッダに明記。

## 解消したもの

| 指摘 | 対応 | 証跡 |
| --- | --- | --- |
| 高1 `.ex` の `~H` 本文が検査対象外 | 字句スキャナが `~H` 本文を HEEx として残す | `edge/lib/inline.ex:4,5,6` を検出 |
| 高2 `#` 以降を捨てて検出漏れ | `.heex` は HEEx コメントのみ除去、`.ex` は 1 パスのスキャナ | `edge/lib/embedded.html.heex:2`（`#1 ticket` 行）を検出 |
| 高3 削除規約の追跡が閉じない | usage-rules ブロックを復元。削除は検査付き AC001–AC012 に限定 | `AGENTS.md` 22,346B |
| 中4 コメント内の `"` で対応が崩れる | スキャナでコメントを先に処理 | `review_cases.py` の `plain.ex` |
| 中5 シジル内容の誤検出 | `~H` 以外は空白化 | `plain.ex:6` を非検出 |
| 中6 複数行 `<script src>` の誤検出 | タグ全体を見る | `edge` の複数行 `src` は非検出 |
| 中7 `phx-update` の変形 | 引用符・空白・補間を許容 | `embedded.html.heex:3,4,5` |
| 中8 AC011 が追跡・非 `.md`・groups を見ない | git 追跡を確認、括弧深度で抽出、非 `.md` も対象 | `edge/mix.exs`、リポジトリの未追跡 ADR を検出 |
| 中9 テストが例外を検証しない | `edge` fixture と追加テスト | 5 tests passed |
| 中10 Credo の無効化が対症療法 | credo 1.7.19 へ更新し `SpaceAroundOperators` を復活 | `mix credo --strict` / `-C test` いずれも exit 0 |
| 低11 `mix docs` の参照切れ | extras に `AGENT_WORKFLOW.md` と ADR を追加 | — |
| 低13 precommit の相対パス | `File.cwd!()` で絶対化 | — |
| CRITICAL AC011 クラッシュ | `extract_paths` の型と深度を修正 | `crash-mask` ケース |

## 残る限界（検査ヘッダに記載）

- 文字列内の禁止語はデータとして扱う。文字列で組み立てた呼び出しは検出しない。
- `apply(Process, :sleep, [...])`、`Process` と `.sleep` の行分割は検出しない。
- `alias Enum, as: E`、`:lists.foreach/2` は検出しない。
- `~H` 以外のシジル内容は検査しない。
- AC003 の免除は `helpdesk_commander_web/components/layouts.ex` のみ。
- extras は静止リテラルのみ。

## 誤検出として受け入れたもの

- `MyApp.HTTPoison.Fake` のような、禁止クライアント名を持つモジュール定義は AC002 で報告される。

## 検証

- `python3 docs/audit/review_cases.py` → 13/13 期待どおり
- `python3 docs/audit/run_mutation.py` → 12/12
- `mix test test/ci/agent_conventions_test.exs` → 5 passed
- `mix precommit` → 513 passed（13 properties, 500 tests）
- クリーンチェックアウトの規約検査 → ok
