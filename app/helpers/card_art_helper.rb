module CardArtHelper
  def card_art_url(card)
    planes = CardPlanes.of(card)
    planes ? vite_asset_path(planes.image) : card.image_url
  end

  def card_art_depths(card) = CardPlanes.of(card)&.depths || []
end
