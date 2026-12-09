defmodule Violation.Navigation do
  def go, do: live_redirect(to: "/")
  def patch, do: live_patch(to: "/")
end
