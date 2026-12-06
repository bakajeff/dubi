defmodule DubiWeb.ClientIP do
  @moduledoc """
  Resolves the client IP of a LiveView connection and turns it into an
  anonymous hash, so raw IP addresses are never stored.

  Behind a reverse proxy every connection comes from the proxy address.
  Set `config :dubi, :trust_forwarded_for, true` in that case to use the
  address the proxy appends to `x-forwarded-for` instead. Leave it off
  otherwise, as clients can send that header themselves.
  """

  import Phoenix.LiveView, only: [get_connect_info: 2]

  @doc """
  Returns the hashed client IP, or `nil` when it is unknown.

  Must be called during `mount/3`.
  """
  def hash(socket) do
    case ip(socket) do
      nil -> nil
      ip -> hash_ip(ip)
    end
  end

  defp ip(socket) do
    forwarded_ip(socket) || peer_ip(socket)
  end

  defp forwarded_ip(socket) do
    with true <- Application.get_env(:dubi, :trust_forwarded_for, false),
         headers when is_list(headers) <- get_connect_info(socket, :x_headers),
         {_, value} <- List.keyfind(headers, "x-forwarded-for", 0) do
      value
      |> String.split(",")
      |> List.last()
      |> String.trim()
    else
      _ -> nil
    end
  end

  defp peer_ip(socket) do
    case get_connect_info(socket, :peer_data) do
      %{address: address} -> address |> :inet.ntoa() |> to_string()
      _ -> nil
    end
  end

  defp hash_ip(ip) do
    secret = DubiWeb.Endpoint.config(:secret_key_base)

    :crypto.mac(:hmac, :sha256, secret, "voter-ip:" <> ip)
    |> Base.url_encode64(padding: false)
  end
end
