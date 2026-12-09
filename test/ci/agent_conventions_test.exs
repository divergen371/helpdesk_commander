defmodule HelpdeskCommander.CI.AgentConventionsTest do
  use ExUnit.Case, async: true

  @script Path.expand("../../priv/ci/check_agent_conventions.exs", __DIR__)
  @fixtures Path.expand("../../priv/ci/fixtures/agent_conventions", __DIR__)
  @rule_ids ~w(AC001 AC002 AC003 AC004 AC005 AC006 AC007 AC008 AC009 AC010 AC011 AC012)

  test "the repository itself passes every rule" do
    {output, status} = run(Path.expand("../..", __DIR__))

    assert status == 0, output
    assert output =~ "agent conventions: ok"
  end

  test "detects a violation for every rule and exits non-zero" do
    {output, status} = run(Path.join(@fixtures, "violations"))

    assert status != 0, output

    for id <- @rule_ids do
      assert output =~ "[#{id}]", "expected #{id} in output:\n#{output}"
    end

    assert output =~ "violations/lib/flash.html.heex:"
    assert output =~ "fix:"
  end

  test "accepts a clean tree" do
    {output, status} = run(Path.join(@fixtures, "clean"))

    assert status == 0, output
    assert output =~ "agent conventions: ok"
  end

  test "ignores comments, heredocs and string literals" do
    {output, status} = run(Path.join(@fixtures, "comments"))

    assert status == 0, output
  end

  test "detects violations inside ~H, across lines, and in transformed attributes" do
    {output, status} = run(Path.join(@fixtures, "edge"))

    assert status != 0, output
    # ~H body inside a .ex file
    assert output =~ "edge/lib/inline.ex:4"
    assert output =~ "edge/lib/inline.ex:5"
    assert output =~ "edge/lib/inline.ex:6"
    # multi-line <script> without src
    assert output =~ "edge/lib/inline.ex:7"
    # phx-update with single quotes, spaces, and braces
    assert output =~ "edge/lib/embedded.html.heex:3"
    assert output =~ "edge/lib/embedded.html.heex:4"
    assert output =~ "edge/lib/embedded.html.heex:5"
    # non-.md extras, while groups_for_extras is ignored
    assert output =~ "missing or untracked extras file: docs/MISSING.html"
    refute output =~ "ALSO_MISSING"
    # a '#' in HTML text does not hide the violation on the same line
    assert output =~ "edge/lib/embedded.html.heex:2"
    # legitimate single-line src and a sigil/string mention are not flagged
    refute output =~ "edge/lib/embedded.html.heex:6"
    refute output =~ "edge/lib/plain.ex:3"
    refute output =~ "edge/lib/plain.ex:6"
  end

  defp run(root) do
    System.cmd("elixir", [@script],
      env: [{"CONVENTIONS_ROOT", root}],
      stderr_to_stdout: true
    )
  end
end
