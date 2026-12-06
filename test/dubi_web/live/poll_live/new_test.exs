defmodule DubiWeb.PollLive.NewTest do
  use DubiWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "renders the form with two options", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/polls/new")

    assert has_element?(view, "#poll-form")
    assert has_element?(view, "#remove-option-0")
    assert has_element?(view, "#remove-option-1")
    refute has_element?(view, "#remove-option-2")
  end

  # The add and remove buttons dispatch a form change on the client,
  # sending their name and value along with the form params.
  defp change_options(view, labels, extra) do
    options =
      labels
      |> Enum.with_index()
      |> Map.new(fn {label, index} -> {to_string(index), %{"label" => label}} end)

    sort = Enum.map(0..(length(labels) - 1), &to_string/1)

    render_change(view, "validate", %{
      "poll" =>
        Map.merge(
          %{"question" => "Tabs or spaces?", "options" => options, "options_sort" => sort},
          extra
        )
    })
  end

  test "adds and removes options", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/polls/new")

    assert view
           |> element("#add-option[name='poll[options_sort][]'][value=new]")
           |> has_element?()

    change_options(view, ["Tabs", "Spaces"], %{"options_sort" => ["0", "1", "new"]})
    assert has_element?(view, "#remove-option-2")

    assert view
           |> element("#remove-option-2[name='poll[options_drop][]'][value='2']")
           |> has_element?()

    change_options(view, ["Tabs", "Spaces", ""], %{"options_drop" => ["2"]})
    refute has_element?(view, "#remove-option-2")
    assert has_element?(view, "#remove-option-1")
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

  test "shows an error when fewer than two options remain", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/polls/new")

    refute has_element?(view, "#poll-options-errors p")

    change_options(view, ["Tabs", "Spaces"], %{"options_drop" => ["1"]})

    assert has_element?(view, "#poll-options-errors p")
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
