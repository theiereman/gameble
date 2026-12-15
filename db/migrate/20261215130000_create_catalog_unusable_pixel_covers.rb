class CreateCatalogUnusablePixelCovers < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_unusable_pixel_covers do |t|
      t.references :card_season, null: false, index: { unique: true }, foreign_key: { to_table: :catalog_card_seasons }
      t.timestamps
    end
  end
end
