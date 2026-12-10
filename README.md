<p align="center">
  <img src="assets/logo.png" alt="Pompa Logo" width="160">
</p>

# Pompa

[![Elixir CI](https://github.com/altenwald/pompa/actions/workflows/elixir.yml/badge.svg)](https://github.com/altenwald/pompa/actions/workflows/elixir.yml)
[![Hex Package](https://img.shields.io/hexpm/v/pompa.svg)](https://hex.pm/packages/pompa)
[![Hex Docs](https://img.shields.io/badge/hex-docs-purple.svg)](https://hexdocs.pm/pompa)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://github.com/altenwald/pompa/blob/main/COPYING)
[![Last Updated](https://img.shields.io/github/last-commit/altenwald/pompa.svg)](https://github.com/altenwald/pompa/commits/main)
[![Paypal: Donation](https://img.shields.io/badge/paypal-donation-yellow)](https://www.paypal.com/donate/?hosted_button_id=XK6Z5XATN77L2)
[![Patreon: Donation](https://img.shields.io/badge/patreon-donation-yellow)](https://www.patreon.com/altenwald)

**Pompa** is a lightweight SOAP-RPC client and XML envelope encoder/decoder for Elixir, built on top of [Proximal](https://hex.pm/packages/proximal) and Erlang's standard `:httpc`.

## Features

- **Envelope Builder (`Pompa`)**: Build SOAP 1.1 envelopes with custom namespaces, `SOAPAction` headers, encoding styles, and typed arguments.
- **Extensible Argument Encoding (`Pompa.Argument`)**: Protocol supporting strings, integers, floats, booleans, `Decimal`, `NaiveDateTime`, `Date`, `Time`, nested maps/tuples, and custom structs (including `Pompa.ApacheMap`).
- **Response & Fault Decoding (`Pompa.Decode`)**: Decodes SOAP responses, nested structs, `SOAP-ENC:arrayType` arrays, `xsi:nil` values, and `SOAP-ENV:Fault` errors into idiomatic Elixir maps.
- **HTTP Client (`Pompa.Client`)**: Executes SOAP POST requests using `:httpc` with no extra HTTP client dependencies.

## Installation

Add `pompa` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:pompa, "~> 0.1"}
  ]
end
```

Or install directly from GitHub:

```elixir
def deps do
  [
    {:pompa, github: "altenwald/pompa"}
  ]
end
```

## Usage

### Building a SOAP Request

```elixir
soap =
  Pompa.new("sessionOpen", [{"user", "myuser"}, {"pass", "mypass"}, {"lang", "EN"}], "urn:DRS")
  |> Pompa.set_soap_action("urn:DRS#sessionOpen")

# Inspect the generated XML via Proximal
soap
|> Proximal.to_xmlel()
|> to_string()
```

### Sending a Request

```elixir
{:ok, response} = Pompa.Client.request("https://example.com/soap", soap)
```

If the server returns a `SOAP-ENV:Fault` (HTTP 500), `Pompa.Client.request/2` returns `{:error, fault_map}`.

### Custom Argument Types

Implement the `Pompa.Argument` protocol to serialize your own structs into SOAP XML elements:

```elixir
defimpl Pompa.Argument, for: MyStruct do
  def encode(value, name) do
    # return a %Proximal.Xmlel{}
  end
end
```

For Apache SOAP `ns2:Map` arguments, use `%Pompa.ApacheMap{value: %{...}}`.

## Documentation

Documentation can be generated with [ExDoc](https://github.com/elixir-lang/ex_doc):

```sh
mix docs
```

## License

Copyright 2025 Altenwald. Released under the [MIT License](COPYING).
