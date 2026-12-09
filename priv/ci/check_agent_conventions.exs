# エージェント向け規約の静的検査
#
#   mix run --no-start priv/ci/check_agent_conventions.exs
#   elixir priv/ci/check_agent_conventions.exs
#
# 違反があれば exit 1、なければ exit 0。`CONVENTIONS_ROOT` で検査対象のルートを
# 差し替えられる（テスト用 fixture の検査に使う）。
#
# 字句処理:
#   - .ex/.exs: 文字列・チャーリスト・ヒアドキュメント・コメント・シジル内容を空白化する。
#     文字列の `#{...}` はコードとして中身を再帰的に検査する。`~H` の本文は HEEx として扱う。
#   - .heex: タグ全体（名前と属性）と `{...}` 式だけを可視にし、タグ間の本文テキストは空白化する。
#   - .css: /* ... */ を空白化する。
# 置換はバイト数を保つので、行番号と桁位置は元のソースと一致する。
#
# 既知の限界（回避可能な書き方）:
#   - 文字列内の禁止語はデータとして扱う。文字列で組み立てたモジュール呼び出しは検出しない。
#   - `apply(Process, :sleep, [...])` や、`Process` と `.sleep` を行で分割した呼び出しは検出しない。
#   - `alias Enum, as: E` による別名、`:lists.foreach/2` などの同等関数は検出しない。
#   - シジル内の内容は `~H` 以外は検査しない。
#   - AC003 の免除はパス末尾が `helpdesk_commander_web/components/layouts.ex` のものだけ。
#   - extras は静止した `extras: [...]` リテラルのみ。関数呼び出しやモジュール属性は検査しない。
# これらは規約の完全な強制ではなく、典型的な書き方の検出器である。

