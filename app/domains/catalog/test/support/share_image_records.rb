# Stored share images.
module ShareImageRecords
  def share_image_of(card_season_id, locale) = Catalog::ShareImage.find_by!(card_season_id:, locale:)
  def share_image_count = Catalog::ShareImage.count
end
