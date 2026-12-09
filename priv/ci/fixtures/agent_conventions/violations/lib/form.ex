defmodule Violation.Form do
  def form(data), do: Phoenix.HTML.form_for(data, fn field -> field end)
  def icon, do: Heroicons.icon(:x, [])
end
