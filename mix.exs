defmodule Pompa.MixProject do
  use Mix.Project

  @version "0.1.2"
  @source_url "https://github.com/altenwald/pompa"

  def project do
    [
      app: :pompa,
      version: @version,
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      # Some tests define their own Pompa.Argument implementations to prove
      # the protocol is extensible from outside this library -- those need
      # to take effect without a project-wide recompile, which protocol
      # consolidation would otherwise prevent.
      consolidate_protocols: Mix.env() != :test,
      deps: deps(),
      description: "Lightweight SOAP-RPC client and XML envelope handling for Elixir.",
      package: package(),
      docs: docs(),
      aliases: aliases(),
      homepage_url: @source_url,
      source_url: @source_url
    ]
  end

  def cli do
    [
      preferred_envs: [
        check: :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :inets, :ssl]
    ]
  end

  defp package do
    [
      files: ~w(lib mix.exs README* COPYING* .formatter.exs pompa_*.pplt),
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url,
        "Docs" => "https://hexdocs.pm/pompa"
      }
    ]
  end

  defp docs do
    [
      main: "Pompa",
      logo: "assets/logo.png",
      assets: %{"assets" => "assets"},
      source_ref: "v#{@version}",
      source_url: @source_url,
      extras: ["README.md", "COPYING"]
    ]
  end

  defp aliases do
    [
      publish: ["prisma.build", "hex.publish"]
    ]
  end

  defp deps do
    [
      {:proximal, "~> 1.0"},
      {:decimal, "~> 3.0"},

      # only for dev
      {:prisma, "~> 0.2", only: [:dev, :test], runtime: false},
      {:credo, ">= 0.0.0", only: [:dev, :test], runtime: false},
      {:doctor, ">= 0.0.0", only: [:dev, :test], runtime: false},
      {:ex_check, "~> 0.14", only: [:dev, :test], runtime: false},
      {:ex_doc, ">= 0.0.0", only: [:dev, :test], runtime: false},
      {:mix_audit, ">= 0.0.0", only: [:dev, :test], runtime: false}
    ]
  end
end
