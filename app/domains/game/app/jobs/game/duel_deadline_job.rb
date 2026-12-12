module Game
  class DuelDeadlineJob < ActiveJob::Base
    queue_as :duels

    def perform(token, stamp)
      DuelDeadlines.settle(token, stamp)
    end
  end
end
