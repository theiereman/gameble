module Game
  class DuelReminderJob < ActiveJob::Base
    queue_as :duels

    def perform(token, stamp)
      RemindDuelTurn.new.call(token:, turn: stamp)
    end
  end
end
