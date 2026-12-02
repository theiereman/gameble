module Game
  module WornTitle
    Post = Data.define(:service, :grade)
    Staff = Data.define(:role)

    def self.call(player, now: Time.current) = for_players([ player ], now:)[player.id]

    def self.for_players(players, now: Time.current)
      by_id = players.index_by(&:id)
      rows(players, now).to_h { |player_id, display, service, grade, active| [ player_id, worn(by_id[player_id], display, service, grade, active) ] }.compact
    end

    def self.post(player, now: Time.current)
      _, _, service, grade, active = rows([ player ], now).first
      Post.new(service, grade) if active && grade
    end

    def self.worn(player, display, service, grade, active)
      if display == "staff" && Accounts::Player.acting_staff?(player) then Staff.new(player.role)
      elsif display != "none" && active && grade then Post.new(service, grade)
      end
    end
    private_class_method :worn

    def self.rows(players, now)
      claimed = DailyBonusClaim.of_active_members(now).where("game_daily_bonus_claims.player_id = game_player_states.player_id").select(1)
      PlayerState.where(player_id: players.map(&:id))
        .joins("LEFT JOIN game_service_grades ON game_service_grades.player_id = game_player_states.player_id " \
          "AND game_service_grades.service = game_player_states.worn_service")
        .pluck(:player_id, :title_display, :worn_service, "game_service_grades.grade", Arel.sql("EXISTS (#{claimed.to_sql})"))
    end
    private_class_method :rows
  end
end
