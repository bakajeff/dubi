defmodule Dubi.Voting do
  @moduledoc """
  The Voting context.
  """

  import Ecto.Query, warn: false
  alias Dubi.Repo

  alias Dubi.Voting.{Option, Poll, Vote}

  @max_votes_per_ip 5

  @doc """
  Gets a single poll with its options.

  Raises `Ecto.NoResultsError` if the Poll does not exist.

  ## Examples

      iex> get_poll!(123)
      %Poll{}

      iex> get_poll!(456)
      ** (Ecto.NoResultsError)

  """
  def get_poll!(id), do: Poll |> Repo.get!(id) |> preload_options()

  @doc """
  Gets a single poll by slug with its options.

  Raises `Ecto.NoResultsError` if the Poll does not exist.
  """
  def get_poll_by_slug!(slug) do
    Poll
    |> Repo.get_by!(slug: slug)
    |> preload_options()
  end

  defp preload_options(poll) do
    Repo.preload(poll, options: from(o in Option, order_by: o.id))
  end

  @doc """
  Creates a poll and its nested options.

  ## Examples

      iex> create_poll(%{field: value})
      {:ok, %Poll{}}

      iex> create_poll(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_poll(attrs) do
    %Poll{}
    |> Poll.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking poll changes.

  ## Examples

      iex> change_poll(poll)
      %Ecto.Changeset{data: %Poll{}}

  """
  def change_poll(%Poll{} = poll, attrs \\ %{}) do
    Poll.changeset(poll, attrs)
  end

  @doc """
  Subscribes the caller to updates of the given poll.

  Subscribers receive `{:poll_updated, %Poll{}}` whenever a vote is recorded.
  """
  def subscribe(%Poll{id: poll_id}) do
    Phoenix.PubSub.subscribe(Dubi.PubSub, topic(poll_id))
  end

  defp broadcast_poll_update(%Poll{} = poll) do
    Phoenix.PubSub.broadcast(Dubi.PubSub, topic(poll.id), {:poll_updated, poll})
  end

  defp topic(poll_id), do: "poll:#{poll_id}"

  @doc """
  Returns whether the given voter token has already voted on the poll.
  """
  def voted?(_poll_id, nil), do: false

  def voted?(poll_id, voter_token) do
    Vote
    |> where([v], v.poll_id == ^poll_id and v.voter_token == ^voter_token)
    |> Repo.exists?()
  end

  @doc """
  Records a vote for the given option.

  Duplicate votes are prevented with a unique constraint on
  `(poll_id, voter_token)`. When an `ip_hash` is given, at most
  #{@max_votes_per_ip} votes per poll are accepted from it, which slows down
  anyone clearing cookies to vote again while still letting people who
  share a network (homes, offices, mobile carriers) vote.
  """
  def vote(option_id, voter_token, ip_hash \\ nil)

  def vote(_option_id, nil, _ip_hash), do: {:error, :missing_voter_token}

  def vote(option_id, voter_token, ip_hash) do
    option_id
    |> record_vote(voter_token, ip_hash)
    |> tap(fn
      {:ok, poll} -> broadcast_poll_update(poll)
      _error -> :ok
    end)
  end

  defp record_vote(option_id, voter_token, ip_hash) do
    Repo.transact(fn ->
      with {:ok, option} <- fetch_option(option_id),
           :ok <- check_ip_limit(option.poll_id, ip_hash),
           {:ok, _vote} <- insert_vote(option, voter_token, ip_hash) do
        {1, _} =
          from(o in Option, where: o.id == ^option.id)
          |> Repo.update_all(inc: [votes: 1])

        {:ok, get_poll!(option.poll_id)}
      else
        {:error, reason} -> Repo.rollback(reason)
      end
    end)
  end

  defp fetch_option(option_id) do
    case Repo.get(Option, option_id) do
      nil -> {:error, :option_not_found}
      option -> {:ok, option}
    end
  end

  defp check_ip_limit(_poll_id, nil), do: :ok

  defp check_ip_limit(poll_id, ip_hash) do
    count =
      Vote
      |> where([v], v.poll_id == ^poll_id and v.ip_hash == ^ip_hash)
      |> Repo.aggregate(:count)

    if count < @max_votes_per_ip, do: :ok, else: {:error, :ip_limit_reached}
  end

  defp insert_vote(option, voter_token, ip_hash) do
    %Vote{}
    |> Vote.changeset(%{
      poll_id: option.poll_id,
      option_id: option.id,
      voter_token: voter_token,
      ip_hash: ip_hash
    })
    |> Repo.insert()
    |> case do
      {:ok, vote} -> {:ok, vote}
      {:error, _changeset} -> {:error, :already_voted}
    end
  end
end
