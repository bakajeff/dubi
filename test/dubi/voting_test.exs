defmodule Dubi.VotingTest do
  use Dubi.DataCase

  alias Dubi.Voting

  describe "polls" do
    alias Dubi.Voting.Poll

    import Dubi.VotingFixtures

    @invalid_attrs %{question: nil, options: []}

    test "get_poll!/1 returns the poll with given id" do
      poll = poll_fixture()
      assert Voting.get_poll!(poll.id) == poll
    end

    test "get_poll_by_slug!/1 returns the poll with given slug" do
      poll = poll_fixture()
      assert Voting.get_poll_by_slug!(poll.slug) == poll
    end

    test "get_poll_by_slug!/1 raises for an unknown slug" do
      assert_raise Ecto.NoResultsError, fn -> Voting.get_poll_by_slug!("unknown") end
    end

    test "create_poll/1 with valid data creates a poll" do
      valid_attrs = %{
        question: "some question",
        options: [
          %{label: "first option"},
          %{label: "second option"}
        ]
      }

      assert {:ok, %Poll{} = poll} = Voting.create_poll(valid_attrs)
      assert poll.question == "some question"
      assert is_binary(poll.slug)
      assert length(poll.options) == 2
    end

    test "create_poll/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Voting.create_poll(@invalid_attrs)
    end

    test "create_poll/1 requires at least two options" do
      attrs = %{question: "some question", options: [%{label: "only option"}]}

      assert {:error, changeset} = Voting.create_poll(attrs)
      assert "Please provide at least two options" in errors_on(changeset).options
    end

    test "create_poll/1 does not count dropped options" do
      attrs = %{
        "question" => "some question",
        "options" => %{"0" => %{"label" => "first"}, "1" => %{"label" => "second"}},
        "options_drop" => ["1"]
      }

      assert {:error, changeset} = Voting.create_poll(attrs)
      assert "Please provide at least two options" in errors_on(changeset).options
    end

    test "change_poll/1 returns a poll changeset" do
      poll = poll_fixture()
      assert %Ecto.Changeset{} = Voting.change_poll(poll)
    end

    test "vote/2 records a vote and returns the updated poll" do
      poll = poll_fixture()
      option = hd(poll.options)
      voter_token = "test-token-123"

      assert {:ok, updated_poll} = Voting.vote(option.id, voter_token)

      updated_option = Enum.find(updated_poll.options, &(&1.id == option.id))
      assert updated_poll.id == poll.id
      assert updated_option.votes == option.votes + 1
    end

    test "vote/2 prevents duplicate voting with the same voter token" do
      poll = poll_fixture()
      option = hd(poll.options)
      voter_token = "test-token-456"

      assert {:ok, _updated_poll} = Voting.vote(option.id, voter_token)
      assert {:error, :already_voted} = Voting.vote(option.id, voter_token)
    end

    test "vote/2 allows different voter tokens to vote on the same poll" do
      poll = poll_fixture()
      option1 = hd(poll.options)
      option2 = List.last(poll.options)

      assert {:ok, _poll_after_first} = Voting.vote(option1.id, "token-a")
      assert {:ok, poll_after_second} = Voting.vote(option2.id, "token-b")

      updated_option1 = Enum.find(poll_after_second.options, &(&1.id == option1.id))
      updated_option2 = Enum.find(poll_after_second.options, &(&1.id == option2.id))
      assert updated_option1.votes == option1.votes + 1
      assert updated_option2.votes == option2.votes + 1
    end

    test "voted?/2 tells whether a voter token has voted on the poll" do
      poll = poll_fixture()
      other_poll = poll_fixture()

      refute Voting.voted?(poll.id, "token-c")
      refute Voting.voted?(poll.id, nil)

      assert {:ok, _poll} = Voting.vote(hd(poll.options).id, "token-c")

      assert Voting.voted?(poll.id, "token-c")
      refute Voting.voted?(other_poll.id, "token-c")
    end

    test "vote/3 limits the number of votes from the same ip on a poll" do
      poll = poll_fixture()
      option = hd(poll.options)

      for n <- 1..5 do
        assert {:ok, _poll} = Voting.vote(option.id, "ip-token-#{n}", "same-ip")
      end

      assert {:error, :ip_limit_reached} = Voting.vote(option.id, "ip-token-6", "same-ip")
      assert {:ok, _poll} = Voting.vote(option.id, "ip-token-7", "other-ip")

      updated_option = Enum.find(Voting.get_poll!(poll.id).options, &(&1.id == option.id))
      assert updated_option.votes == 6
    end

    test "vote/3 counts the ip limit per poll" do
      poll = poll_fixture()
      other_poll = poll_fixture()

      for n <- 1..5 do
        assert {:ok, _poll} = Voting.vote(hd(poll.options).id, "token-#{n}", "same-ip")
      end

      assert {:ok, _poll} = Voting.vote(hd(other_poll.options).id, "token-1", "same-ip")
    end

    test "subscribe/1 notifies subscribers when a vote is recorded" do
      poll = poll_fixture()
      option = hd(poll.options)
      Voting.subscribe(poll)

      assert {:ok, _poll} = Voting.vote(option.id, "pubsub-token")

      assert_receive {:poll_updated, %Poll{id: poll_id, options: options}}
      assert poll_id == poll.id
      assert Enum.find(options, &(&1.id == option.id)).votes == 1
    end

    test "subscribe/1 does not notify when a vote is rejected" do
      poll = poll_fixture()
      option = hd(poll.options)
      assert {:ok, _poll} = Voting.vote(option.id, "pubsub-token")

      Voting.subscribe(poll)
      assert {:error, :already_voted} = Voting.vote(option.id, "pubsub-token")

      refute_receive {:poll_updated, _poll}
    end

    test "vote/2 returns error without a voter token" do
      poll = poll_fixture()
      assert {:error, :missing_voter_token} = Voting.vote(hd(poll.options).id, nil)
    end

    test "vote/2 returns error for a missing option" do
      assert {:error, :option_not_found} = Voting.vote(-1, "some-token")
    end
  end
end
