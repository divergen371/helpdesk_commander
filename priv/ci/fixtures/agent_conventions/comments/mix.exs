defmodule Sample.MixProject do
  use Mix.Project

  def project do
    [app: :sample, extras: ["docs/EXISTS.md"]]
  end
end
