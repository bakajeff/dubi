defmodule DubiWeb.PollLive.Show do
  use DubiWeb, :live_view
  import DubiWeb.PollComponents
  alias Dubi.Voting
  alias Phoenix.Socket

  def mount(%{"slug" => slug}, session, socket) do
    poll = Voting.get_poll_by_slug!(slug)

    if connected?(socket), do: DubiWeb.Endpoint.subscribe("poll:#{slug}")

    voter_token = session["voter_token"]

    {:ok,
     assign(socket,
       poll: poll,
       slug: slug,
       voter_token: voter_token,
       ip_hash: DubiWeb.ClientIP.hash(socket),
       already_voted: Voting.voted?(poll.id, voter_token),
       vote_form: to_form(%{}, as: :vote)
     )}
  rescue
    Ecto.NoResultsError ->
      {:ok, assign(socket, error: :not_found)}
  end

  def handle_params(_params, _uri, socket) do
    if socket.assigns[:error] do
      {:noreply, socket}
    else
      voted = socket.assigns.live_action == :results or socket.assigns.already_voted

      {:noreply, assign(socket, voted: voted)}
    end
  end

  def handle_event("vote", %{"vote" => %{"option_id" => option_id}}, socket) do
    case Voting.vote(option_id, socket.assigns.voter_token, socket.assigns.ip_hash) do
      {:ok, poll} ->
        DubiWeb.Endpoint.broadcast("poll:#{poll.slug}", "vote_updated", %{
          options: Enum.map(poll.options, &%{id: &1.id, votes: &1.votes})
        })

        {:noreply, assign(socket, poll: poll, voted: true, already_voted: true)}

      {:error, :already_voted} ->
        {:noreply,
         socket
         |> assign(
           poll: Voting.get_poll!(socket.assigns.poll.id),
           voted: true,
           already_voted: true
         )
         |> put_flash(:error, "You have already voted on this poll")}

      {:error, :ip_limit_reached} ->
        {:noreply, put_flash(socket, :error, "Too many votes from your network on this poll")}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Could not register vote, please try again")}
    end
  end

  def handle_info(
        %Socket.Broadcast{event: "vote_updated", payload: %{options: options}},
        socket
      ) do
    updated_options =
      Enum.map(socket.assigns.poll.options, fn option ->
        case Enum.find(options, &(&1.id == option.id)) do
          nil -> option
          updated -> %{option | votes: updated.votes}
        end
      end)

    {:noreply, assign(socket, poll: %{socket.assigns.poll | options: updated_options})}
  end
end
