require_relative "../../app/domains/game/test/support/game_packs"


module FeedScenario
  extend ActiveSupport::Concern

  include GamePacks


  included do
    setup do
      @player = accounts_players(:player)
      @other = accounts_players(:moderator)
    end
  end

  def open_pack(player, cards)
    cards += [ fixture_tier_ids[0] ] * 4 if cards.size == 1
    create_pack(player, cards:)
    Game::OpenPack.new.call(player:).value!
  end
end
