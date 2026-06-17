defmodule Kino.Sigma.Graph do
  @moduledoc """
  Simple builder for `Kino.Sigma` graphs.

  ## Example

      graph =
        Kino.Sigma.Graph.new()
        |> Kino.Sigma.Graph.add_node("a", label: "Alice", color: "#3b82f6")
        |> Kino.Sigma.Graph.add_node("b", label: "Bob", color: "#f43f5e")
        |> Kino.Sigma.Graph.add_edge("a", "b")

      Kino.Sigma.render(graph)
  """

  defstruct nodes: [], edges: []

  @type t :: %__MODULE__{
          nodes: [map()],
          edges: [map()]
        }

  @doc """
  Creates a new empty graph.
  """
  @spec new() :: t()
  def new do
    %__MODULE__{}
  end

  @doc """
  Adds a node to the graph.

  ## Options

    * `:label` — display label
    * `:color` — node color
    * `:size` — node size
    * `:x` — x coordinate (optional)
    * `:y` — y coordinate (optional)
  """
  @spec add_node(t(), Kino.Sigma.node_id(), keyword()) :: t()
  def add_node(%__MODULE__{} = graph, id, attrs \\ []) do
    node =
      attrs
      |> Map.new()
      |> Map.put(:id, id)

    %{graph | nodes: graph.nodes ++ [node]}
  end

  @doc """
  Adds an edge between two nodes.

  ## Options

    * `:label` — edge label
    * `:color` — edge color
    * `:size` — edge thickness
  """
  @spec add_edge(t(), Kino.Sigma.node_id(), Kino.Sigma.node_id(), keyword()) :: t()
  def add_edge(%__MODULE__{} = graph, source, target, attrs \\ []) do
    edge =
      attrs
      |> Map.new()
      |> Map.merge(%{source: source, target: target})

    %{graph | edges: graph.edges ++ [edge]}
  end
end
