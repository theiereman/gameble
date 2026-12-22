module Game
  class RecheckSharedGoalsJob < ActiveJob::Base
    queue_as :default

    def perform(player_id)
      player = Accounts::PlayerById.call(player_id)
      RecheckSharedGoals.new.call(player:) if player && !player.removed?
    end
  end
end
