require_relative "game_packs"

# The services' grades, seats, standings and notices, written and read straight.
module ServiceGrades
  include GamePacks

  def claim_bonus_days(player, count, last: Game::DailyBonusClaim.day_of(Time.current))
    pack = create_pack(player, kind: :bonus)
    Game::DailyBonusClaim.insert_all!(Array.new(count) { { player_id: player.id, day: last - it, pack_id: pack.id } })
  end

  def date_claims!(player, day) = Game::DailyBonusClaim.where(player_id: player.id).update_all(day:)

  def grade_members(**options) = Game::GradeMembersJob.perform_now(minimum_cohort: 1, **options)

  def complete_sets(player, count, first: 900_000, reached_at: Time.current, tier: "complete")
    Game::SetTier.insert_all!(Array.new(count) do |index|
      { player_id: player.id, set_id: first + index, tier:, reached_by: "trade", reached_at: }
    end)
  end

  def give_grade!(player, service, grade) = Game::ServiceGrade.create!(player_id: player.id, service:, grade:)
  def graded_member?(player) = Game::ServiceGrade.exists?(player_id: player.id)

  def wear_service!(player, service)
    Game::PlayerState.upsert({ player_id: player.id, worn_service: service }, unique_by: :player_id)
  end

  def title_display_of(player) = Game::PlayerState.where(player_id: player.id).pick(:title_display)
  def choose_title_display!(player, display) = Game::PlayerState.where(player_id: player.id).update_all(title_display: display)

  def seat!(service, season_number, player)
    Game::ServiceSeat.create!(service:, season_number:, player_id: player&.id)
  end

  def vacant_seats!(season_number)
    Game::ServiceSeat.insert_all!(Game::Services::KEYS.map { { service: it, season_number: } })
  end

  def hand_seat!(service, player, season_number:) = Game::ServiceSeat.where(service:, season_number:).update_all(player_id: player.id)

  def promotion_notice!(player, service, grade, at: Time.current)
    Game::PromotionNotice.create!(player_id: player.id, service:, grade:, created_at: at)
  end

  def seat_notice!(player, season_number, at: Time.current)
    Game::SeatNotice.create!(player_id: player.id, season_number:, created_at: at)
  end

  def standing!(player, service, figure:, percentile:)
    Game::ServiceStanding.create!(player_id: player.id, service:, figure:, percentile:)
  end

  def change_standing!(player, service, **values) = Game::ServiceStanding.where(player_id: player.id, service:).update_all(values)

  def service_snapshot!(player, service, week_start:, figure:, percentile:)
    Game::ServiceSnapshot.create!(player_id: player.id, service:, week_start:, figure:, percentile:)
  end

  def thresholds!(service)
    Game::Services::GRADES.each { Game::ServiceThreshold.create!(service:, grade: it.grade, value: 100 * it.grade, computed_on: Date.current) }
  end

  def threshold_snapshot!(service, grade, value, week_start:)
    Game::ServiceThresholdSnapshot.create!(service:, grade:, value:, week_start:)
  end

  # A seat in a duel already written, for a test that only counts duels.
  def seat_challenger!(duel, player) = Game::DuelSeat.create!(duel_id: duel.id, role: "challenger", player_id: player.id, status: "left")

  def weekly_pioneer!(player, week_start) = Game::WeeklyPioneer.create!(player_id: player.id, week_start:)
  def weekly_pioneers = Game::WeeklyPioneer.order(:week_start).pluck(:week_start, :player_id)

  def service_records_of(player)
    [ Game::ServiceGrade, Game::ServiceStanding, Game::ServiceSnapshot ].map { it.where(player_id: player.id).count }
  end

  def seat_holders = Game::ServiceSeat.order(:service).pluck(:service, :player_id).to_h
  def seat_notice_player_ids = Game::SeatNotice.pluck(:player_id)

  def current_week = Game::WeeklyGoal.week_start(Time.current)
end
