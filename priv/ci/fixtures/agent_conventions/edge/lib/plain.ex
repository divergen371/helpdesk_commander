defmodule Edge.Plain do
  def message do
    "HTTPoison and live_redirect are only strings here"
  end

  def re, do: Regex.replace(~r/live_redirect|x/, "y", "z")

  # 説明 " 引用符
  def http, do: HTTPoison.get("u")
end
