defmodule Edge.MixProject do
  use Mix.Project

  def project do
    [
      app: :edge,
      extras: ["docs/MISSING.html"],
      groups_for_extras: [Guides: ["docs/ALSO_MISSING.md"]]
    ]
  end
end
