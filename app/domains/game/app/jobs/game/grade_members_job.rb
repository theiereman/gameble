module Game
  class GradeMembersJob < ActiveJob::Base
    queue_as :default

    def perform(now: Time.current)
      measures = ServiceMeasures.call(now:)
      thresholds = ComputeServiceThresholds.new.call(measures:, now:).value!
      players = Accounts::Player.where(id: measures.map(&:player_id)).index_by(&:id)

      measures.each do |measure|
        grades = Services.earned_grades(measure, thresholds)
        GradeMember.new.call(player: players.fetch(measure.player_id), grades:).value! unless grades.empty?
      rescue StandardError => error
        Rails.error.report(error, context: { player_id: measure.player_id })
      end
    end
  end
end
