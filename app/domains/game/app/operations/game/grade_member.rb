module Game
  class GradeMember < Operation
    def call(player:, grades:, percentiles: {}, retroactive: false)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        stored = ServiceGrade.where(player_id: player.id).pluck(:service, :grade).to_h
        raised = grades.select { |service, grade| grade > stored.fetch(service, 1) }
        step promote(player, raised, stored.merge(raised), percentiles, retroactive || stored.empty?) unless raised.empty?
        raised
      end
    end

    private

    def promote(player, raised, grades, percentiles, retroactive)
      now = Time.current
      ServiceGrade.upsert_all(raised.map { |service, grade| { player_id: player.id, service:, grade:, created_at: now, updated_at: now } },
        unique_by: [ :player_id, :service ], on_duplicate: Arel.sql("grade = GREATEST(game_service_grades.grade, EXCLUDED.grade), updated_at = EXCLUDED.updated_at"))
      wear(player, grades, percentiles, now)
      data = { player_id: player.id, grades: raised }
      publish(MemberGraded.new(data: retroactive ? data.merge(retroactive: true) : data), stream_name: stream_name(player.id))
    end

    def wear(player, grades, percentiles, now)
      PlayerState.insert({ player_id: player.id }, unique_by: :player_id)
      state = PlayerState.where(player_id: player.id)
      state.update_all(worn_service: Services.worn(grades, state.pick(:worn_service), percentiles), updated_at: now)
    end
  end
end
