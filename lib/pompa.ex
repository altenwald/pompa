defmodule Pompa do
  @moduledoc """
  SOAP data structure letting us to create a function for performing a call.
  See `new/1`, `new/2`, and `new/3` for further details.
  """

  @typedoc """
  The information required to create the XML representation for a SOAP remote
  call. It's composed of:

  - `namespaces` a map containing the handler as key and the URL for the
    namespace as the value.
  - `encoding_style` is the style for encoding the SOAP message.
  - `method_namespace` is the namespace for the current call.
  - `method` is the method name.
  - `soap_action` is the SOAPAction header.
  - `headers` is the list of SOAP header elements to include inside
    `<soap-env:Header>`.
  - `arguments` is the list of arguments to be encoded to be sent
    as part of the SOAP call.
  """
  @type t() :: %__MODULE__{
          namespaces: %{namespace_name() => namespace_uri()},
          encoding_style: namespace_uri(),
          method_namespace: namespace_name() | nil,
          method: method_name() | nil,
          soap_action: soap_action() | nil,
          headers: [header()],
          arguments: [argument()]
        }

  @type namespace_name() :: String.t()
  @type namespace_uri() :: String.t()
  @type method_name() :: String.t()
  @type soap_action() :: String.t()
  @type argument_name() :: String.t()
  @type header() :: struct() | {argument_name(), argument() | [argument()] | struct()}
  @type argument() ::
          String.t() | number() | boolean() | {argument_name(), argument() | [argument()]}

  defstruct namespaces: %{},
            encoding_style: "http://schemas.xmlsoap.org/soap/encoding/",
            method_namespace: nil,
            method: nil,
            soap_action: nil,
            headers: [],
            arguments: []

  @doc """
  Creates a new SOAP call method. It's creating the structure that we could
  use to generate a XML SOAP call.
  """
  @spec new(method_name(), [argument()], namespace_uri() | nil) :: t()
  def new(method_name, arguments \\ [], namespace_uri \\ nil) do
    %__MODULE__{method: method_name, arguments: arguments, method_namespace: namespace_uri}
  end

  @doc """
  Change the encoding style. Note that at the moment we cannot use a different
  encoding style than `http://schemas.xmlsoap.org/soap/encoding/`.
  """
  @spec set_encoding_style(t(), namespace_uri()) :: t()
  def set_encoding_style(%__MODULE__{} = soap, encoding_style) when is_binary(encoding_style) do
    %__MODULE__{soap | encoding_style: encoding_style}
  end

  @doc """
  Set the SOAPAction header. Note that this is an optional data and it's not
  compulsory to be filled.
  """
  @spec set_soap_action(t(), soap_action()) :: t()
  def set_soap_action(%__MODULE__{} = soap, soap_action) when is_binary(soap_action) do
    %__MODULE__{soap | soap_action: soap_action}
  end

  @doc """
  It's adding a new namespace given the name and the URI to be added to the
  namespaces map.
  """
  @spec put_namespace(t(), namespace_name(), namespace_uri()) :: t()
  def put_namespace(%__MODULE__{} = soap, name, uri) do
    %__MODULE__{soap | namespaces: Map.put(soap.namespaces, name, uri)}
  end

  @doc """
  Adds a SOAP header element (`%Proximal.Xmlel{}` or `{name, value}` tuple,
  including structs implementing `Pompa.Argument`) to `<soap-env:Header>`.
  """
  @spec put_header(t(), header()) :: t()
  def put_header(%__MODULE__{} = soap, %Proximal.Xmlel{} = header) do
    %__MODULE__{soap | headers: soap.headers ++ [header]}
  end

  def put_header(%__MODULE__{} = soap, {name, _value} = header) when is_binary(name) do
    %__MODULE__{soap | headers: soap.headers ++ [header]}
  end

  defimpl Proximal, for: __MODULE__ do
    alias Proximal.Xmlel

    def to_xmlel(%Pompa{} = soap) do
      default_ns = %{
        "soap-env" => "http://schemas.xmlsoap.org/soap/envelope/",
        "soap-enc" => "http://schemas.xmlsoap.org/soap/encoding/",
        "xsi" => "http://www.w3.org/2001/XMLSchema-instance",
        "xsd" => "http://www.w3.org/2001/XMLSchema"
      }

      # Collect any extra xmlns a Pompa.Argument implementation needs.
      argument_ns = collect_namespaces(soap.headers ++ soap.arguments)
      namespaces = default_ns |> Map.merge(argument_ns) |> Map.merge(soap.namespaces)
      arguments = arguments_to_xmlel(soap.arguments)

      attrs =
        namespaces
        |> Map.new(fn {ns, uri} -> {"xmlns:#{ns}", uri} end)
        |> Map.put("soap-env:encodingStyle", soap.encoding_style)

      {attrs, method_el} =
        if ns = soap.method_namespace do
          {Map.put(attrs, "xmlns:m", ns), Xmlel.new("m:#{soap.method}", %{}, arguments)}
        else
          {attrs, Xmlel.new(soap.method, %{}, arguments)}
        end

      body_el = Xmlel.new("soap-env:Body", %{}, [method_el])

      envelope_children =
        case soap.headers do
          [] -> [body_el]
          headers -> [Xmlel.new("soap-env:Header", %{}, headers_to_xmlel(headers)), body_el]
        end

      Xmlel.new("soap-env:Envelope", attrs, envelope_children)
    end

    defp headers_to_xmlel([]), do: []

    defp headers_to_xmlel([%Xmlel{} = header | rest]) do
      [header | headers_to_xmlel(rest)]
    end

    defp headers_to_xmlel([header | rest]) do
      arguments_to_xmlel([header]) ++ headers_to_xmlel(rest)
    end

    defp collect_namespaces(arguments) do
      Enum.reduce(arguments, %{}, fn argument, acc ->
        Map.merge(acc, argument_namespaces(argument))
      end)
    end

    defp argument_namespaces({_name, value}), do: argument_namespaces(value)
    defp argument_namespaces(value) when is_list(value), do: collect_namespaces(value)
    defp argument_namespaces(value) when is_struct(value), do: Pompa.Argument.namespaces(value)
    defp argument_namespaces(_value), do: %{}

    defp arguments_to_xmlel([]), do: []

    defp arguments_to_xmlel([{name, value} | rest]) when is_list(value) do
      [Xmlel.new(name, %{}, arguments_to_xmlel(value)) | arguments_to_xmlel(rest)]
    end

    defp arguments_to_xmlel([{name, value} | rest]) when is_integer(value) do
      [Xmlel.new(name, %{"xsi:type" => "xsd:int"}, [to_string(value)]) | arguments_to_xmlel(rest)]
    end

    defp arguments_to_xmlel([{name, value} | rest]) when is_float(value) do
      [Xmlel.new(name, %{"xsi:type" => "xsd:double"}, [to_string(value)]) | arguments_to_xmlel(rest)]
    end

    defp arguments_to_xmlel([{name, value} | rest]) when is_struct(value, Decimal) do
      [Xmlel.new(name, %{"xsi:type" => "xsd:decimal"}, [to_string(value)]) | arguments_to_xmlel(rest)]
    end

    # Any other struct is encoded through the Pompa.Argument protocol.
    defp arguments_to_xmlel([{name, value} | rest]) when is_struct(value) do
      [Pompa.Argument.to_xmlel(value, name) | arguments_to_xmlel(rest)]
    end

    defp arguments_to_xmlel([{name, value} | rest]) do
      [
        Xmlel.new(name, %{"xsi:type" => "xsd:string"}, [to_string(value)])
        | arguments_to_xmlel(rest)
      ]
    end

    defp arguments_to_xmlel([value | rest]) when is_integer(value) do
      [
        Xmlel.new("Item", %{"xsi:type" => "xsd:int"}, [to_string(value)])
        | arguments_to_xmlel(rest)
      ]
    end

    defp arguments_to_xmlel([value | rest]) when not is_map(value) and not is_list(value) do
      [
        Xmlel.new("Item", %{"xsi:type" => "xsd:string"}, [to_string(value)])
        | arguments_to_xmlel(rest)
      ]
    end

    defp arguments_to_xmlel([values | rest]) when is_list(values) do
      [Xmlel.new("Item", %{}, arguments_to_xmlel(values)) | arguments_to_xmlel(rest)]
    end
  end
end
