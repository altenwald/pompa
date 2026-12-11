defmodule Pompa.ClientTest do
  use ExUnit.Case, async: true

  defp start_mock_server(status_line, body) do
    {:ok, listen} = :gen_tcp.listen(0, [:binary, active: false, reuseaddr: true])
    {:ok, port} = :inet.port(listen)
    parent = self()

    spawn_link(fn ->
      {:ok, sock} = :gen_tcp.accept(listen)
      {:ok, req} = :gen_tcp.recv(sock, 0, 1_000)
      send(parent, {:received_request, req})

      response =
        "#{status_line}\r\n" <>
          "Content-Type: text/xml; charset=utf-8\r\n" <>
          "Content-Length: #{byte_size(body)}\r\n" <>
          "Connection: close\r\n\r\n" <>
          body

      :ok = :gen_tcp.send(sock, response)
      :gen_tcp.close(sock)
      :gen_tcp.close(listen)
    end)

    "http://127.0.0.1:#{port}/soap"
  end

  test "request/3 decodes 200 OK SOAP response and forwards headers and http_opts" do
    body = """
    <SOAP-ENV:Envelope xmlns:SOAP-ENV="http://schemas.xmlsoap.org/soap/envelope/"
                       xmlns:ns1="urn:DRS"
                       xmlns:xsd="http://www.w3.org/2001/XMLSchema">
      <SOAP-ENV:Body>
        <ns1:sessionOpenResponse>
          <IDSession xsi:type="xsd:string">1234abc</IDSession>
        </ns1:sessionOpenResponse>
      </SOAP-ENV:Body>
    </SOAP-ENV:Envelope>
    """

    url = start_mock_server("HTTP/1.1 200 OK", body)

    soap =
      Pompa.new("sessionOpen", [], "urn:DRS")
      |> Pompa.set_soap_action("urn:DRS#sessionOpen")

    assert {:ok, %{"IDSession" => "1234abc"}} =
             Pompa.Client.request(url, soap,
               headers: [{"X-Trace-Id", "trace-1"}],
               http_opts: [timeout: 5_000]
             )

    assert_receive {:received_request, raw_req}
    assert String.downcase(raw_req) =~ "soapaction: urn:drs#sessionopen"
    assert String.downcase(raw_req) =~ "x-trace-id: trace-1"
  end

  test "request/3 decodes 500 SOAP Fault" do
    body = """
    <SOAP-ENV:Envelope xmlns:SOAP-ENV="http://schemas.xmlsoap.org/soap/envelope/">
      <SOAP-ENV:Body>
        <SOAP-ENV:Fault>
          <faultcode>E13</faultcode>
          <faultstring>Invalid value</faultstring>
        </SOAP-ENV:Fault>
      </SOAP-ENV:Body>
    </SOAP-ENV:Envelope>
    """

    url = start_mock_server("HTTP/1.1 500 Internal Server Error", body)
    soap = Pompa.new("check", [], "urn:DRS")

    assert {:error, %{"faultcode" => "E13", "faultstring" => "Invalid value"}} =
             Pompa.Client.request(url, soap)
  end

  test "request/3 returns http_error tuple on non-200/500 responses" do
    url = start_mock_server("HTTP/1.1 503 Service Unavailable", "Service Unavailable")
    soap = Pompa.new("check", [], "urn:DRS")

    assert {:error, {:http_error, 503, "Service Unavailable"}} =
             Pompa.Client.request(url, soap)
  end
end
