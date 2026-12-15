# One pixelated rendering of a card-season's cover, a step from 1 (the most pixelated) to 9: its PNG is an
# Active Storage attachment served by its token. It is derived data, rendered again under a new render version.
class CreateCatalogPixelSteps < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_pixel_steps do |t|
      t.references :card_season, null: false, index: false, foreign_key: { to_table: :catalog_card_seasons }
      t.integer :render_version, limit: 2, null: false
      t.integer :step, limit: 2, null: false
      t.string :token, null: false, index: { unique: true }
      t.timestamps

      t.index %i[card_season_id render_version step], unique: true
      t.check_constraint "step >= 1 AND step <= 9", name: "catalog_pixel_steps_step_check"
    end
  end
end
