defmodule Violation.Http do
  def fetch(url), do: HTTPoison.get(url)
end
