module Game
  class DuelReminderJob < ActiveJob::Base
    queue_as :duels

    def perform(token, stamp)
      RemindDuelShot.new.call(token:, move_number: stamp)
    end
  end
end
