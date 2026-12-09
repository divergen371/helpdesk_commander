defmodule HelpdeskCommander.CI.IntegrationCheckTest do
  @moduledoc """
  ローカル統合制御（priv/ci/check_integration.exs）の停止条件を固定する。
  基点が進んだ場合、検証が失敗した場合、未コミット変更がある場合に exit 1。
  """
  use ExUnit.Case, async: false

  @script Path.expand("../../priv/ci/check_integration.exs", __DIR__)
  @root Path.expand("../..", __DIR__)

  setup do
    original = System.get_env("BASE_REF")
    on_exit(fn -> restore("BASE_REF", original) end)
    :ok
  end

  test "passes when base is not ahead and verification succeeds" do
    {output, status} = run(%{"BASE_REF" => "HEAD", "VERIFY_CMD" => "true", "STRICT_DIRTY" => "0"})

    assert status == 0, output
    assert output =~ ~s("status": "PASS")
    assert output =~ ~s("verify_exit": 0)
  end

  test "fails when verification fails" do
    {output, status} = run(%{"BASE_REF" => "HEAD", "VERIFY_CMD" => "false", "STRICT_DIRTY" => "0"})

    assert status == 1, output
    assert output =~ "verify_failed"
  end

  test "fails when the command does not exist (verification not run)" do
    env = %{"BASE_REF" => "HEAD", "VERIFY_CMD" => "mix __missing_task__", "STRICT_DIRTY" => "0"}
    {output, status} = run(env)

    assert status == 1, output
    assert output =~ "verify_failed"
  end

  test "stops when the base is ahead of the candidate" do
    # HEAD を親に持つ合成コミットを作り、それを基点として渡す。作業ツリーは触らない。
    tree = git!(["rev-parse", "HEAD^{tree}"])

    ahead =
      git!([
        "-c",
        "user.name=test",
        "-c",
        "user.email=test@example.com",
        "commit-tree",
        tree,
        "-p",
        "HEAD",
        "-m",
        "ahead"
      ])

    {output, status} = run(%{"BASE_REF" => ahead, "VERIFY_CMD" => "true", "STRICT_DIRTY" => "0"})

    assert status == 1, output
    assert output =~ ~s("status": "FAIL")
    assert output =~ "base_ahead"
  end

  test "stops when the base ref does not exist" do
    # CI のチェックアウトには origin/main が無いことがある。未知の基点は
    # 成功扱いにせず ERROR（exit 2）で止める。
    {output, status} =
      run(%{"BASE_REF" => "origin/does-not-exist", "VERIFY_CMD" => "true", "STRICT_DIRTY" => "0"})

    assert status == 2, output
    assert output =~ ~s("status": "ERROR")
    assert output =~ "git_failed"
  end

  test "fails on an uncommitted change when strict" do
    marker = Path.join(@root, "priv/ci/.integration_dirty_marker")
    File.write!(marker, "x")
    on_exit(fn -> File.rm(marker) end)

    {output, status} = run(%{"BASE_REF" => "HEAD", "VERIFY_CMD" => "true", "STRICT_DIRTY" => "1"})

    assert status == 1, output
    assert output =~ "dirty_tree"
  end

  defp run(env) do
    System.cmd("elixir", [@script],
      cd: @root,
      env: [{"EVIDENCE_PATH", ""} | Enum.to_list(env)],
      stderr_to_stdout: true
    )
  end

  defp git!(args) do
    {out, 0} = System.cmd("git", args, cd: @root, stderr_to_stdout: true, env: [])
    String.trim(out)
  end

  defp restore(name, nil), do: System.delete_env(name)
  defp restore(name, value), do: System.put_env(name, value)
end
