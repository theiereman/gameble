# A player's packs: built straight into the bank, counted and read. Packs are
# built in the fixture season unless another is given (a pack of an older
# season is re-drawn when it opens). Cards default to the fixture season's
# portal_one, as many times as the database allows the kind: five, three for a
# daily bonus, a duel, a Pixel, a war or a mission pack, which also carries the day it was won. Also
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
    Array.new(%w[bonus duel pixel war daily_mission weekly_mission].include?(kind.to_s) ? Game::Pack::BONUS_SIZE : Game::Pack::SIZE, card_season_id)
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

  def open_capsules!(player, count, on:)
    opened_at = on.in_time_zone("UTC") + 9.hours
    rows = Array.new(count) do
      Game::Pack.row(player_id: player.id, kind: :regular, season_id: catalog_seasons(:one).id,
        card_season_ids: pack_of(catalog_card_seasons(:portal_one).id), available_at: opened_at).merge(opened_at:)
    end
    Game::Pack.insert_all!(rows)
  end

  def latest_opened_pack_token(player) = Game::Pack.where(player_id: player.id).order(:opened_at, :id).last.token
  def oldest_pack(player) = Game::Pack.where(player_id: player.id).order(:available_at).first
  def unopen_all_packs! = Game::Pack.update_all(opened_at: nil)
  def bank_size = Game::Pack::BANK_SIZE
  def bonus_pack_size = Game::Pack::BONUS_SIZE
  def create_pack_row!(**attributes) = Game::Pack.create!(attributes)
  def bank_packs(player) = Game::Pack.where(player_id: player.id).to_a
  def unopened_pack_count(player) = Game::Pack.where(player_id: player.id, opened_at: nil).count
  def reward_pack_count_of(player) = Game::Pack.where(player_id: player.id).reward.count
  def sole_bonus_pack(player) = Game::Pack.where(player_id: player.id).bonus.sole
  def sole_opened_pack(player) = Game::Pack.where(player_id: player.id).where.not(opened_at: nil).sole
  def first_available_pack(player, at) = Game::Pack.where(player_id: player.id).available(at).first
  def pack_with_key(player, idempotency_key) = Game::Pack.find_by!(player_id: player.id, idempotency_key:)
  def pack_reveal_modes(player) = Game::Pack.where(player_id: player.id).order(:id).pluck(:reveal_mode)
  def pack_openings(player) = Game::Pack.where(player_id: player.id).order(:id).pluck(:id, :opened_at, :idempotency_key, :card_back)
  def opening_hours(player) = Game::Pack.where(player_id: player.id).where.not(opened_at: nil).pluck(:opened_local_hour)

  def pack_count(player = nil) = Game::Pack.where({ player_id: player&.id }.compact).count

  def opened_pack_count(player = nil, kind: nil)
    Game::Pack.where({ player_id: player&.id, kind: }.compact).where.not(opened_at: nil).count
  end
end
