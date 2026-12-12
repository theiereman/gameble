module Game
  class DuelBotJob < ActiveJob::Base
    queue_as :duel_bots
    discard_on StandardError do |_job, error|
      Rails.error.report(error)
    end

    def perform(token, stamp)
      PlaceBotCards.new.call(token:, turn: stamp) if DuelByToken.call(token)&.lanes?
    end
  end
end
