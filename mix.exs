defmodule KinoSigmajs.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/code-shoily/kino_sigmajs"

  def project do
    [
      app: :kino_sigmajs,
      version: @version,
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      name: "KinoSigmajs",
      description:
        "A Kino smart cell and component for rendering interactive graphs with Sigma.js",
      source_url: @source_url,
      homepage_url: @source_url,
      package: package(),
      docs: docs()
    ]
  end

  def application do
    [
      mod: {KinoSigmajs, []},
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:kino, "~> 0.19"},
      {:ex_doc, "~> 0.35", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: :dev, runtime: false},
      {:yog_ex, "~> 0.98", optional: true}
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url
      },
      files: ~w(lib guides .formatter.exs mix.exs README.md LICENSE CHANGELOG.md)
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: ["README.md", "CHANGELOG.md", "guides/examples.livemd"],
      source_url: @source_url,
      source_ref: "v#{@version}"
    ]
  end
end
