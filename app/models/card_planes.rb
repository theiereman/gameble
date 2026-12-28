# A card's art cut into planes, drawn from the farthest to the nearest.
CardPlanes = Data.define(:image, :depths) do
  def self.of(card)
    depths = CardPlanes::DEPTHS[card.id] if card.rarity == CardPlanes::RARITY
    new(image: "images/card-planes/#{card.id}.webp", depths:) if depths
  end

  def moving? = depths.many?
end

CardPlanes::RARITY = "legendary".freeze
CardPlanes::DEPTHS = JSON.load_file(Rails.root.join("config/card_planes.json")).freeze
