defmodule Philomena.Repo.Migrations.AddWebpThumbsToImages do
  use Ecto.Migration

  def change do
    alter table(:images) do
      add :webp_thumbs, :boolean, default: false, null: false
    end
  end
end
