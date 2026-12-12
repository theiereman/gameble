class RenameGameDecksStillUnderTheirFirstNames < ActiveRecord::Migration[8.1]
  RENAMES = [
    [ "stars", "Stars", "Attack" ],
    [ "stars", "Les stars", "Attaque" ],
    [ "cults", "Cults", "Defence" ],
    [ "cults", "Les cultes", "Défense" ],
    [ "balanced", "L'équilibré", "Équilibré" ]
  ].freeze

  def up
    safety_assured do
      RENAMES.each do |recipe, former, name|
        execute(<<~SQL.squish)
          UPDATE game_decks SET name = #{quote(name)}, updated_at = CURRENT_TIMESTAMP
          WHERE recipe = #{quote(recipe)} AND name = #{quote(former)}
            AND NOT EXISTS (SELECT 1 FROM game_decks other
              WHERE other.player_id = game_decks.player_id AND lower(other.name) = lower(#{quote(name)}))
        SQL
      end
    end
  end

  def down
  end

  private
    def quote(value) = connection.quote(value)
end
