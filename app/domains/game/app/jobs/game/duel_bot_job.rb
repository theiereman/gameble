module Game
  class DuelBotJob < ActiveJob::Base
    queue_as :duel_bots
    discard_on StandardError do |_job, error|
      Rails.error.report(error)
    end

    def perform(token, stamp)
      case DuelByToken.call(token)&.kind
      when :lanes then PlaceBotCards.new.call(token:, turn: stamp)
      when :shooting then PlayBotShot.new.call(token:, move_number: stamp)
      end
    end
  end
end
