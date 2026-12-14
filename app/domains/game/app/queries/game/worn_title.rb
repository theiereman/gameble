module Game
  module WornTitle
    Post = Data.define(:service, :grade)
    Seat = Data.define(:service)
    Staff = Data.define(:role)
    Held = Data.define(:title, :post, :service)

    CURRENT_SEAT = <<~SQL.squish.freeze
      (SELECT game_service_seats.service FROM game_service_seats
        WHERE game_service_seats.player_id = game_player_states.player_id
          AND game_service_seats.season_number = (SELECT MAX(season_number) FROM game_service_seats)
        ORDER BY array_position(ARRAY[%<services>s]::varchar[], game_service_seats.service) LIMIT 1)
    SQL

    def self.call(player, now: Time.current) = for_players([ player ], now:)[player.id]

    def self.for_players(players, now: Time.current)
      by_id = players.index_by(&:id)
      rows(players, now).to_h { |player_id, display, *held| [ player_id, worn(by_id[player_id], display, *held) ] }.compact
    end

    def self.post(player, now: Time.current)
      _, _, *held = rows([ player ], now).first
      held_title(*held) unless held.empty?
    end

    def self.held_titles(players, now: Time.current)
      rows(players, now).to_h { |player_id, _display, *held| [ player_id, held_title(*held) ] }.compact
    end

    def self.held(player, now: Time.current)
      row = rows([ player ], now).first
      return Held.new(nil, nil, nil) unless row

      _, display, service, *held = row
      Held.new(worn(player, display, service, *held), held_title(service, *held), service)
    end

    def self.dormant?(player) = ServiceGrade.exists?(player_id: player.id)

    def self.worn(player, display, *held)
      if display == "staff" && Accounts::ActingStaff.call(player) then Staff.new(player.role)
      elsif display != "none" then held_title(*held)
      end
    end
    private_class_method :worn

    def self.held_title(service, grade, seat, active)
      return unless active

      if seat then Seat.new(seat)
      elsif grade then Post.new(service, grade)
      end
    end
    private_class_method :held_title

    def self.rows(players, now)
      claimed = DailyBonusClaim.of_active_members(now).where("game_daily_bonus_claims.player_id = game_player_states.player_id").select(1)
      seat = format(CURRENT_SEAT, services: Services::KEYS.map { PlayerState.connection.quote(it) }.join(", "))
      PlayerState.where(player_id: players.map(&:id))
        .joins("LEFT JOIN game_service_grades ON game_service_grades.player_id = game_player_states.player_id " \
          "AND game_service_grades.service = game_player_states.worn_service")
        .pluck(:player_id, :title_display, :worn_service, "game_service_grades.grade", Arel.sql(seat), Arel.sql("EXISTS (#{claimed.to_sql})"))
    end
    private_class_method :rows
  end
end
