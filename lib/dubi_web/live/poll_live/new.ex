defmodule DubiWeb.PollLive.New do
  use DubiWeb, :live_view
  alias Dubi.Voting
  alias Dubi.Voting.{Poll, Option}

  def mount(_params, _session, socket) do
    {:ok, assign_form(socket, new_poll_changeset())}
  end

  def handle_event("validate", %{"poll" => poll_params}, socket) do
    changeset =
      %Poll{}
      |> Voting.change_poll(poll_params)
      |> Map.put(:action, :validate)

    {:noreply, assign_form(socket, changeset)}
  end

  def handle_event("save", %{"poll" => poll_params}, socket) do
    case Voting.create_poll(poll_params) do
      {:ok, poll} ->
        {:noreply, push_navigate(socket, to: ~p"/polls/#{poll.slug}")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign_form(socket, changeset)}
    end
  end

  defp new_poll_changeset do
    Voting.change_poll(%Poll{
      options: [
        %Option{label: ""},
        %Option{label: ""}
      ]
    })
  end

  defp assign_form(socket, changeset) do
    assign(socket, form: to_form(changeset))
  end
end
