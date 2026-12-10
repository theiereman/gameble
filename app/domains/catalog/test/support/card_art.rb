# The art a card shows.
module CardArt
  def set_card_art(card_season_id, url)
    Catalog::Card.joins(:card_seasons).where(catalog_card_seasons: { id: card_season_id }).update_all(image_url: url)
  end
end
