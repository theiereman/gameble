module Game
  module Squads
    module CrestsOf
      Crest = Data.define(:token, :name, :crest_shape, :crest_pattern, :crest_color_1, :crest_color_2, :crest_icon, :crest_icon_color)

      def self.for(players, viewer: nil)
        ids = players.compact.map(&:id).uniq
        return {} if ids.empty?

        Squad.live.joins(:members).where(game_squad_members: { player_id: ids }).select("game_squads.*", "game_squad_members.player_id AS member_id")
          .to_h { [ it.member_id, crest(it, viewer) ] }
      end

      def self.crest(squad, viewer)
        Crest.new(token: squad.token, name: DisplayName.for(squad, viewer), **squad.slice(*Squads::Crest.columns.keys).symbolize_keys)
      end
      private_class_method :crest
    end
  end
end
