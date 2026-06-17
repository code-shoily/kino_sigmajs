defmodule KinoSigmajsTest do
  use ExUnit.Case

  alias Kino.Sigma

  describe "Kino.Sigma.render/1" do
    test "returns a Kino.JS struct" do
      kino =
        Sigma.render(
          nodes: [%{id: "a", label: "A"}],
          edges: []
        )

      assert %Kino.JS{module: Sigma} = kino
    end

    test "accepts a Graph builder" do
      graph =
        Sigma.Graph.new()
        |> Sigma.Graph.add_node("a", label: "A")
        |> Sigma.Graph.add_node("b", label: "B")
        |> Sigma.Graph.add_edge("a", "b")

      kino = Sigma.render(graph)

      assert %Kino.JS{module: Sigma} = kino
    end

    test "accepts a Graph builder with options" do
      graph =
        Sigma.Graph.new()
        |> Sigma.Graph.add_node("a")
        |> Sigma.Graph.add_node("b")
        |> Sigma.Graph.add_edge("a", "b")

      kino = Sigma.render(graph, height: "500px", width: "80%")

      assert %Kino.JS{module: Sigma} = kino
    end

    test "validates options" do
      assert_raise ArgumentError, fn ->
        Sigma.render(nodes: [], bogus: true)
      end
    end

    test "deduplicates parallel edges" do
      kino =
        Sigma.render(
          nodes: [%{id: "a"}, %{id: "b"}],
          edges: [
            %{source: "a", target: "b"},
            %{source: "a", target: "b"},
            %{source: "b", target: "a"}
          ]
        )

      assert %Kino.JS{ref: ref} = kino

      %{ref_with_data: %{^ref => %{data: payload}}} = :sys.get_state(Kino.JS.DataStore)

      assert length(payload.edges) == 2
      assert Enum.any?(payload.edges, &(&1.source == "a" and &1.target == "b"))
      assert Enum.any?(payload.edges, &(&1.source == "b" and &1.target == "a"))
    end

    test "supports performance and sigma settings" do
      kino =
        Sigma.render(
          nodes: [%{id: "a"}, %{id: "b"}],
          edges: [%{source: "a", target: "b"}],
          performance: true,
          sigma_settings: %{labelSize: 8}
        )

      assert %Kino.JS{ref: ref} = kino

      %{ref_with_data: %{^ref => %{data: payload}}} = :sys.get_state(Kino.JS.DataStore)

      assert payload.performance == true
      assert payload.sigmaSettings == %{labelSize: 8}
    end
  end

  describe "Kino.Sigma downsampling and clustering" do
    test "samples nodes down to :max_nodes" do
      nodes = for i <- 1..100, do: %{id: "n#{i}"}
      edges = for i <- 1..99, do: %{source: "n#{i}", target: "n#{i + 1}"}

      kino =
        Sigma.render(
          nodes: nodes,
          edges: edges,
          max_nodes: 10
        )

      assert %Kino.JS{ref: ref} = kino
      %{ref_with_data: %{^ref => %{data: payload}}} = :sys.get_state(Kino.JS.DataStore)

      assert length(payload.nodes) == 10
    end

    test "samples edges down to :max_edges" do
      nodes = for i <- 1..10, do: %{id: "n#{i}"}
      edges = for i <- 1..10, j <- 1..10, j > i, do: %{source: "n#{i}", target: "n#{j}"}

      kino =
        Sigma.render(
          nodes: nodes,
          edges: edges,
          max_edges: 5
        )

      assert %Kino.JS{ref: ref} = kino
      %{ref_with_data: %{^ref => %{data: payload}}} = :sys.get_state(Kino.JS.DataStore)

      assert length(payload.edges) == 5
    end

    test "clusters nodes by a key and aggregates edges" do
      nodes = [
        %{id: "a", group: 1},
        %{id: "b", group: 1},
        %{id: "c", group: 2}
      ]

      edges = [
        %{source: "a", target: "b"},
        %{source: "b", target: "c"}
      ]

      kino =
        Sigma.render(
          nodes: nodes,
          edges: edges,
          cluster_by: :group
        )

      assert %Kino.JS{ref: ref} = kino
      %{ref_with_data: %{^ref => %{data: payload}}} = :sys.get_state(Kino.JS.DataStore)

      assert length(payload.nodes) == 2
      assert Enum.any?(payload.nodes, &(&1.id == "cluster-1"))
      assert Enum.any?(payload.nodes, &(&1.id == "cluster-2"))

      assert length(payload.edges) == 1
      assert hd(payload.edges).source == "cluster-1"
      assert hd(payload.edges).target == "cluster-2"
    end
  end

  describe "Kino.Sigma.from_yog/1" do
    test "converts a directed Yog graph" do
      graph =
        Yog.directed()
        |> Yog.add_node("a", %{label: "Alice", color: "#3b82f6"})
        |> Yog.add_node("b", %{label: "Bob", color: "#f43f5e"})
        |> Yog.add_edge_ensure(from: "a", to: "b", with: 3)

      {nodes, edges} = Sigma.from_yog(graph)

      assert length(nodes) == 2
      assert Enum.any?(nodes, &(&1.id == "a" and &1.label == "Alice"))
      assert Enum.any?(nodes, &(&1.id == "b" and &1.label == "Bob"))

      assert length(edges) == 1
      assert hd(edges).source == "a"
      assert hd(edges).target == "b"
      assert hd(edges).size == 3
    end

    test "deduplicates edges in an undirected Yog graph" do
      graph =
        Yog.undirected()
        |> Yog.add_node("a", "A")
        |> Yog.add_node("b", "B")
        |> Yog.add_edge_ensure(from: "a", to: "b", with: 1)

      {_nodes, edges} = Sigma.from_yog(graph)
      assert length(edges) == 1
    end

    test "renders a Yog graph" do
      graph =
        Yog.directed()
        |> Yog.add_node("a", "A")
        |> Yog.add_node("b", "B")
        |> Yog.add_edge_ensure(from: "a", to: "b", with: 1)

      assert %Kino.JS{module: Sigma} = Sigma.render(graph)
    end
  end

  describe "Kino.Sigma.Graph" do
    test "builds a graph incrementally" do
      graph =
        Sigma.Graph.new()
        |> Sigma.Graph.add_node("a", label: "A", color: "#3b82f6")
        |> Sigma.Graph.add_node("b", label: "B")
        |> Sigma.Graph.add_edge("a", "b", label: "ab")

      assert length(graph.nodes) == 2
      assert length(graph.edges) == 1
      assert hd(graph.edges).source == "a"
      assert hd(graph.edges).target == "b"
    end
  end

  describe "Kino.Sigma.SmartCell.to_source/1" do
    test "generates source with layout options" do
      attrs = %{
        "nodes" => [%{"id" => "a"}],
        "edges" => [],
        "layout_type" => "force_atlas_2",
        "iterations" => "100",
        "height" => "400px",
        "width" => "100%"
      }

      source = Kino.Sigma.SmartCell.to_source(attrs)

      assert source =~ "Kino.Sigma.render"
      assert source =~ "force_atlas_2"
    end

    test "includes non-default dimensions" do
      attrs = %{
        "nodes" => [%{"id" => "a"}],
        "edges" => [],
        "layout_type" => "force_atlas_2",
        "iterations" => "100",
        "height" => "600px",
        "width" => "50%"
      }

      source = Kino.Sigma.SmartCell.to_source(attrs)

      assert source =~ ~s|height: "600px"|
      assert source =~ ~s|width: "50%"|
    end
  end
end
