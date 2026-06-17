defmodule Kino.Sigma do
  @moduledoc """
  A Kino component for rendering interactive graphs with Sigma.js.

  Sigma.js is a JavaScript library dedicated to graph drawing, optimized for
  displaying large graphs in the browser. Unlike static SVG renderers, it uses
  the Canvas API and supports smooth panning, zooming, and node selection for
  thousands of nodes and edges.

  ## Usage

      graph =
        Kino.Sigma.render(
          nodes: [
            %{id: "a", label: "Alice", color: "#3b82f6", size: 8},
            %{id: "b", label: "Bob", color: "#f43f5e", size: 6}
          ],
          edges: [
            %{source: "a", target: "b"}
          ],
          layout: [type: :force_atlas_2, iterations: 100],
          height: "400px"
        )

      graph

  For large graphs, enable `:performance` mode and tune ForceAtlas2:

      Kino.Sigma.render(
        nodes: nodes,
        edges: edges,
        layout: [
          type: :force_atlas_2,
          iterations: 50,
          settings: %{barnesHutOptimize: true, slowDown: 5}
        ],
        performance: true,
        height: "600px"
      )

  ## Builder API

      graph =
        Kino.Sigma.Graph.new()
        |> Kino.Sigma.Graph.add_node("a", label: "Alice", color: "#3b82f6")
        |> Kino.Sigma.Graph.add_node("b", label: "Bob", color: "#f43f5e")
        |> Kino.Sigma.Graph.add_edge("a", "b")
        |> Kino.Sigma.render(layout: [type: :force_atlas_2, iterations: 100])

  ## Layouts

  The following layout types are supported:

    * `:force_atlas_2` — force-directed layout using the Graphology ForceAtlas2
      implementation. Requires nodes without explicit `x`/`y` coordinates.
    * `:none` — render nodes at their explicit `x`/`y` coordinates, or at random
      positions if coordinates are missing.

  ## Internet access

  The widget loads Sigma.js, Graphology, and the ForceAtlas2 layout from CDN
  using dynamic ES module imports. The Livebook frontend needs internet access
  on first render. A future version may bundle these dependencies.
  """

  use Kino.JS

  alias Kino.Sigma.Graph

  @type node_id :: String.t() | atom() | integer()
  @type node_data :: %{
          id: node_id(),
          label: String.t() | nil,
          color: String.t() | nil,
          size: number() | nil,
          x: number() | nil,
          y: number() | nil
        }
  @type edge_data :: %{
          source: node_id(),
          target: node_id(),
          label: String.t() | nil,
          color: String.t() | nil,
          size: number() | nil
        }
  @type layout :: [type: :force_atlas_2 | :none, iterations: non_neg_integer(), settings: map()]

  @doc """
  Renders a graph using Sigma.js.

  Accepts a keyword list of nodes and edges, a `Kino.Sigma.Graph` built with
  the builder API, or a `Yog.Graph` from `yog_ex`.

  ## Options

    * `:nodes` — list of node maps. Each node must have `:id` and may include
      `:label`, `:color`, `:size`, `:x`, and `:y`.
    * `:edges` — list of edge maps. Each edge must have `:source` and `:target`
      and may include `:label`, `:color`, and `:size`.
    * `:layout` — layout options. Defaults to `[type: :force_atlas_2, iterations: 100, settings: %{}]`.
    * `:height` — container height. Defaults to `"400px"`.
    * `:width` — container width. Defaults to `"100%"`.
    * `:performance` — when `true`, disables labels and hides edges/labels while
      panning or zooming for smoother interaction with large graphs.
    * `:sigma_settings` — extra Sigma.js renderer settings merged into the default
      settings. See the [Sigma.js settings docs](https://www.sigmajs.org/docs/advanced/settings).
    * `:max_nodes` — randomly sample nodes down to this count.
    * `:max_edges` — randomly sample edges down to this count.
    * `:cluster_by` — collapse nodes sharing the same value for this key into a
      single meta-node and aggregate edges between clusters.

  ## Examples

      Kino.Sigma.render(
        nodes: [%{id: "a", label: "A"}, %{id: "b", label: "B"}],
        edges: [%{source: "a", target: "b"}]
      )
  """
  @spec render(keyword() | Graph.t() | map()) :: Kino.JS.t()
  def render(%Graph{} = graph), do: render(graph, [])

  def render(%{__struct__: Yog.Graph} = yog_graph), do: render(yog_graph, [])

  def render(attrs) when is_list(attrs) do
    payload = build_payload(attrs[:nodes], attrs[:edges], attrs)
    Kino.JS.new(__MODULE__, payload)
  end

  @doc """
  Renders a `Kino.Sigma.Graph` with explicit options.
  """
  @spec render(Graph.t(), keyword()) :: Kino.JS.t()
  def render(%Graph{} = graph, attrs) when is_list(attrs) do
    payload = build_payload(graph.nodes, graph.edges, attrs)
    Kino.JS.new(__MODULE__, payload)
  end

  @spec render(map(), keyword()) :: Kino.JS.t()
  def render(%{__struct__: Yog.Graph} = yog_graph, attrs) when is_list(attrs) do
    {nodes, edges} = from_yog(yog_graph)
    payload = build_payload(nodes, edges, attrs)
    Kino.JS.new(__MODULE__, payload)
  end

  defp build_payload(nodes, edges, attrs) do
    attrs =
      Keyword.validate!(attrs,
        nodes: [],
        edges: [],
        layout: [type: :force_atlas_2, iterations: 100, settings: %{}],
        height: "400px",
        width: "100%",
        performance: false,
        sigma_settings: %{},
        max_nodes: nil,
        max_edges: nil,
        cluster_by: nil
      )

    {nodes, edges} = prepare_graph(nodes, edges, attrs)

    %{
      nodes: Enum.map(nodes, &normalize_node/1),
      edges: edges |> Enum.map(&normalize_edge/1) |> Enum.uniq_by(&{&1.source, &1.target}),
      layout: normalize_layout(attrs[:layout]),
      height: attrs[:height],
      width: attrs[:width],
      performance: attrs[:performance],
      sigmaSettings: attrs[:sigma_settings]
    }
  end

  defp prepare_graph(nodes, edges, attrs) do
    {nodes, edges}
    |> maybe_cluster(attrs[:cluster_by])
    |> maybe_sample(attrs[:max_nodes], attrs[:max_edges])
  end

  defp maybe_cluster({nodes, edges}, nil), do: {nodes, edges}

  defp maybe_cluster({nodes, edges}, cluster_by) do
    cluster_key = fn node ->
      case Map.fetch(node, cluster_by) do
        {:ok, nil} -> :other
        {:ok, value} -> value
        :error -> :other
      end
    end

    clusters =
      nodes
      |> Enum.group_by(cluster_key)
      |> Enum.map(fn {key, members} ->
        %{
          id: "cluster-#{key}",
          label: "#{key} (#{length(members)})",
          color: Enum.find_value(members, &Map.get(&1, :color)),
          size: length(members)
        }
      end)

    node_to_cluster =
      nodes
      |> Enum.map(fn node -> {node.id, "cluster-#{cluster_key.(node)}"} end)
      |> Map.new()

    cluster_edges =
      edges
      |> Enum.map(fn edge ->
        source = Map.get(node_to_cluster, edge.source)
        target = Map.get(node_to_cluster, edge.target)
        %{edge | source: source, target: target}
      end)
      |> Enum.reject(fn edge -> edge.source == edge.target end)
      |> Enum.group_by(fn edge -> {edge.source, edge.target} end)
      |> Enum.map(fn {{source, target}, group} ->
        %{
          source: source,
          target: target,
          size: length(group),
          label: nil,
          color: nil
        }
      end)

    {clusters, cluster_edges}
  end

  defp maybe_sample({nodes, edges}, max_nodes, max_edges) do
    nodes =
      if max_nodes && length(nodes) > max_nodes,
        do: nodes |> Enum.shuffle() |> Enum.take(max_nodes),
        else: nodes

    sampled_ids = MapSet.new(nodes, & &1.id)

    edges =
      Enum.filter(edges, fn edge ->
        MapSet.member?(sampled_ids, edge.source) and MapSet.member?(sampled_ids, edge.target)
      end)

    edges =
      if max_edges && length(edges) > max_edges,
        do: edges |> Enum.shuffle() |> Enum.take(max_edges),
        else: edges

    {nodes, edges}
  end

  @doc """
  Converts a `Yog.Graph` into Kino.Sigma-compatible node and edge lists.
  """
  @spec from_yog(map()) :: {[map()], [map()]}
  def from_yog(%{__struct__: Yog.Graph, kind: kind, nodes: nodes, out_edges: out_edges}) do
    nodes =
      Enum.map(nodes, fn {id, data} ->
        %{
          id: id,
          label: yog_label(data, id),
          color: yog_color(data),
          size: yog_size(data),
          x: yog_coord(data, :x),
          y: yog_coord(data, :y)
        }
      end)

    edges =
      out_edges
      |> Enum.flat_map(fn {source, targets} ->
        Enum.map(targets, fn {target, weight} ->
          %{
            source: source,
            target: target,
            label: yog_edge_label(weight),
            color: yog_edge_color(weight),
            size: yog_edge_size(weight)
          }
        end)
      end)
      |> maybe_deduplicate_undirected(kind)

    {nodes, edges}
  end

  defp yog_label(%{label: label}, _id), do: label
  defp yog_label(data, _id) when is_binary(data), do: data
  defp yog_label(_data, id), do: "#{id}"

  defp yog_color(%{color: color}), do: color
  defp yog_color(_data), do: nil

  defp yog_size(%{size: size}), do: size
  defp yog_size(_data), do: nil

  defp yog_coord(%{x: x}, :x), do: x
  defp yog_coord(%{y: y}, :y), do: y
  defp yog_coord(_data, _coord), do: nil

  defp yog_edge_label(%{label: label}), do: label
  defp yog_edge_label(weight) when is_binary(weight), do: weight
  defp yog_edge_label(_weight), do: nil

  defp yog_edge_color(%{color: color}), do: color
  defp yog_edge_color(_weight), do: nil

  defp yog_edge_size(%{size: size}), do: size
  defp yog_edge_size(weight) when is_number(weight), do: weight
  defp yog_edge_size(_weight), do: nil

  defp maybe_deduplicate_undirected(edges, :directed), do: edges

  defp maybe_deduplicate_undirected(edges, :undirected) do
    Enum.uniq_by(edges, fn edge -> Enum.sort([edge.source, edge.target]) end)
  end

  defp normalize_node(%{} = node) do
    id = to_string(node.id)

    %{
      id: id,
      label: Map.get(node, :label, id),
      color: Map.get(node, :color, "#3b82f6"),
      size: Map.get(node, :size, 5),
      x: Map.get(node, :x),
      y: Map.get(node, :y)
    }
  end

  defp normalize_edge(%{} = edge) do
    %{
      source: to_string(edge.source),
      target: to_string(edge.target),
      label: Map.get(edge, :label),
      color: Map.get(edge, :color, "#94a3b8"),
      size: Map.get(edge, :size, 1)
    }
  end

  defp normalize_layout(layout) when is_list(layout) do
    type = Keyword.get(layout, :type, :force_atlas_2)
    iterations = Keyword.get(layout, :iterations, 100)
    settings = Keyword.get(layout, :settings, %{})

    %{
      type: type,
      iterations: iterations,
      settings: settings
    }
  end

  asset "main.js" do
    """
    export async function init(ctx, payload) {
      const formatDimension = (dim) => {
        if (typeof dim === "number") return `${dim}px`;
        if (typeof dim === "string" && /^\\d+$/.test(dim)) return `${dim}px`;
        return dim;
      };

      const width = formatDimension(payload.width);
      const height = formatDimension(payload.height);

      const container = document.createElement("div");
      container.style.width = width;
      container.style.height = height;
      container.style.border = "1px solid #e2e8f0";
      container.style.borderRadius = "0.75rem";
      container.style.backgroundColor = "#ffffff";
      container.style.overflow = "hidden";
      container.style.boxShadow = "0 4px 6px -1px rgba(0, 0, 0, 0.1)";

      const graphContainer = document.createElement("div");
      graphContainer.style.position = "relative";
      graphContainer.style.width = width;
      graphContainer.style.height = height;
      container.appendChild(graphContainer);

      ctx.root.innerHTML = "";
      ctx.root.appendChild(container);

      try {
        const [{ Sigma }, { default: Graph }, { default: forceAtlas2 }] = await Promise.all([
          import("https://cdn.jsdelivr.net/npm/sigma@2.4.0/+esm"),
          import("https://cdn.jsdelivr.net/npm/graphology@0.25.4/+esm"),
          import("https://cdn.jsdelivr.net/npm/graphology-layout-forceatlas2@0.10.1/+esm")
        ]);

        const graph = new Graph();

        payload.nodes.forEach((node) => {
          const attrs = {
            label: node.label || node.id,
            color: node.color || "#3b82f6",
            size: node.size == null ? 5 : node.size
          };

          if (node.x != null && node.y != null) {
            attrs.x = node.x;
            attrs.y = node.y;
          }

          graph.addNode(node.id, attrs);
        });

        payload.edges.forEach((edge) => {
          graph.addEdge(edge.source, edge.target, {
            label: edge.label,
            color: edge.color || "#94a3b8",
            size: edge.size == null ? 1 : edge.size
          });
        });

        // Ensure every node has a position. ForceAtlas2 needs seeded
        // coordinates, so we assign random positions before running it.
        graph.forEachNode((node, attrs) => {
          if (attrs.x == null || attrs.y == null) {
            graph.setNodeAttribute(node, "x", Math.random());
            graph.setNodeAttribute(node, "y", Math.random());
          }
        });

        if (payload.layout && payload.layout.type === "force_atlas_2") {
          forceAtlas2.assign(graph, {
            iterations: payload.layout.iterations || 100,
            settings: payload.layout.settings || {}
          });
        }

        const baseSettings = {
          renderEdgeLabels: true,
          labelSize: 12,
          labelColor: { color: "#333" },
          defaultEdgeColor: "#94a3b8",
          defaultEdgeType: "line",
          hideEdgesOnMove: false,
          hideLabelsOnMove: false
        };

        const performanceSettings = payload.performance
          ? {
              renderEdgeLabels: false,
              labelDensity: 0,
              labelRenderedSizeThreshold: 0,
              hideEdgesOnMove: true,
              hideLabelsOnMove: true
            }
          : {};

        new Sigma(graph, graphContainer, {
          ...baseSettings,
          ...performanceSettings,
          ...(payload.sigmaSettings || {})
        });
      } catch (error) {
        graphContainer.innerHTML = `<div style="padding: 1rem; color: #ef4444; font-family: monospace; font-size: 0.875rem; white-space: pre-wrap;">${error.message}</div>`;
        console.error("Kino.Sigma render error:", error);
      }
    }
    """
  end
end
