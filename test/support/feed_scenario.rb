module FeedScenario
  extend ActiveSupport::Concern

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

  # The opening's card entries, without the set entry of a set it reaches.
  def entries = Game::FeedEntry.where.not(kind: "set").order(:id).pluck(:position, :notable, :rarity)

  def set_entries = Game::FeedEntry.where(kind: "set").order(:id)
end
