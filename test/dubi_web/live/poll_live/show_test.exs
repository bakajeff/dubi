defmodule DubiWeb.PollLive.ShowTest do
  use DubiWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import Dubi.VotingFixtures

  setup do
    %{poll: poll_fixture()}
  end

  defp vote(view, option) do
    view
    |> form("#poll-vote-form", vote: %{option_id: option.id})
    |> render_submit()
  end

  test "renders the vote form", %{conn: conn, poll: poll} do
    {:ok, view, _html} = live(conn, ~p"/polls/#{poll.slug}")

    assert has_element?(view, "#poll-question")
    assert has_element?(view, "#poll-vote-form")

    for option <- poll.options do
      assert has_element?(view, "#poll-option-#{option.id}")
    end
  end

  test "responds with not found for an unknown slug", %{conn: conn} do
    assert_error_sent 404, fn -> get(conn, ~p"/polls/unknown") end
  end

  test "shows the results after voting", %{conn: conn, poll: poll} do
    {:ok, view, _html} = live(conn, ~p"/polls/#{poll.slug}")

    vote(view, hd(poll.options))

    assert has_element?(view, "#poll-results")
    refute has_element?(view, "#poll-vote-form")
  end

  test "shows the results route without voting", %{conn: conn, poll: poll} do
    {:ok, view, _html} = live(conn, ~p"/polls/#{poll.slug}/results")

    assert has_element?(view, "#poll-results")
  end

  test "renders a share button with the poll link", %{conn: conn, poll: poll} do
    {:ok, view, _html} = live(conn, ~p"/polls/#{poll.slug}/results")

    assert has_element?(view, ~s(#share-poll[data-share-link="#{url(~p"/polls/#{poll.slug}")}"]))
  end

  test "shows the results to a returning voter", %{conn: conn, poll: poll} do
    conn = get(conn, ~p"/polls/#{poll.slug}")
    {:ok, view, _html} = live(conn)

    vote(view, hd(poll.options))

    {:ok, view, _html} = live(recycle(conn), ~p"/polls/#{poll.slug}")

    assert has_element?(view, "#poll-results")
    refute has_element?(view, "#poll-vote-form")
  end

  test "lets a different voter vote", %{conn: conn, poll: poll} do
    {:ok, view, _html} = live(conn, ~p"/polls/#{poll.slug}")
    vote(view, hd(poll.options))

    {:ok, other_view, _html} = live(build_conn(), ~p"/polls/#{poll.slug}")

    assert has_element?(other_view, "#poll-vote-form")
  end

  test "rejects votes over the limit from the same ip", %{poll: poll} do
    option = hd(poll.options)

    for _ <- 1..5 do
      {:ok, view, _html} = live(build_conn(), ~p"/polls/#{poll.slug}")
      vote(view, option)
      assert has_element?(view, "#poll-results")
    end

    {:ok, view, _html} = live(build_conn(), ~p"/polls/#{poll.slug}")
    vote(view, option)

    assert has_element?(view, "#poll-vote-form")
    refute has_element?(view, "#poll-results")
  end

  test "updates the results of other viewers in real time", %{conn: conn, poll: poll} do
    option = hd(poll.options)
    {:ok, watcher, _html} = live(conn, ~p"/polls/#{poll.slug}/results")

    {:ok, voter, _html} = live(build_conn(), ~p"/polls/#{poll.slug}")
    vote(voter, option)

    assert render(watcher) =~ "Total votes: 1"
  end
end
