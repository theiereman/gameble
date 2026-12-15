require "test_helper"
require "support/holdings"
require_relative "../../catalog/test/support/catalog_cards"

class Game::Market::SellableCopiesTest < ActiveSupport::TestCase
  include Holdings
  include CatalogCards

  setup do
    @player = accounts_players(:player)
    @epic = catalog_card_seasons(:portal_one)
    @rare = catalog_card_seasons(:rare_card_one)
  end

  test "it lists one row per edition with a free copy, rarest first, with the card to draw" do
    hold(@player, @epic.id, 3, reserved: 2)
    hold(@player, @rare.id, 3)

    copies = Game::Market::SellableCopies.call(@player, locale: :en)

    assert_equal [ "#{@epic.card.slug}:#{@epic.season.number}", "#{@rare.card.slug}:#{@rare.season.number}" ], copies.map(&:ref)
    assert_equal [ 1, 3 ], copies.map(&:free)
    assert_equal [ 2, 0 ], copies.map(&:reserved)
    assert_equal [ "epic", "rare" ], copies.map { it.card.rarity.to_s }
  end

  test "a Common or an Uncommon is left out, and counted out" do
    %i[common_card_one uncommon_card_one].each { hold(@player, catalog_card_seasons(it).id, 3) }
    hold(@player, @rare.id, 1)

    assert_equal [ "rare" ], Game::Market::SellableCopies.call(@player, locale: :en).map { it.card.rarity.to_s }
    assert_equal 1, Game::Market::SellableCopies.count(@player, locale: :en)
  end

  test "a fully reserved edition is left out" do
    hold(@player, @epic.id, 1, reserved: 1)

    assert_empty Game::Market::SellableCopies.call(@player, locale: :en)
  end

  test "an edition without a rarity is left out" do
    hold(@player, @epic.id, 1)
    @epic.update_columns(rarity: nil)

    assert_empty Game::Market::SellableCopies.call(@player, locale: :en)
  end

  test "an only copy that is listed is no longer sellable" do
    hold(@player, @rare.id, 1, reserved: 1)

    assert_empty Game::Market::SellableCopies.call(@player, locale: :en)
  end

  test "a card slug keeps only that card's editions" do
    hold(@player, @epic.id, 3)
    hold(@player, @rare.id, 2)

    copies = Game::Market::SellableCopies.call(@player, locale: :en, card_slug: @rare.card.slug)

    assert_equal [ "#{@rare.card.slug}:#{@rare.season.number}" ], copies.map(&:ref)
  end

  test "another player's copies are not listed" do
    hold(accounts_players(:moderator), @epic.id, 2)

    assert_empty Game::Market::SellableCopies.call(@player, locale: :en)
  end

  test "the filter and the page are read in the database, with the count of what the filter keeps" do
    hold(@player, @epic.id, 3)
    hold(@player, @rare.id, 1)
    hold(@player, catalog_card_seasons(:legendary_card_one).id, 2)
    rarities = ->(**options) { Game::Market::SellableCopies.call(@player, locale: :en, **options).map { it.card.rarity.to_s } }

    assert_equal [ "epic" ], rarities.(offset: 1, limit: 1)
    assert_equal [ "legendary", "epic" ], rarities.(filter: Game::Market::CopyFilter.new(doubles: true))
    assert_equal [ "epic" ], rarities.(filter: Game::Market::CopyFilter.new(query: "portal", rarities: %w[epic]))
    assert_equal [ "rare" ], rarities.(refs: [ "#{@rare.card.slug}:#{@rare.season.number}" ])
    assert_equal 2, Game::Market::SellableCopies.count(@player, locale: :en, filter: Game::Market::CopyFilter.new(doubles: true))
  end

  test "the doubles and triples filters count the free copies, so an edition already up for sale drops out" do
    hold(@player, @epic.id, 2, reserved: 1)
    hold(@player, @rare.id, 3)
    refs = ->(filter) { Game::Market::SellableCopies.call(@player, locale: :en, filter:).map(&:ref) }

    assert_equal [ "#{@rare.card.slug}:#{@rare.season.number}" ], refs.(Game::Market::CopyFilter.new(doubles: true))
    assert_equal [ "#{@rare.card.slug}:#{@rare.season.number}" ], refs.(Game::Market::CopyFilter.new(triples: true))
    assert_equal 1, Game::Market::SellableCopies.count(@player, locale: :en, filter: Game::Market::CopyFilter.new(doubles: true))
  end

  test "the search ignores accents" do
    hold(@player, @epic.id, 1)
    retitle_card(@epic.card_id, "Éclair")

    assert_equal 1, Game::Market::SellableCopies.call(@player, locale: :en, filter: Game::Market::CopyFilter.new(query: "eclair")).size
  end

  test "a row carries no database id" do
    hold(@player, @rare.id, 1)

    copy = Game::Market::SellableCopies.call(@player, locale: :en).first

    assert_equal %i[ref card free reserved], copy.to_h.keys
    assert_match(/\A[^:]+:\d+\z/, copy.ref)
  end
end
