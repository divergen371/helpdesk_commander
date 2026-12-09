# Phase 6 独立レビュー（pstack-explorer）結果

日付: 2026-12-05
対象差分: `17fc250..9b8bdcc`
判定: **ISSUES（14 件 / 高 3・中 8・低 3）**

## 高

1. `~H` ヒアドキュメント全体を除去するため、`.ex` 埋め込みテンプレートの
   AC003/AC004/AC005/AC006/AC008/AC009 が検出されない。
   再現: `~H"""` 内に 5 違反 + `~H` 外に `HTTPoison.get` → AC002 のみ検出。
   原因は `check_agent_conventions.exs:228-229` のヒアドキュメント除去。
2. `strip_hash_comments/1` が `#` 以降を無条件に捨てるため、HEEx の `#1` や
   `~S(a#b)` を含む行で違反を逃す。再現は `#1 ticket` 行の `Layouts.flash_group` が exit 0。
3. 削除した規約の追跡が対応表で閉じていない。`AGENTS.md:78` の「検査が実装されるまで削除しない」
   に反し、`Process.alive?/1`、`mylist[i]`、`else if`、`phx-update="ignore"`、`start_supervised!` など
   検査の無い規約を削除。`docs/audit/` も未追跡。Security 行（String.to_atom）は
   `Credo.Check.Warning.UnsafeToAtom` へ未対応付け。

## 中

4. コメント除去より文字列除去を先に行うため、コメント内の `"` が対応をずらし実コードを消す。
   再現: コメント行の `"` + 次行の `HTTPoison.get("u")` で exit 0。
5. シジル内容をコードとして照合し誤検出（`~s(HTTPoison は禁止)` → AC002）。
   `AGENTS.md` の例外列と説明文が一致していない。
6. AC004 が複数行の `<script src=...>` を誤検出。属性が折り返されると ` src=` を見失う。
7. AC006 が `phx-update='append'`、`phx-update = "prepend"`、`phx-update={"append"}` を逃す。
8. AC011 が `File.exists?` のみで git 追跡を見ない。非 `.md` を対象外。`groups_for_extras` に誤反応。
   `mix docs --warnings-as-errors` を CI に置くのが安い。
9. 検査側テストが例外を検証していない（CSS コメント、layouts.ex、colocated hook、非 `.md` extras、
   `~H` 埋め込み違反）。行番号検証なし。`found:` の表示が実ソースと異なる場合がある。
10. `.credo.exs` の SpaceAroundOperators 無効化は対症療法。根因は credo lock 1.7.15。
    1.7.19 では sigil 起因のクラッシュが再現しない。`default` 設定も `lib/` に同型 sigil が
    増えれば落ちる。

## 低

11. `mix docs` が `AGENTS.md` の `docs/AGENT_WORKFLOW.md` 参照で warning。extras 未登録。
12. glob の範囲外: `config/*.exs` と `assets/vendor/` を見ない。`test/**` のみの規約がある。
13. precommit のサブプロセス起動が相対パス依存（未実行・推測）。
14. fixture を `priv/` に置いており release の priv に含まれる。

## 実測で通っていたもの

- `elixir priv/ci/check_agent_conventions.exs` → ok / exit 0
- violations fixture → exit 1、clean / comments → ok
- `mix credo --strict` と `mix credo -C test --strict` → no issues
- `mix docs` → exit 0（警告 1 件）
- `mix.exs` extras 27 項目はすべて存在し追跡済み。削除した 2 件は `.gitignore` 対象で判断は正しい。

## 未完了

- `mix test test/ci/agent_conventions_test.exs` は DB 前提のため未実行。
- `mix precommit` 全体は未実行（`mix format` が編集を伴うため回避）。
- credo 修正版の bisect は未実施。

## 監査への影響

- `review` は FAIL のまま（重大指摘が未解消）。
- 高 1〜3 は Phase 3 と Phase 4 の保証範囲に影響するため、解消まで監査は完了できない。
