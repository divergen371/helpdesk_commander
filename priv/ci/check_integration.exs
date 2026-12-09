# ローカル統合制御（HC-44 段階 3）
#
#   elixir priv/ci/check_integration.exs
#
# 統合前の候補が「最新の base の子孫か」「検証が通ったか」を確認し、
# 失敗・未実行・基点ずれでは exit 1 で止める。証跡は JSON で標準出力に出す。
#
# 環境変数:
#   BASE_REF      比較する基点（既定 origin/main）
#   VERIFY_CMD    検証コマンド（既定 "mix verify"。無ければ mix precommit を使う運用）
#   STRICT_DIRTY  1 なら未コミット変更を失敗にする（既定 1）
#   EVIDENCE_PATH 証跡 JSON を書き出すパス（省略時は標準出力のみ）
#
# 終了コード: 0=PASS, 1=FAIL, 2=ERROR

defmodule IntegrationCheck do
  @moduledoc false

  def run do
    base = System.get_env("BASE_REF", "origin/main")
    verify_cmd = System.get_env("VERIFY_CMD", "mix verify")
    strict_dirty? = System.get_env("STRICT_DIRTY", "1") == "1"
    evidence_path = System.get_env("EVIDENCE_PATH")

    result =
      with {:ok, base_sha} <- git(["rev-parse", "--verify", "#{base}^{commit}"]),
           {:ok, head} <- git(["rev-parse", "HEAD"]),
           {:ok, tree} <- git(["rev-parse", "HEAD^{tree}"]),
           {:ok, behind} <- git(["rev-list", "--count", "HEAD..#{base}"]) |> to_int(),
           :ok <- check_base(behind, base),
           :ok <- check_dirty(strict_dirty?),
           {:ok, verification} <- verify(verify_cmd) do
        %{
          status: "PASS",
          base_ref: base,
          base_sha: base_sha,
          candidate: head,
          tree: tree,
          behind: behind,
          verify_cmd: verify_cmd,
          verify_exit: verification.exit,
          verify_tail: verification.tail
        }
      else
        {:fail, reason, detail} ->
          %{status: "FAIL", base_ref: base, candidate: head_or_unknown(), reason: reason, detail: detail}

        {:error, reason, detail} ->
          %{status: "ERROR", base_ref: base, reason: reason, detail: detail}
      end

    emit(result, evidence_path)
  end

  defp head_or_unknown do
    case git(["rev-parse", "HEAD"]) do
      {:ok, sha} -> sha
      _ -> "unknown"
    end
  end

  defp check_base(behind, base) do
    if behind > 0 do
      {:fail, "base_ahead", "#{base} is #{behind} commit(s) ahead of HEAD"}
    else
      :ok
    end
  end

  defp check_dirty(true) do
    case git(["status", "--porcelain"]) do
      {:ok, ""} -> :ok
      {:ok, out} -> {:fail, "dirty_tree", "#{length(String.split(String.trim(out), "\n"))} uncommitted path(s)"}
      {:error, _, _} = err -> err
    end
  end

  defp check_dirty(false), do: :ok

  defp verify(cmd) do
    case System.cmd("sh", ["-c", cmd], stderr_to_stdout: true, env: []) do
      {out, 0} ->
        {:ok, %{exit: 0, tail: tail(out)}}

      {out, exit} ->
        {:fail, "verify_failed", "`#{cmd}` exited #{exit}\n#{tail(out)}"}
    end
  rescue
    error -> {:error, "verify_error", Exception.message(error)}
  end

  defp tail(text, lines \\ 20) do
    text
    |> String.split("\n", trim: true)
    |> Enum.take(-lines)
    |> Enum.join("\n")
  end

  defp git(args) do
    case System.cmd("git", args, stderr_to_stdout: true) do
      {out, 0} -> {:ok, String.trim(out)}
      {out, exit} -> {:error, "git_failed", "git #{Enum.join(args, " ")} exited #{exit}: #{String.trim(out)}"}
    end
  end

  defp to_int({:ok, value}), do: {:ok, String.to_integer(String.trim(value))}
  defp to_int(err), do: err

  defp emit(result, path) do
    json = encode(result)
    IO.puts(json)

    if path do
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, json <> "\n")
    end

    case result.status do
      "PASS" -> System.halt(0)
      "FAIL" -> System.halt(1)
      _ -> System.halt(2)
    end
  end

  defp encode(map) do
    body =
      map
      |> Enum.map(fn {k, v} -> ~s(  "#{k}": #{scalar(v)}) end)
      |> Enum.join(",\n")

    "{\n" <> body <> "\n}"
  end

  defp scalar(nil), do: "null"
  defp scalar(value) when is_integer(value), do: Integer.to_string(value)
  defp scalar(value) when is_binary(value), do: inspect(value)
  defp scalar(value), do: inspect(to_string(value))
end

IntegrationCheck.run()
