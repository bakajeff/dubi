defmodule DubiWeb.PollLive.Show do
  use DubiWeb, :live_view
  import DubiWeb.PollComponents
  alias Dubi.Voting

  def mount(%{"slug" => slug}, session, socket) do
    poll = Voting.get_poll_by_slug!(slug)
    voter_token = session["voter_token"]

    if connected?(socket), do: Voting.subscribe(poll)

    {:ok,
     assign(socket,
       poll: poll,
       voter_token: voter_token,
       ip_hash: DubiWeb.ClientIP.hash(socket),
       already_voted: Voting.voted?(poll.id, voter_token),
       vote_form: to_form(%{}, as: :vote)
     )}
  end

  def handle_params(_params, _uri, socket) do
    show_results = socket.assigns.live_action == :results or socket.assigns.already_voted

    {:noreply, assign(socket, show_results: show_results)}
  end

  def handle_event("vote", %{"vote" => %{"option_id" => option_id}}, socket) do
    %{voter_token: voter_token, ip_hash: ip_hash} = socket.assigns

    case Voting.vote(option_id, voter_token, ip_hash) do
      {:ok, poll} ->
        {:noreply, socket |> assign(poll: poll) |> mark_voted()}

      {:error, :already_voted} ->
        {:noreply,
         socket
         |> assign(poll: Voting.get_poll!(socket.assigns.poll.id))
         |> mark_voted()
         |> put_flash(:error, "You have already voted on this poll")}

      {:error, :ip_limit_reached} ->
        {:noreply, put_flash(socket, :error, "Too many votes from your network on this poll")}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Could not register vote, please try again")}
    end
  end

  def handle_info({:poll_updated, poll}, socket) do
    {:noreply, assign(socket, poll: poll)}
  end

  defp mark_voted(socket) do
    assign(socket, already_voted: true, show_results: true)
  end
end
