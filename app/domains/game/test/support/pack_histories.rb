require_relative "game_packs"

# Packs opened in the past, for the tests that read what a player's openings show.
module PackHistories
  include GamePacks

  def open_capsules!(player, count, on:)
    opened_at = on.in_time_zone("UTC") + 9.hours
    rows = Array.new(count) do
      Game::Pack.row(player_id: player.id, kind: :regular, season_id: catalog_seasons(:one).id,
        card_season_ids: pack_of(catalog_card_seasons(:portal_one).id), available_at: opened_at).merge(opened_at:)
    end
    Game::Pack.insert_all!(rows)
  end
end
