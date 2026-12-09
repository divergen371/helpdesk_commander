defmodule HelpdeskCommanderWeb.LayoutsTest do
  use HelpdeskCommanderWeb.ConnCase, async: true

  test "root layout loads theme initialization from an external bundle", %{conn: conn} do
    html = conn |> get(~p"/sign-in") |> html_response(200)

    assert html =~ ~s(src="/assets/js/theme.js")
    refute html =~ "document.documentElement.setAttribute"
  end
end
