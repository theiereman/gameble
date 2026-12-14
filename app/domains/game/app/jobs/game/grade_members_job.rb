module Game
  class GradeMembersJob < ActiveJob::Base
    queue_as :default

    def perform(now: Time.current, minimum_cohort: Services::MINIMUM_COHORT)
      measures = ServiceMeasures.call(now:)
      return below_cohort(measures.size, minimum_cohort) if measures.size < minimum_cohort

      announced = FeedEntry.reorganised?
      thresholds = ComputeServiceThresholds.new.call(measures:, now:).value!
      players = Accounts::PlayerDirectory.call.where(id: measures.map(&:player_id)).index_by(&:id)

      standings = Services.standings(measures)
      failed = measures.reject { graded?(it, players, thresholds, standings[it.player_id], !announced) }
      AnnounceReorganisation.new.call if !announced && failed.empty? && ServiceGrade.exists?
      ComputeServiceStandings.new.call(measures:).value!
      failed.empty? ? :graded : :incomplete
    end

    private

    def below_cohort(active, minimum_cohort)
      Rails.logger.info("Game::GradeMembersJob: #{active} active member(s), under the cohort of #{minimum_cohort}; nobody graded")
      :below_cohort
    end

    def graded?(measure, players, thresholds, percentiles, retroactive)
      grades = Services.earned_grades(measure, thresholds)
      GradeMember.new.call(player: players.fetch(measure.player_id), grades:, percentiles:, retroactive:).value! unless grades.empty?
      true
    rescue StandardError => error
      Rails.error.report(error, context: { player_id: measure.player_id })
      false
    end
  end
end
