module Game
  module Missions
    module Catalogue
      ALL = [
        Mission.new(key: "capsules", target: 20, action: :capsule_opened),
        Mission.new(key: "trade", target: 1, action: :trade_accepted),
        Mission.new(key: "duel", target: 1, action: :duel_ended),
        Mission.new(key: "entrust", target: 5, action: :cards_entrusted),
        Mission.new(key: "sale", target: 1, action: :sale_opened),
        Mission.new(key: "daily_pixel", target: 1, action: :pixel_played),
        Mission.new(key: "practice_duel", target: 1, action: :practice_ended),
        Mission.new(key: "weekly_capsules", target: 350, action: :capsule_opened),
        Mission.new(key: "weekly_friends", target: 3, action: :trade_accepted, figure: :friends_traded_with),
        Mission.new(key: "weekly_duels", target: 5, action: :duel_ended)
      ].index_by(&:key).freeze

      def self.fetch(key) = ALL.fetch(key)
    end
  end
end
