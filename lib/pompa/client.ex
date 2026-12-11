defmodule Pompa.Client do
  @moduledoc """
  Let us perform a HTTP request to a SOAP server. If everything goes well
  we will get the correct response and this will be decoded as a map.
  """
  require Logger

  @doc """
  Performs an external request using the SOAP structure passed as parameter
  to the URL (in the first parameter).

  Supported options (passed straight through to `:httpc`):

  - `:headers` - extra HTTP headers as `[{name, value}]` binaries.
  - `:http_opts` - keyword list passed as `http_opts` to `:httpc.request/4`
    (e.g. `timeout`, `connect_timeout`, `ssl`).
  - `:opts` - keyword list passed as `opts` to `:httpc.request/4`.
  """
  @spec request(url :: String.t(), Pompa.t(), keyword()) :: {:ok, map() | [term()]} | {:error, any()}
  def request(url, %Pompa{} = soap, opts \\ []) when is_binary(url) and is_list(opts) do
    url = to_charlist(url)

    action_headers =
      if soap.soap_action do
        [{~c"SOAPAction", to_charlist(soap.soap_action)}]
      else
        []
      end

    extra_headers =
      opts
      |> Keyword.get(:headers, [])
      |> Enum.map(fn {name, value} -> {to_charlist(name), to_charlist(value)} end)

    req_headers = action_headers ++ extra_headers
    content_type = ~c"text/xml; charset=utf-8"
    http_opts = Keyword.get(opts, :http_opts, [])
    httpc_opts = Keyword.get(opts, :opts, [])

    req_body =
      soap
      |> Proximal.to_xmlel()
      |> to_string()
      |> String.replace_prefix("", ~s|<?xml version="1.0" encoding="UTF-8"?>|)

    Logger.debug("request: #{req_body}")
    request = {url, req_headers, content_type, req_body}

    case :httpc.request(:post, request, http_opts, httpc_opts) do
      {:ok, {{~c"HTTP/" ++ _, 200, _reason}, _headers, resp_body}} ->
        {:ok, Pompa.Decode.decode(to_string(resp_body))}

      {:ok, {{~c"HTTP/" ++ _, 500, _reason}, _headers, resp_body}} ->
        decode_fault_or_http_error(500, resp_body)

      {:ok, {{~c"HTTP/" ++ _, status, _reason}, _headers, resp_body}} ->
        {:error, {:http_error, status, to_string(resp_body)}}

      {:error, _} = error ->
        error
    end
  end

  defp decode_fault_or_http_error(status, resp_body) do
    body = to_string(resp_body)

    try do
      {:error, Pompa.Decode.decode(body)}
    rescue
      _ -> {:error, {:http_error, status, body}}
    end
  end
end
