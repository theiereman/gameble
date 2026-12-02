module Game
  class GradeMembersJob < ActiveJob::Base
    queue_as :default

    def perform(now: Time.current)
      retroactive = !FeedEntry.reorganised?
      measures = ServiceMeasures.call(now:)
      thresholds = ComputeServiceThresholds.new.call(measures:, now:).value!
      players = Accounts::Player.where(id: measures.map(&:player_id)).index_by(&:id)

      everyone_graded = measures.map { graded?(it, players, thresholds, retroactive) }.all?
      AnnounceReorganisation.new.call if retroactive && everyone_graded
      ComputeServiceStandings.new.call(measures:).value!
    end

    private

    def graded?(measure, players, thresholds, retroactive)
      grades = Services.earned_grades(measure, thresholds)
      GradeMember.new.call(player: players.fetch(measure.player_id), grades:, retroactive:).value! unless grades.empty?
      true
    rescue StandardError => error
      Rails.error.report(error, context: { player_id: measure.player_id })
      false
    end
  end
end
