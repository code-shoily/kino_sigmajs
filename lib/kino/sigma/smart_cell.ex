defmodule Kino.Sigma.SmartCell do
  @moduledoc """
  Smart cell for rendering interactive Sigma.js graphs.

  ### Features

  - **Smart Cell:** Quick creation from the Smart toolbar
  - **Graph editor:** Edit nodes and edges as Elixir terms
  - **Layout selector:** Choose between `force_atlas_2` and `none`
  - **Responsive dimensions:** Configurable height and width

  ### Usage

  Click **+ Smart** and select **"Sigma Render Graph"**.
  """

  use Kino.JS
  use Kino.JS.Live
  use Kino.SmartCell, name: "Sigma Render Graph"

  @impl true
  def init(attrs, ctx) do
    nodes = attrs["nodes"] || default_nodes()
    edges = attrs["edges"] || default_edges()
    layout_type = attrs["layout_type"] || "force_atlas_2"
    iterations = attrs["iterations"] || "100"
    height = attrs["height"] || "400px"
    width = attrs["width"] || "100%"

    ctx =
      assign(ctx,
        nodes: nodes,
        edges: edges,
        layout_type: layout_type,
        iterations: iterations,
        height: height,
        width: width
      )

    {:ok, ctx}
  end

  @impl true
  def handle_connect(ctx) do
    payload = %{
      nodes: ctx.assigns.nodes,
      edges: ctx.assigns.edges,
      layout_type: ctx.assigns.layout_type,
      iterations: ctx.assigns.iterations,
      height: ctx.assigns.height,
      width: ctx.assigns.width
    }

    {:ok, payload, ctx}
  end

  @impl true
  def handle_event("update", attrs, ctx) do
    ctx =
      assign(ctx,
        nodes: attrs["nodes"],
        edges: attrs["edges"],
        layout_type: attrs["layout_type"],
        iterations: attrs["iterations"],
        height: attrs["height"],
        width: attrs["width"]
      )

    broadcast_event(ctx, "update", %{
      nodes: attrs["nodes"],
      edges: attrs["edges"],
      layout_type: attrs["layout_type"],
      iterations: attrs["iterations"],
      height: attrs["height"],
      width: attrs["width"]
    })

    {:noreply, ctx}
  end

  @impl true
  def to_attrs(ctx) do
    %{
      "nodes" => ctx.assigns.nodes,
      "edges" => ctx.assigns.edges,
      "layout_type" => ctx.assigns.layout_type,
      "iterations" => ctx.assigns.iterations,
      "height" => ctx.assigns.height,
      "width" => ctx.assigns.width
    }
  end

  @defaults %{
    "layout_type" => "force_atlas_2",
    "iterations" => "100",
    "height" => "400px",
    "width" => "100%"
  }

  @impl true
  def to_source(attrs) do
    nodes = attrs["nodes"]
    edges = attrs["edges"]
    layout_type = String.to_atom(attrs["layout_type"])
    iterations = String.to_integer(attrs["iterations"])

    options = [
      nodes: nodes,
      edges: edges,
      layout: [type: layout_type, iterations: iterations]
    ]

    options =
      if attrs["height"] == @defaults["height"] and attrs["width"] == @defaults["width"] do
        options
      else
        options ++ [height: attrs["height"], width: attrs["width"]]
      end

    ~s|Kino.Sigma.render(#{inspect(options, pretty: true)})|
  end

  defp default_nodes do
    [
      %{"id" => "a", "label" => "Alice", "color" => "#3b82f6", "size" => 8},
      %{"id" => "b", "label" => "Bob", "color" => "#f43f5e", "size" => 6},
      %{"id" => "c", "label" => "Carol", "color" => "#10b981", "size" => 6}
    ]
  end

  defp default_edges do
    [
      %{"source" => "a", "target" => "b"},
      %{"source" => "b", "target" => "c"},
      %{"source" => "c", "target" => "a"}
    ]
  end

  asset "main.js" do
    """
    export async function init(ctx, payload) {
      ctx.root.innerHTML = `
        <div class="p-4 space-y-4 font-sans">
          <div class="grid grid-cols-2 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">Layout</label>
              <select id="layout-type" class="w-full rounded-md border-gray-300 shadow-sm text-sm">
                <option value="force_atlas_2" ${payload.layout_type === "force_atlas_2" ? "selected" : ""}>Force Atlas 2</option>
                <option value="none" ${payload.layout_type === "none" ? "selected" : ""}>None</option>
              </select>
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">Iterations</label>
              <input id="iterations" type="text" value="${payload.iterations}" class="w-full rounded-md border-gray-300 shadow-sm text-sm" />
            </div>
          </div>
          <div class="grid grid-cols-2 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">Height</label>
              <input id="height" type="text" value="${payload.height}" class="w-full rounded-md border-gray-300 shadow-sm text-sm" />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 mb-1">Width</label>
              <input id="width" type="text" value="${payload.width}" class="w-full rounded-md border-gray-300 shadow-sm text-sm" />
            </div>
          </div>
          <div>
            <label class="block text-sm font-medium text-gray-700 mb-1">Nodes</label>
            <textarea id="nodes" rows="5" class="w-full rounded-md border-gray-300 shadow-sm text-sm font-mono">${JSON.stringify(payload.nodes, null, 2)}</textarea>
          </div>
          <div>
            <label class="block text-sm font-medium text-gray-700 mb-1">Edges</label>
            <textarea id="edges" rows="4" class="w-full rounded-md border-gray-300 shadow-sm text-sm font-mono">${JSON.stringify(payload.edges, null, 2)}</textarea>
          </div>
        </div>
      `;

      const readPayload = () => ({
        layout_type: ctx.root.querySelector("#layout-type").value,
        iterations: ctx.root.querySelector("#iterations").value,
        height: ctx.root.querySelector("#height").value,
        width: ctx.root.querySelector("#width").value,
        nodes: JSON.parse(ctx.root.querySelector("#nodes").value),
        edges: JSON.parse(ctx.root.querySelector("#edges").value)
      });

      ctx.root.querySelectorAll("input, select, textarea").forEach((el) => {
        el.addEventListener("change", () => {
          ctx.pushEvent("update", readPayload());
        });
      });
    }
    """
  end
end
