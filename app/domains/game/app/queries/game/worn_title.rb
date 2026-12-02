module Game
  module WornTitle
    Post = Data.define(:service, :grade)

    def self.call(player, now: Time.current) = for_players([ player ], now:)[player.id]

    def self.for_players(players, now: Time.current)
      PlayerState.where(player_id: players.map(&:id))
        .where(player_id: DailyBonusClaim.of_active_members(now).select(:player_id))
        .joins("JOIN game_service_grades ON game_service_grades.player_id = game_player_states.player_id " \
          "AND game_service_grades.service = game_player_states.worn_service")
        .pluck(:player_id, :worn_service, "game_service_grades.grade")
        .to_h { |player_id, service, grade| [ player_id, Post.new(service, grade) ] }
    end
  end
end
