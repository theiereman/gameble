module Game
  class CreateGameDecksJob < ActiveJob::Base
    queue_as :default

    def perform(player_id)
      player = Accounts::PlayerById.call(player_id)
      return if player.nil? || player.banned? || player.deleted?

      CreateGameDecks.new.call(player:).value!
    end
  end
end
