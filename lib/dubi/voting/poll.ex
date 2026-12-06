defmodule Dubi.Voting.Poll do
  use Ecto.Schema
  import Ecto.Changeset

  schema "polls" do
    field :question, :string
    field :slug, :string
    has_many :options, Dubi.Voting.Option, on_replace: :delete

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(poll, attrs) do
    poll
    |> cast(attrs, [:question])
    |> validate_required([:question])
    |> cast_assoc(:options,
      with: &Dubi.Voting.Option.changeset/2,
      sort_param: :options_sort,
      drop_param: :options_drop
    )
    |> validate_options_count()
    |> generate_slug()
    |> unique_constraint(:slug)
  end

  @min_options 2

  defp validate_options_count(changeset) do
    count =
      changeset
      |> get_assoc(:options)
      |> Enum.count(&(&1.action not in [:replace, :delete]))

    if count < @min_options do
      add_error(changeset, :options, "Please provide at least two options")
    else
      changeset
    end
  end

  defp generate_slug(%Ecto.Changeset{valid?: true} = changeset) do
    slug = :crypto.strong_rand_bytes(6) |> Base.url_encode64(padding: false)
    put_change(changeset, :slug, slug)
  end

  defp generate_slug(changeset), do: changeset
end
