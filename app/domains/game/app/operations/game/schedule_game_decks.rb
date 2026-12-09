module Game
  # A step for another domain's handler: a player who has never had the game decks gets them once a job has seen their collection grow enough.
  module ScheduleGameDecks
    def self.call(player_ids) = Handlers::GameDecks.create_for(player_ids)
  end
end
