# Builds packs straight into a player's bank, for tests of opening and of the
# bank, in the fixture season unless another is given (a pack of an older
# season is re-drawn when it opens). Cards default to the fixture season's
# portal_one, as many times as the database allows the kind: five, three
# for a daily bonus or a duel pack, which also carries the day it was won. Also
# leaves a bank short and checks that no pack was spent twice, for the races
# between bank operations.
module GamePacks
  def create_pack(player, cards: nil, available_at: 1.minute.ago, kind: :regular, opened_at: nil, season: catalog_seasons(:one),
    duel_day: (available_at.utc.to_date if kind.to_s == "duel"))
    cards ||= pack_of(catalog_card_seasons(:portal_one).id, kind:)
    Game::Pack.create!(player_id: player.id, kind:, season_id: season.id, card_season_ids: cards,
      available_at:, opened_at:, duel_day:)
  end

  # A pack's worth of one card-season: five, three for a daily bonus or a duel pack.
  def pack_of(card_season_id, kind: :regular)
    Array.new(%w[bonus duel].include?(kind.to_s) ? Game::Pack::BONUS_SIZE : Game::Pack::SIZE, card_season_id)
  end

  # The fixture season's card-season ids, common to legendary.
  def fixture_tier_ids
    %i[common_card_one uncommon_card_one rare_card_one portal_one legendary_card_one].map { |name| catalog_card_seasons(name).id }
  end

  def game_events(player, type = nil)
    events = Rails.configuration.event_store.read.stream(Game::Operation.stream_name(player.id)).to_a
    type ? events.select { |event| event.is_a?(type) } : events
  end

  # Opens packs while no season is published, so nothing replaces them: the
  # bank is left short, as the publication's healing finds it.
  def open_unpublished(player, count)
    without_published_season { count.times { Game::OpenPack.new.call(player:).value! } }
  end

  def without_published_season
    published = Catalog::PublishedSeason.method(:call)
    Catalog::PublishedSeason.define_singleton_method(:call) { nil }
    yield
  ensure
    Catalog::PublishedSeason.define_singleton_method(:call, published)
  end

  # Every opened pack of the player was announced by one Game::PackOpened.
  def assert_opened_once(player)
    announced = game_events(player, Game::PackOpened).map { |event| event.data[:pack_id] }
    assert_equal announced.uniq, announced, "a pack was opened twice"
    assert_equal Game::Pack.where(player_id: player.id).where.not(opened_at: nil).ids.sort, announced.sort
  end

  # Every opened pack of a player who holds no other card was spent once:
  # opened once, and each of its cards credited once.
  def assert_spent_once(player)
    assert_opened_once(player)
    cards = Game::Pack.where(player_id: player.id).where.not(opened_at: nil).pluck(:card_season_ids).sum(&:size)
    assert_equal cards, Game::Holding.where(player_id: player.id).sum(:quantity), "the opened packs' cards should be credited once"
  end
end
