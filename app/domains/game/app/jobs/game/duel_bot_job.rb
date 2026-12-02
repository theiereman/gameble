module Game
  class DuelBotJob < ActiveJob::Base
    queue_as :duel_bots
    discard_on StandardError do |_job, error|
      Rails.error.report(error)
    end

    def perform(token, move_number)
      PlayBotShot.new.call(token:, move_number:)
    end
  end
end
