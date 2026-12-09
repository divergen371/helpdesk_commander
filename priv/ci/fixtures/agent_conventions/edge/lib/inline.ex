defmodule Edge.Inline do
  def render(assigns) do
    ~H"""
    <Layouts.flash_group flash={@flash} />
    <%= Enum.each(@items, fn i -> i end) %>
    <div phx-update={"append"}></div>
    <script>console.log(1)</script>
    """
  end

  def other, do: HTTPoison.get("u")
end
