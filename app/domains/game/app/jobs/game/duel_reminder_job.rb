module Game
  class DuelReminderJob < ActiveJob::Base
    queue_as :duels

    def perform(token, move_number)
      RemindDuelShot.new.call(token:, move_number:)
    end
  end
end
