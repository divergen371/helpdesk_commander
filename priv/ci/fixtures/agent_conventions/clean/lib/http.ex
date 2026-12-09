defmodule Clean.Http do
  def fetch(url), do: Req.get(url)
end
