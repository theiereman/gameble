require "test_helper"

# The practice bot plays a deck as strong as the player's own.
class Game::BotArenaDeckTest < ActiveSupport::TestCase
  def pool = Game::DuelRules.arena::Pool

  def deck_of(entries)
    Game::FrozenArenaDeck::Frozen.new(deck_token: "own", cards: Game::ArenaSnapshot.of(Game::ArenaPool.games(entries.map(&:appid))))
  end

  def bot_deck(deck, seed) = Game::BotArenaDeck.against(deck, random: Random.new(seed))

  def shape(cards) = cards.group_by { it["family"] }.values.map { |family| family.pluck("rarity").tally.sort }.sort

  test "the bot's deck has as many cards of each rarity in as many families, in other families than the player's, and costs about the same" do
    basic = pool.entries.select { it.rarity == :common }.first(15)
    dear = pool.entries.reject { %i[common uncommon].include?(it.rarity) }.first(15)
    mixed = pool.entries.each_slice(10).map(&:first)

    [ basic, dear, mixed ].product((0..9).to_a).each do |entries, seed|
      deck = deck_of(entries)
      cards = bot_deck(deck, seed)

      assert_equal 15, cards.pluck("appid").uniq.size
      assert_equal shape(deck.cards), shape(cards)
      assert_in_delta deck.cards.sum { it["cost"] }, cards.sum { it["cost"] }, 6
    end
  end

  test "each family is traded for another one" do
    survival = deck_of(pool.entries.select { it.family == :survival }.first(15))

    met = Array.new(30) { bot_deck(survival, it).pluck("family").uniq.sole }.uniq
    assert_equal (Game::DuelRules.arena::FAMILIES - [ :survival ]).map(&:to_s).sort, met.sort
  end

  test "the bot has a counterpart for any deck: every family holds as many games of each rarity" do
    assert_equal 1, pool.entries.group_by(&:family).values.map { |family| family.map(&:rarity).tally }.uniq.size
  end
end
