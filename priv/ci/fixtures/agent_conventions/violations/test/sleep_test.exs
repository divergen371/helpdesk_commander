defmodule Violation.SleepTest do
  use ExUnit.Case

  test "waits" do
    Process.sleep(10)
  end
end
