module BellScenario
  extend ActiveSupport::Concern

  included do
    setup do
      @hugo = accounts_players(:player)
      @max = accounts_players(:moderator)
      @eve = accounts_players(:administrator)
    end
  end

  NOW = Time.utc(2026, 10, 7, 15, 0)

  def items(player = @hugo, now: NOW) = Game::BellItems.call(player, now:)
end
