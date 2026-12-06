defmodule DubiWeb.Poll.NewTest do
  use DubiWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "renders the form with two options", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/polls/new")

    assert has_element?(view, "#poll-form")
    assert has_element?(view, "#remove-option-0")
    assert has_element?(view, "#remove-option-1")
    refute has_element?(view, "#remove-option-2")
  end

  test "adds and removes options", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/polls/new")

    view |> element("#add-option") |> render_click()
    assert has_element?(view, "#remove-option-2")

    view |> element("#remove-option-2") |> render_click()
    refute has_element?(view, "#remove-option-2")
  end

  test "creates a poll and redirects to it", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/polls/new")

    {:ok, show, _html} =
      view
      |> form("#poll-form",
        poll: %{
          question: "Tabs or spaces?",
          options: %{"0" => %{label: "Tabs"}, "1" => %{label: "Spaces"}}
        }
      )
      |> render_submit()
      |> follow_redirect(conn)

    assert has_element?(show, "#poll-vote-form")
  end

  test "keeps the form when the question is missing", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/polls/new")

    view
    |> form("#poll-form",
      poll: %{
        question: "",
        options: %{"0" => %{label: "Tabs"}, "1" => %{label: "Spaces"}}
      }
    )
    |> render_submit()

    assert has_element?(view, "#poll-form")
  end
end
