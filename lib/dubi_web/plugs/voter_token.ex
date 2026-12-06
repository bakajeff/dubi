defmodule DubiWeb.Plugs.VoterToken do
  @moduledoc """
  Identifies an anonymous voter across visits.

  The token is generated on the server and kept in a signed, HTTP-only
  cookie, so client-side code can neither read nor forge it. It is copied
  into the session so LiveViews can read it on mount.
  """

  import Plug.Conn

  @cookie "_dubi_voter"
  @max_age 60 * 60 * 24 * 365

  def init(opts), do: opts

  def call(conn, _opts) do
    conn = fetch_cookies(conn, signed: [@cookie])

    case conn.cookies[@cookie] do
      token when is_binary(token) ->
        put_session(conn, :voter_token, token)

      _ ->
        token = generate_token()

        conn
        |> put_resp_cookie(@cookie, token,
          sign: true,
          max_age: @max_age,
          http_only: true,
          same_site: "Lax",
          secure: conn.scheme == :https
        )
        |> put_session(:voter_token, token)
    end
  end

  defp generate_token do
    :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
  end
end
