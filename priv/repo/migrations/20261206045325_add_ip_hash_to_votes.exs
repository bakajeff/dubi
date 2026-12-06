defmodule Dubi.Repo.Migrations.AddIpHashToVotes do
  use Ecto.Migration

  def change do
    alter table(:votes) do
      add :ip_hash, :string
    end

    create index(:votes, [:poll_id, :ip_hash])
  end
end
