# KinoSigmajs

[![Hex.pm](https://img.shields.io/hexpm/v/kino_sigmajs.svg)](https://hex.pm/packages/kino_sigmajs)
[![License](https://img.shields.io/hexpm/l/kino_sigmajs.svg)](LICENSE)

A [Livebook](https://livebook.dev) smart cell and component for rendering large, interactive graphs with [Sigma.js](https://www.sigmajs.org).

Sigma.js is optimized for displaying thousands of nodes and edges in the browser with smooth panning, zooming, and node selection. Unlike static SVG renderers, it uses the Canvas API and can handle graph sizes that Graphviz and Mermaid struggle with.

## Examples

See [`guides/examples.livemd`](guides/examples.livemd) for runnable Livebook examples, including a large random graph that shows off Sigma.js's performance.

## Installation

Add `kino_sigmajs` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:kino_sigmajs, "~> 0.1.0"}
  ]
end
```

Or in a Livebook setup cell:

```elixir
Mix.install([
  {:kino_sigmajs, "~> 0.1.0"}
])
```

## Usage

### `Kino.Sigma.render/1`

Pass a list of nodes and edges:

```elixir
Kino.Sigma.render(
  nodes: [
    %{id: "a", label: "Alice", color: "#3b82f6", size: 8},
    %{id: "b", label: "Bob", color: "#f43f5e", size: 6},
    %{id: "c", label: "Carol", color: "#10b981", size: 6}
  ],
  edges: [
    %{source: "a", target: "b"},
    %{source: "b", target: "c"},
    %{source: "c", target: "a"}
  ],
  layout: [type: :force_atlas_2, iterations: 100],
  height: "400px",
  width: "100%"
)
```

### Builder API

```elixir
graph =
  Kino.Sigma.Graph.new()
  |> Kino.Sigma.Graph.add_node("a", label: "Alice", color: "#3b82f6")
  |> Kino.Sigma.Graph.add_node("b", label: "Bob", color: "#f43f5e")
  |> Kino.Sigma.Graph.add_edge("a", "b")

Kino.Sigma.render(graph)
```

### Yog integration

If you build graphs with [Yog](https://github.com/code-shoily/yog_ex), pass the graph directly to `Kino.Sigma.render/1`:

```elixir
graph =
  Yog.directed()
  |> Yog.add_node("a", %{label: "Alice", color: "#3b82f6"})
  |> Yog.add_node("b", %{label: "Bob", color: "#f43f5e"})
  |> Yog.add_edge_ensure(from: "a", to: "b", with: 5)

Kino.Sigma.render(graph)
```

Node data can be a string/atom label, or a map with `:label`, `:color`, `:size`, `:x`, and `:y`. Edge weights are used as the edge `:size` when numeric. Undirected graphs are automatically deduplicated.

### Smart Cell

Click **+ Smart** and select **"Sigma Render Graph"**.

The Smart Cell provides:
- Node and edge editors
- Layout selector (`force_atlas_2` or `none`)
- Configurable height and width

## Performance

For large graphs (thousands of nodes/edges), labels and edge labels are usually the bottleneck. Enable `:performance` mode to disable labels and hide edges/labels during panning and zooming:

```elixir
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
```

You can also pass arbitrary Sigma.js renderer settings with `:sigma_settings`.

### Downsampling and clustering

For very large graphs, render a random sample or collapse nodes into clusters:

```elixir
# Render at most 5,000 nodes and 10,000 edges
Kino.Sigma.render(
  nodes: nodes,
  edges: edges,
  max_nodes: 5000,
  max_edges: 10000,
  performance: true
)

# Collapse nodes by :community and render cluster-to-cluster edges
Kino.Sigma.render(
  nodes: nodes,
  edges: edges,
  cluster_by: :community,
  performance: true
)
```

## Layouts

- `:force_atlas_2` — force-directed layout using the Graphology ForceAtlas2 implementation.
- `:none` — render nodes at their explicit `x`/`y` coordinates, or at random positions if coordinates are missing.

## Internet access

The widget loads Sigma.js, Graphology, and the ForceAtlas2 layout from CDN using dynamic ES module imports. The Livebook frontend needs internet access on first render. A future version may bundle these dependencies.

## License

MIT