defmodule AgentConventions do
  @moduledoc false

  def run do
    root = System.get_env("CONVENTIONS_ROOT") || File.cwd!()
    rules = rules()

    violations =
      Enum.flat_map(rules, fn rule ->
        rule.check.(root)
        |> Enum.map(&Map.put(&1, :rule, rule))
      end)

    if violations == [] do
      IO.puts("agent conventions: ok (#{length(rules)} rules)")
      System.halt(0)
    else
      Enum.each(violations, &report/1)
      IO.puts("agent conventions: #{length(violations)} violation(s)")
      System.halt(1)
    end
  end

  defp rules do
    [
      %{
        id: "AC001",
        title: "@apply is not allowed in raw CSS",
        hint: "write the CSS properties directly instead of @apply",
        check: &check_css_apply/1
      },
      %{
        id: "AC002",
        title: "use Req for HTTP requests",
        hint: "replace HTTPoison / Tesla / :httpc with Req",
        check: &check_http_clients/1
      },
      %{
        id: "AC003",
        title: "flash_group must be called only inside layouts.ex",
        hint: "render <.flash_group> from HelpdeskCommanderWeb.Layouts and let <Layouts.app> include it",
        check: &check_flash_group/1
      },
      %{
        id: "AC004",
        title: "inline <script> tags are not allowed",
        hint: "move the code to an esbuild entry point and load it from the layout",
        check: &check_inline_script/1
      },
      %{
        id: "AC005",
        title: "live_redirect / live_patch are deprecated",
        hint: "use <.link navigate=...> / <.link patch=...> or push_navigate / push_patch",
        check: &check_live_navigation/1
      },
      %{
        id: "AC006",
        title: "phx-update append/prepend is deprecated",
        hint: "use phx-update=\"stream\"",
        check: &check_phx_update/1
      },
      %{
        id: "AC007",
        title: "~E templates are not allowed",
        hint: "use ~H or .html.heex files",
        check: &check_e_sigil/1
      },
      %{
        id: "AC008",
        title: "Phoenix.HTML.form_for is outdated",
        hint: "use Phoenix.Component.form/1 and inputs_for/1",
        check: &check_form_for/1
      },
      %{
        id: "AC009",
        title: "Heroicons modules are not allowed",
        hint: "use the <.icon name=\"hero-...\"> component",
        check: &check_heroicons_module/1
      },
      %{
        id: "AC010",
        title: "Enum.each is not allowed in templates",
        hint: "use <%= for item <- @collection do %>",
        check: &check_enum_each_in_templates/1
      },
      %{
        id: "AC011",
        title: "mix.exs extras must exist and be tracked",
        hint: "remove the entry or add and commit the file",
        check: &check_extras/1
      },
      %{
        id: "AC012",
        title: "Process.sleep is not allowed in tests",
        hint: "use Process.monitor/1 + assert_receive or :sys.get_state/1",
        check: &check_process_sleep/1
      }
    ]
  end

  ## Rules

  defp check_css_apply(root), do: scan(root, "assets/css/**/*.css", ~r/@apply\b/i)

  defp check_http_clients(root),
    do: scan(root, "lib/**/*.{ex,exs}", ~r/\bHTTPoison\b|\bTesla\b|:httpc\b/)

  defp check_flash_group(root) do
    scan(root, "lib/**/*.{ex,heex}", ~r/\bflash_group\b/)
    |> Enum.reject(&String.ends_with?(&1.file, "helpdesk_commander_web/components/layouts.ex"))
  end

  defp check_inline_script(root) do
    root
    |> files("lib/**/*.{ex,heex}")
    |> Enum.flat_map(fn file ->
      {_orig, san_lines} = lines(file)
      san = Enum.join(san_lines, "\n")

      Regex.scan(~r/<script\b/i, san, return: :index)
      |> Enum.flat_map(fn [{start, _}] ->
        tail = binary_part(san, start, byte_size(san) - start)
        tag = tail |> String.split(">", parts: 2) |> hd()

        if Regex.match?(~r/(?<![-\w])src\s*=/i, tag) or String.contains?(tag, "ColocatedHook") do
          []
        else
          [violation(file, line_at(san, start), String.trim(tag))]
        end
      end)
    end)
  end

  defp check_live_navigation(root),
    do: scan(root, "lib/**/*.{ex,heex}", ~r/\blive_redirect\b|\blive_patch\b/)

  defp check_phx_update(root) do
    scan(
      root,
      "lib/**/*.{ex,heex}",
      ~r/(?<![\w-])phx-update\s*=\s*[\{"']*\s*(?:append|prepend)\b/
    )
  end

  defp check_e_sigil(root),
    do: scan(root, "lib/**/*.{ex,heex}", ~r/~[Ee][\(\{\[<"']/)

  defp check_form_for(root), do: scan(root, "lib/**/*.{ex,heex}", ~r/\bform_for\s*\(/)

  defp check_heroicons_module(root), do: scan(root, "lib/**/*.{ex,heex}", ~r/\bHeroicons\./)

  defp check_enum_each_in_templates(root),
    do: scan_template(root, "lib/**/*.{ex,heex}", ~r/\bEnum\.each\b/)

  defp check_process_sleep(root), do: scan(root, "test/**/*.{ex,exs}", ~r/\bProcess\.sleep\b/)

  defp check_extras(root) do
    path = Path.join(root, "mix.exs")

    with true <- File.exists?(path),
         content = File.read!(path),
         {:ok, block} <- extras_block(content) do
      block
      |> extract_paths([], 1)
      |> Enum.reject(&present_and_tracked?(root, &1))
      |> Enum.map(&violation(path, 0, "missing or untracked extras file: #{&1}"))
    else
      _ -> []
    end
  end

  # Only the first-level string literals are file paths. `groups_for_extras`
  # and other keyword values sit inside a nested list and are skipped.
  defp extract_paths(block, acc, depth0) do
    case String.split(block, "\n", parts: 2) do
      [line, rest] ->
        depth = depth0 + bracket_delta(line)

        found =
          case Regex.scan(~r/"([^"]+)"/, line) do
            [[_, path] | _] when depth > 0 -> [path]
            _ -> []
          end

        extract_paths(rest, acc ++ found, depth)

      [line] ->
        depth = depth0 + bracket_delta(line)

        acc ++
          case Regex.scan(~r/"([^"]+)"/, line) do
            [[_, path] | _] when depth > 0 -> [path]
            _ -> []
          end
    end
  end

  defp bracket_delta(line) do
    opens = line |> String.graphemes() |> Enum.count(&(&1 == "["))
    closes = line |> String.graphemes() |> Enum.count(&(&1 == "]"))
    opens - closes
  end

  # `groups_for_extras` の部分一致を避け、`extras:` の括弧を深さで閉じる。
  defp extras_block(content) do
    case Regex.run(~r/(?<!for_)\bextras:\s*\[/, content, return: :index) do
      [{start, length}] ->
        opening = start + length
        inner = binary_part(content, opening, byte_size(content) - opening)

        case take_balanced(inner, 1, "") do
          {taken, _rest} -> {:ok, taken}
        end

      nil ->
        :error
    end
  end

  defp take_balanced(<<>>, _depth, acc), do: {:unterminated, acc}

  defp take_balanced(<<"[", rest::binary>>, depth, acc),
    do: take_balanced(rest, depth + 1, acc <> "[")

  defp take_balanced(<<"{", rest::binary>>, depth, acc),
    do: take_balanced(rest, depth + 1, acc <> "{")

  defp take_balanced(<<"]", rest::binary>>, 1, acc), do: {acc, rest}
  defp take_balanced(<<"}", rest::binary>>, 1, acc), do: {acc, rest}

  defp take_balanced(<<"]", rest::binary>>, depth, acc),
    do: take_balanced(rest, depth - 1, acc <> "]")

  defp take_balanced(<<"}", rest::binary>>, depth, acc),
    do: take_balanced(rest, depth - 1, acc <> "}")

  defp take_balanced(<<c::utf8, rest::binary>>, depth, acc),
    do: take_balanced(rest, depth, acc <> <<c::utf8>>)

  defp present_and_tracked?(root, relative) do
    path = Path.join(root, relative)

    cond do
      not File.exists?(path) ->
        false

      git_root(root) == :none ->
        # fixture trees are not git repositories
        true

      true ->
        case System.cmd("git", ["-C", root, "ls-files", "--error-unmatch", relative], stderr_to_stdout: true) do
          {_, 0} -> true
          _ -> false
        end
    end
  end

  defp git_root(root) do
    case System.cmd("git", ["-C", root, "rev-parse", "--show-toplevel"], stderr_to_stdout: true) do
      {out, 0} -> String.trim(out)
      _ -> :none
    end
  end

  ## Scanning

  defp scan(root, glob, regex) do
    root
    |> files(glob)
    |> Enum.flat_map(fn file ->
      {orig, san} = lines(file)

      Enum.zip(orig, san)
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {{orig_line, san_line}, number} ->
        if Regex.match?(regex, san_line),
          do: [violation(file, number, String.trim(orig_line))],
          else: []
      end)
    end)
  end

  # Only HEEx content is visible: .heex files as-is, `~H` bodies in .ex files.
  defp scan_template(root, glob, regex) do
    root
    |> files(glob)
    |> Enum.flat_map(fn file ->
      source = File.read!(file)
      ext = Path.extname(file)

      san =
        case ext do
          ".heex" -> heex_markup(source)
          _ -> scan_code(source, :template)
        end

      String.split(source, "\n")
      |> Enum.zip(String.split(san, "\n"))
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {{orig_line, san_line}, number} ->
        if Regex.match?(regex, san_line),
          do: [violation(file, number, String.trim(orig_line))],
          else: []
      end)
    end)
  end

  defp files(root, glob), do: Path.wildcard(Path.join(root, glob), match_dot: false)

  defp lines(file) do
    source = File.read!(file)
    sanitized = sanitize(source, Path.extname(file))
    {String.split(source, "\n"), String.split(sanitized, "\n")}
  end

  defp line_at(text, offset) do
    prefix = binary_part(text, 0, offset)
    length(String.split(prefix, "\n"))
  end

  ## Sanitizers

  defp sanitize(source, ".ex"), do: scan_code(source)
  defp sanitize(source, ".exs"), do: scan_code(source)
  defp sanitize(source, ".heex"), do: heex_markup(source)
  defp sanitize(source, ".css"), do: blank(source, ~r{/\*[\s\S]*?\*/})
  defp sanitize(source, _), do: source

  defp scan_heex(source) do
    source
    |> blank(~r/<%!--[\s\S]*?--%>/)
    |> blank(~r/<!--[\s\S]*?-->/)
  end

  # Only tags and `{...}` expressions are code. Text outside them is prose and
  # must not match a rule by accident. Every byte outside code is blanked.
  defp heex_markup(source) do
    source
    |> blank(~r/<%!--[\s\S]*?--%>/)
    |> blank(~r/<!--[\s\S]*?-->/)
    |> markup_scan()
  end

  defp blank(source, regex) do
    Regex.replace(regex, source, fn match -> spaces(match) end)
  end

  # A string body is data except for `#{...}`, which is code.
  defp interp_body(body, mode) do
    ~r/#\{/
    |> Regex.split(body, include_captures: true)
    |> Enum.map(fn
      "#\{" <> rest -> scan_interp(rest, mode)
      other -> spaces(other)
    end)
  end

  defp scan_interp(source, mode) do
    case take_interp(source, 1, "") do
      {inner, <<>>} -> "#\{" <> do_scan(inner, [], mode) <> "}"
      {inner, rest} -> "#\{" <> do_scan(inner, [], mode) <> "}" <> interp_body(rest, mode)
    end
  end

  # Byte-wise so multi-byte characters keep the source length.
  defp spaces(text) do
    for <<byte <- text>>, into: "", do: <<if(byte == ?\n, do: ?\n, else: 32)>>
  end

  ## HEEx markup scanner
  #
  # Code inside HEEx = complete tags (name and attributes) and `{...}`
  # expressions. Prose between tags is blanked so documentation text cannot
  # match a rule by accident.

  defp markup_scan(source), do: markup_scan(source, [])

  defp markup_scan(<<>>, acc), do: IO.iodata_to_binary(acc)

  defp markup_scan(<<"<", rest::binary>>, acc) do
    {tag, rest_after} = take_tag(rest, "<")
    markup_scan(rest_after, [acc, tag])
  end

  defp markup_scan(<<"{", rest::binary>>, acc) do
    case take_balanced(rest, 1, "") do
      {inner, rest_after} ->
        markup_scan(rest_after, [acc, "{", do_scan(inner, [], :heex), "}"])
    end
  end

  defp markup_scan(<<"\n", rest::binary>>, acc), do: markup_scan(rest, [acc, "\n"])

  defp markup_scan(<<c::utf8, rest::binary>>, acc) do
    _ = c
    markup_scan(rest, [acc, " "])
  end

  defp take_tag(<<>>, acc), do: {acc, <<>>}
  defp take_tag(<<">", rest::binary>>, acc), do: {acc <> ">", rest}

  defp take_tag(<<"{", rest::binary>>, acc) do
    case take_balanced(rest, 1, "") do
      {inner, rest_after} -> take_tag(rest_after, acc <> "{" <> inner <> "}")
    end
  end

  defp take_tag(<<c::utf8, rest::binary>>, acc), do: take_tag(rest, acc <> <<c::utf8>>)

  ## Elixir scanner

  defp scan_code(source, mode \\ :code), do: do_scan(source, [], mode)

  defp do_scan(<<>>, acc, _mode), do: IO.iodata_to_binary(acc)

  defp do_scan(<<"#", rest::binary>>, acc, mode) do
    {line, rest} = take_until(rest, "\n")
    do_scan(rest, [acc, " ", spaces(line)], mode)
  end

  defp do_scan(<<"\"\"\"", rest::binary>>, acc, mode) do
    {body, rest} = take_heredoc(rest, "\"\"\"")
    do_scan(rest, [acc, spaces("\"\"\""), interp_body(body, mode), spaces("\"\"\"")], mode)
  end

  defp do_scan(<<"'''", rest::binary>>, acc, mode) do
    {body, rest} = take_heredoc(rest, "'''")
    do_scan(rest, [acc, spaces("'''"), interp_body(body, mode), spaces("'''")], mode)
  end

  defp do_scan(<<"\"", rest::binary>>, acc, mode) do
    {body, rest} = take_quoted(rest, ?")
    do_scan(rest, [acc, " ", interp_body(body, mode), " "], mode)
  end

  defp do_scan(<<"'", rest::binary>>, acc, mode) do
    {body, rest} = take_quoted(rest, ?')
    do_scan(rest, [acc, " ", interp_body(body, mode), " "], mode)
  end

  defp do_scan(<<"~", rest::binary>> = all, acc, mode) do
    case sigil(rest) do
      {:ok, prefix_len, closer, kind, body, rest_after} ->
        tail = spaces(closer)

        {kept, content} =
          if mode == :template do
            template_sigil_parts(binary_part(all, 0, prefix_len), body, kind)
          else
            sigil_parts(binary_part(all, 0, prefix_len), body, kind)
          end

        do_scan(rest_after, [acc, kept, content, tail], mode)

      :error ->
        <<c::utf8, rest2::binary>> = all
        do_scan(rest2, [acc, <<c::utf8>>], mode)
    end
  end

  defp do_scan(<<c::utf8, rest::binary>>, acc, mode) do
    # In template mode, code outside ~H is not template content.
    kept = if mode == :template, do: spaces(<<c::utf8>>), else: <<c::utf8>>
    do_scan(rest, [acc, kept], mode)
  end

  # Returns {ok, prefix_length, closer, sigil_kind, body, rest}
  defp sigil(rest) do
    {letters, after_letters} = take_while(rest, &letter?/1)

    cond do
      String.starts_with?(after_letters, ~s(""")) ->
        <<_::binary-size(3), tail::binary>> = after_letters
        {body, rest_after} = take_heredoc(tail, ~s("""))
        prefix = "~" <> letters <> ~s(""")
        {:ok, byte_size(prefix), ~s("""), letters, body, rest_after}

      after_letters == "" ->
        :error

      true ->
        <<delim::utf8, tail::binary>> = after_letters
        pair = paired(delim)

        cond do
          pair != nil ->
            {body, rest_after} = take_paired(tail, delim, pair, 1, "")
            prefix = "~" <> letters <> <<delim::utf8>>
            {:ok, byte_size(prefix), <<pair::utf8>>, letters, body, rest_after}

          delim in [?", ?', ?/, ?|] ->
            {body, rest_after} = take_quoted(tail, delim)
            prefix = "~" <> letters <> <<delim::utf8>>
            {:ok, byte_size(prefix), <<delim::utf8>>, letters, body, rest_after}

          true ->
            :error
        end
    end
  end

  defp sigil_parts(prefix, body, letters) do
    if String.downcase(letters) == "h" do
      {prefix, scan_heex(body)}
    else
      {prefix, spaces(body)}
    end
  end

  # In template mode only ~H bodies are kept; every other sigil is blanked so
  # `Enum.each` in ordinary code is not mistaken for a template.
  defp template_sigil_parts(prefix, body, letters) do
    if String.downcase(letters) == "h" do
      {prefix, scan_heex(body)}
    else
      {spaces(prefix), spaces(body)}
    end
  end

  defp paired(?(), do: ?)
  defp paired(?[), do: ?]
  defp paired(?{), do: ?}
  defp paired(?<), do: ?>
  defp paired(_), do: nil

  defp take_while(<<c::utf8, rest::binary>>, fun) do
    if fun.(<<c::utf8>>) do
      {rest_taken, rest_after} = take_while(rest, fun)
      {<<c::utf8>> <> rest_taken, rest_after}
    else
      {"", <<c::utf8>> <> rest}
    end
  end

  defp take_while(<<>>, _fun), do: {"", ""}

  defp letter?(c), do: Regex.match?(~r/^[A-Za-z]$/, c)

  defp take_paired(<<>>, _open, _close, _depth, acc), do: {acc, <<>>}

  defp take_paired(<<"\\", c::utf8, rest::binary>>, open, close, depth, acc) do
    take_paired(rest, open, close, depth, acc <> "\\" <> <<c::utf8>>)
  end

  defp take_paired(<<c::utf8, rest::binary>>, open, close, depth, acc) do
    cond do
      c == open ->
        take_paired(rest, open, close, depth + 1, acc <> <<c::utf8>>)

      c == close and depth == 1 ->
        {acc, rest}

      c == close ->
        take_paired(rest, open, close, depth - 1, acc <> <<c::utf8>>)

      true ->
        take_paired(rest, open, close, depth, acc <> <<c::utf8>>)
    end
  end

  defp take_quoted(<<>>, _quote), do: {"", <<>>}

  defp take_quoted(<<"\\", c::utf8, rest::binary>>, quote) do
    {body, rest_after} = take_quoted(rest, quote)
    {"\\" <> <<c::utf8>> <> body, rest_after}
  end

  # `#{...}` is code, so its braces and inner strings must not end the string.
  defp take_quoted(<<"#\\{", rest::binary>>, quote) do
    {inner, rest_after} = take_interp(rest, 1, "")
    {body, rest_final} = take_quoted(rest_after, quote)
    {"#\\{" <> inner <> "}" <> body, rest_final}
  end

  defp take_quoted(<<c::utf8, rest::binary>>, quote) do
    if c == quote do
      {"", rest}
    else
      {body, rest_after} = take_quoted(rest, quote)
      {<<c::utf8>> <> body, rest_after}
    end
  end

  defp take_interp(<<>>, _depth, acc), do: {acc, <<>>}

  defp take_interp(<<"\\", c::utf8, rest::binary>>, depth, acc) do
    take_interp(rest, depth, acc <> "\\" <> <<c::utf8>>)
  end

  defp take_interp(<<"#\\{", rest::binary>>, depth, acc) do
    {inner, rest_after} = take_interp(rest, 1, "")
    take_interp(rest_after, depth, acc <> "#\\{" <> inner <> "}")
  end

  defp take_interp(<<"\"", rest::binary>>, depth, acc) do
    {body, rest_after} = take_quoted(rest, ?")
    take_interp(rest_after, depth, acc <> "\"" <> body <> "\"")
  end

  defp take_interp(<<"'>", rest::binary>>, depth, acc) do
    {body, rest_after} = take_quoted(rest, ?')
    take_interp(rest_after, depth, acc <> "'" <> body <> "'")
  end

  defp take_interp(<<"{", rest::binary>>, depth, acc) do
    take_interp(rest, depth + 1, acc <> "{")
  end

  defp take_interp(<<"}", rest::binary>>, 1, acc), do: {acc, rest}

  defp take_interp(<<"}", rest::binary>>, depth, acc) do
    take_interp(rest, depth - 1, acc <> "}")
  end

  defp take_interp(<<c::utf8, rest::binary>>, depth, acc) do
    take_interp(rest, depth, acc <> <<c::utf8>>)
  end

  defp take_heredoc(<<>>, _close), do: {"", <<>>}

  defp take_heredoc(binary, close) do
    case :binary.match(binary, close) do
      {index, length} ->
        body = binary_part(binary, 0, index)
        rest = binary_part(binary, index + length, byte_size(binary) - index - length)
        {body, rest}

      :nomatch ->
        {binary, <<>>}
    end
  end

  defp take_until(binary, separator) do
    case :binary.match(binary, separator) do
      {index, length} ->
        taken = binary_part(binary, 0, index)
        rest = binary_part(binary, index, byte_size(binary) - index)
        _ = length
        {taken, rest}

      :nomatch ->
        {binary, <<>>}
    end
  end

  ## Output

  defp violation(file, line, text) do
    %{file: file, line: line, text: text}
  end

  defp report(%{rule: rule, file: file, line: line, text: text}) do
    file = Path.relative_to_cwd(file)
    location = if line > 0, do: "#{file}:#{line}", else: file
    IO.puts("[#{rule.id}] #{rule.title}")
    IO.puts("  #{location}")

    if text != "" do
      IO.puts("  found: #{text}")
    end

    IO.puts("  fix: #{rule.hint}")
  end
end

AgentConventions.run()
