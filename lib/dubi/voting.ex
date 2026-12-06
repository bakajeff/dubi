defmodule Dubi.Voting do
  @moduledoc """
  The Voting context.
  """

  import Ecto.Query, warn: false
  alias Dubi.Repo

  alias Dubi.Voting.{Option, Poll, Vote}

  @doc """
  Gets a single poll with its options.

  Raises `Ecto.NoResultsError` if the Poll does not exist.

  ## Examples

      iex> get_poll!(123)
      %Poll{}

      iex> get_poll!(456)
      ** (Ecto.NoResultsError)

  """
  def get_poll!(id), do: Repo.get!(Poll, id) |> Repo.preload(:options)

  @doc """
  Gets a single poll by slug with its options.

  Raises `Ecto.NoResultsError` if the Poll does not exist.
  """
  def get_poll_by_slug!(slug) do
    Poll
    |> Repo.get_by!(slug: slug)
    |> Repo.preload(:options)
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
  Returns whether the given voter token has already voted on the poll.
  """
  def voted?(_poll_id, nil), do: false

  def voted?(poll_id, voter_token) do
    Vote
    |> where([v], v.poll_id == ^poll_id and v.voter_token == ^voter_token)
    |> Repo.exists?()
  end

  @doc """
  Records a vote for the given option, preventing duplicate voting
  via a unique constraint on (poll_id, voter_token).
  """
  def vote(_option_id, nil), do: {:error, :missing_voter_token}

  def vote(option_id, voter_token) do
    Repo.transact(fn ->
      case Repo.get(Option, option_id) do
        nil ->
          Repo.rollback(:option_not_found)

        option ->
          case Repo.insert(
                 Vote.changeset(%Vote{}, %{
                   poll_id: option.poll_id,
                   option_id: option_id,
                   voter_token: voter_token
                 })
               ) do
            {:ok, _vote} ->
              {1, _} =
                from(o in Option, where: o.id == ^option_id)
                |> Repo.update_all(inc: [votes: 1])

              {:ok, get_poll!(option.poll_id)}

            {:error, _changeset} ->
              Repo.rollback(:already_voted)
          end
      end
    end)
  end
end
