defmodule KinoSigmajs do
  @moduledoc """
  Kino integration for interactive graph rendering with Sigma.js.
  """

  use Application

  @impl true
  def start(_type, _args) do
    Kino.SmartCell.register(Kino.Sigma.SmartCell)

    Supervisor.start_link([], strategy: :one_for_one)
  end
end
