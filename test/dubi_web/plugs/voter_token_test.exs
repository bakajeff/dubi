defmodule DubiWeb.Plugs.VoterTokenTest do
  use DubiWeb.ConnCase, async: true

  test "issues a signed voter cookie and stores the token in the session", %{conn: conn} do
    conn = get(conn, ~p"/")

    assert %{"_dubi_voter" => %{value: signed, http_only: true}} = conn.resp_cookies
    assert is_binary(signed)

    token = get_session(conn, :voter_token)
    assert is_binary(token)
    refute signed == token
  end

  test "keeps the same token across requests", %{conn: conn} do
    conn = get(conn, ~p"/")
    token = get_session(conn, :voter_token)

    conn = conn |> recycle() |> get(~p"/")

    assert get_session(conn, :voter_token) == token
    refute Map.has_key?(conn.resp_cookies, "_dubi_voter")
  end

  test "ignores a tampered cookie and issues a new token", %{conn: conn} do
    conn =
      conn
      |> put_req_cookie("_dubi_voter", "forged-token")
      |> get(~p"/")

    token = get_session(conn, :voter_token)
    assert is_binary(token)
    refute token == "forged-token"
    assert Map.has_key?(conn.resp_cookies, "_dubi_voter")
  end
end
