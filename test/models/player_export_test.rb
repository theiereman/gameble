require "test_helper"
require_relative "../support/game_packs"
require_relative "../support/catalog_seeds"
require_relative "../../app/domains/game/test/support/daily_pixel_records"
require_relative "../../app/domains/game/test/support/mission_records"
require_relative "../support/game_trades"
require_relative "../support/custom_sets"
require_relative "../support/feed_reactions"
require_relative "../../app/domains/game/test/support/achievement_records"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/accounts/test/support/player_records"
require_relative "../../app/domains/game/test/support/cosmetics"
require_relative "../../app/domains/game/test/support/showcases"
require_relative "../../app/domains/game/test/support/set_tiers"
require_relative "../../app/domains/game/test/support/feed_entries"
require_relative "../../app/domains/game/test/support/service_grades"

class PlayerExportTest < ActiveSupport::TestCase
  include GamePacks
  include CatalogSeeds
  include DailyPixelRecords
  include GameTrades
  include CustomSets
  include FeedReactions
  include AchievementRecords
  include CatalogSets
  include PlayerRecords
  include Cosmetics
  include Showcases
  include SetTiers
  include FeedEntries
  include ServiceGrades
  include MissionRecords

  SECTIONS = %i[exportedAt profile identities collection showcase packs dailyBonusDays goalRewardWeeks weeklyContributions setTiers
    firstDiscoveries feedEntries feedReactions achievements serviceGrades serviceStandings
    serviceSnapshots committeeSeats promotionNotices seatNotices pioneerWeeks cardBacks menuTheme friends pendingInvitations squad missions squadWars messages squadInvitations trades customSets followedSets steamLibrary goals goalsCompleted profilesViewed profileVisitsReceived linksOpened codeContributionGrantedAt discordMemberAt supporterGrantedAt decks seasonDecks seasonRatings duels ongoingDuels wallet picoinEntries listings bids buyOrders salesToOrders archivePurchases boughtSlots dailyPixelPlays reportsFiled reportsReceived
    moderationDecisions].freeze
  COUNTING_KEYS = %i[season quantity position openings count received sent available committed goalsCompleted profilesViewed profileVisitsReceived availableDelta committedDelta startingPrice
    currentPrice finalPrice durationHours maximum priceAfter price bought number score opponentScore value opponentValue grade figure percentile].freeze

  setup do
    @player = accounts_players(:player)
    @friend = accounts_players(:moderator)
    @staff = accounts_players(:administrator)
    @player.update!(persona_name: "Léa")
    @friend.update!(persona_name: "Hugo")
    @staff.update!(persona_name: "Inès")
    @portal = catalog_card_seasons(:portal_one).id
    @common = catalog_card_seasons(:common_card_one).id
    @rare = catalog_card_seasons(:rare_card_one).id
    @now = Time.utc(2026, 10, 14, 9, 30)
  end

  test "the Daily Pixel plays are exported with dates and numbers, and name nothing of the puzzle's game" do
    puzzle = Game::DailyPixel::Draw.new.call(date: Date.new(2026, 10, 13)).value!
    play = daily_pixel_play!(puzzle, @player, attempts: 2, found: true)

    plays = export.to_h[:dailyPixelPlays]

    assert_equal [ { puzzleDate: "2026-10-13", attempts: 2, foundAt: play.found_at.utc.iso8601, finishedAt: play.finished_at.utc.iso8601, capsuleGranted: false } ], plays
    refute_includes plays.to_json, puzzle.token
  end

  test "the missions completed are exported with their day or their week, their time and the capsule collected" do
    pack = create_pack(@player, kind: :daily_mission)
    collected = mission_completion!(@player, "capsules", day: Date.new(2026, 10, 13), pack:)
    waiting = mission_completion!(@player, "practice_duel", day: Date.new(2026, 10, 14))
    weekly = mission_completion!(@player, "weekly_duels", day: Date.new(2026, 10, 19))

    assert_equal [ { mission: "capsules", day: "2026-10-13", completedAt: collected.completed_at.utc.iso8601, capsule: pack.token },
      { mission: "practice_duel", day: "2026-10-14", completedAt: waiting.completed_at.utc.iso8601 },
      { mission: "weekly_duels", week: "2026-10-19", completedAt: weekly.completed_at.utc.iso8601 } ], export.to_h[:missions]
  end

  def export(player = @player, locale: :fr)
    PlayerExport.new(player, locale:, now: @now)
  end

  def keys_and_values(value, key = nil, &block)
    case value
    when Hash then value.each { |inner_key, inner| keys_and_values(inner, inner_key, &block) }
    when Array then value.each { keys_and_values(it, key, &block) }
    else yield key, value
    end
  end

  def all_keys(value)
    case value
    when Hash then value.keys + value.values.flat_map { all_keys(it) }
    when Array then value.flat_map { all_keys(it) }
    else []
    end
  end

  def assert_no_database_id(hash)
    assert_empty all_keys(hash).grep(/id\z/i) - [ :steamId ]
    keys_and_values(hash) do |key, value|
      assert_includes COUNTING_KEYS, key, "#{key}: #{value} looks like a database id" if value.is_a?(Integer)
    end
  end

  def assert_names_nobody_else(hash, *others)
    json = hash.to_json
    others.each do |other|
      [ other.token, other.persona_name, other.steam_id, Game::FriendCodeOf.call(other) ].compact.each do |trace|
        assert_not_includes json, trace
      end
    end
  end

  test "the identities are listed by provider and date, with no uid and no hash" do
    create_identity!(@player, provider: "discord", uid: "d-secret-uid", email_hash: "feedbeef")

    hash = export.to_h

    assert_equal %w[steam discord], hash[:identities].map { it[:provider] }
    assert_equal %i[provider createdAt], hash[:identities].first.keys
    assert_not_includes hash.to_json, "d-secret-uid"
    assert_not_includes hash.to_json, "feedbeef"
  end

  test "a player's export holds every section, by slug, season and token; the friend and the trade partner stay out" do
    opened = create_pack(@player, cards: [ @portal, @portal, @common, @rare, @portal ], available_at: 2.minutes.ago)
    Game::OpenPack.new.call(player: @player).value!
    conclude_trade(@friend, @player, offer: { @rare => 1 }, request: { @common => 1 })
    record_achievement!(@player, :first_booster, at: Time.utc(2026, 10, 7))
    fill_showcase(@player, [ @rare, @portal ])

    hash = export.to_h

    assert_equal SECTIONS, hash.keys
    assert_equal [ { slug: "blue-depths", season: 1, position: 0 }, { slug: "portal", season: 1, position: 1 } ], hash[:showcase]
    assert_equal "2026-10-14T09:30:00Z", hash[:exportedAt]
    assert_equal({ steamId: "76561197960287001", personaName: "Léa", visibility: "public", reducedMotion: nil, steamLibrarySync: true,
      friendCode: "7K2Q-F3NX", createdAt: @player.created_at.utc.iso8601, lastSeenAt: nil, lastExportedAt: nil }, hash[:profile])
    portal = hash[:collection].find { it[:slug] == "portal" }
    assert_equal({ slug: "portal", season: 1, title: "Portal", quantity: 3 }, portal.except(:lastGainedAt))
    assert_includes hash[:collection].map { it[:title] }, "Profondeurs bleues"
    pack = hash[:packs].find { it[:token] == opened.token }
    assert_equal [ opened.token, "regular", 1, "standard" ], pack.values_at(:token, :kind, :season, :cardBack)
    assert_equal [ "portal", "portal", "tin-soldier", "blue-depths", "portal" ], pack[:cards].map { it[:slug] }
    assert_equal [ [ 1, "studio", "valve", "complete", "pack" ] ], hash[:setTiers].map { it.values_at(:season, :kind, :key, :tier, :reachedBy) }
    assert hash[:setTiers].sole[:reachedAt]
    assert_equal [ { achievement: "first_booster", unlockedAt: "2026-10-07T00:00:00Z" } ], hash[:achievements]
    trade_entry = hash[:feedEntries].find { it[:kind] == "trade" }
    assert_equal({ slug: "tin-soldier", season: 1 }, trade_entry[:card])
    set_entry = hash[:feedEntries].find { it[:kind] == "set" }
    assert_equal({ kind: "set", set: { season: 1, kind: "studio", key: "valve" }, tier: "complete", count: 1 }, set_entry.except(:occurredAt))
    assert set_entry[:occurredAt]
    assert_equal({ count: 1 }, hash[:friends])
    trade = hash[:trades].sole
    assert_equal [ "accepted", [ { slug: "tin-soldier", season: 1, quantity: 1 } ] ], trade.values_at(:status, :offered)
    assert_equal %i[status proposedAt closedAt lastOpenedAt offered], trade.keys
    assert_no_database_id(hash)
    assert_names_nobody_else(hash, @friend)
  end

  test "each pack lists how it was revealed, null until its last card is face up and for an unopened pack" do
    first = create_pack(@player, available_at: 3.minutes.ago)
    second = create_pack(@player, available_at: 2.minutes.ago)
    unopened = create_pack(@player, available_at: 1.minute.from_now)
    Game::OpenPack.new.call(player: @player).value!
    Game::RecordReveal.new.call(player: @player, token: first.token, mode: "all").value!
    Game::OpenPack.new.call(player: @player).value!

    packs = export.to_h[:packs].index_by { it[:token] }

    assert_equal "all", packs.fetch(first.token)[:revealMode]
    assert_nil packs.fetch(second.token)[:revealMode]
    assert packs.fetch(unopened.token).key?(:revealMode)
    assert_nil packs.fetch(unopened.token)[:revealMode]
  end

  test "an empty player's export holds every section, empty" do
    hash = export.to_h

    assert_equal SECTIONS, hash.keys
    %i[collection showcase packs dailyBonusDays goalRewardWeeks weeklyContributions setTiers firstDiscoveries feedEntries
       feedReactions achievements serviceGrades serviceStandings serviceSnapshots committeeSeats promotionNotices seatNotices pioneerWeeks trades customSets followedSets goals decks seasonDecks seasonRatings duels ongoingDuels picoinEntries listings bids buyOrders salesToOrders archivePurchases boughtSlots dailyPixelPlays missions squadWars messages
       reportsFiled reportsReceived moderationDecisions].each { assert_equal [], hash[it], it }
    assert_equal 0, hash[:goalsCompleted]
    assert_equal [ 0, 0 ], hash.values_at(:profilesViewed, :profileVisitsReceived)
    assert_nil hash[:codeContributionGrantedAt]
    assert_nil hash[:discordMemberAt]
    assert_nil hash[:supporterGrantedAt]
    assert_equal({}, hash[:linksOpened])
    assert_equal({ available: 0, committed: 0 }, hash[:wallet])
    assert_equal({ count: 0 }, hash[:friends])
    assert_equal({ received: 0, sent: 0 }, hash[:pendingInvitations])
    assert_nil hash[:squad]
    assert_equal [], hash[:squadInvitations]
    assert_equal({ active: "standard", activeSeason: nil, unlocked: [] }, hash[:cardBacks])
    assert_equal "default", hash[:menuTheme]
    assert_nil hash[:steamLibrary]
    assert_no_database_id(hash)
  end

  test "the player's decks are listed by name with their cards by slug and season in slot order, never another player's" do
    deck = Game::Deck.create!(player_id: @player.id, name: "Vieux briscards")
    Game::DeckCard.insert_all!([ [ @rare, 1 ], [ @portal, 2 ] ].map do |card_season_id, slot|
      { deck_id: deck.id, card_season_id:, card_id: Catalog::CardSeasonFacts.call.where(id: card_season_id).pick(:card_id), slot: }
    end)
    Game::Deck.create!(player_id: @friend.id, name: "Secret garden")

    hash = export.to_h

    assert_equal [ { name: "Vieux briscards", cards: [ { slug: "blue-depths", season: 1 }, { slug: "portal", season: 1 } ] } ], hash[:decks]
    assert_not_includes hash.to_json, deck.token
    assert_not_includes hash.to_json, "Secret garden"
    assert_no_database_id(hash)
  end

  test "the player's own sets are listed by token, name, kind and games, by slug in the order picked, never the library or another player's" do
    portal, rare, common = %i[portal rare_card common_card].map { catalog_cards(it).id }
    mine = Game::CreateCustomSet.new.call(player: @player, name: "Mes favoris", card_ids: [ rare, portal, common ]).value!
    library = create_library_set(@player, card_ids: [ portal ])
    theirs = Game::CreateCustomSet.new.call(player: @friend, name: "Secret garden", card_ids: [ rare, portal, common ]).value!

    hash = export.to_h

    favourites = hash[:customSets].sole
    assert_equal [ mine.token, "Mes favoris", "custom" ], favourites.values_at(:token, :name, :kind)
    assert_equal %w[blue-depths portal tin-soldier], favourites[:games].map { it[:slug] }
    assert_equal "Portal", favourites[:games].second[:title]
    assert_equal mine.created_at.utc.iso8601, favourites[:createdAt]
    assert_equal library.token, hash[:steamLibrary][:token]
    assert_not_includes hash[:customSets].to_json, library.token
    assert_not_includes hash.to_json, theirs.token

    Game::ShowCustomSet.new.call(player: @friend, token: theirs.token).value!
    Game::FollowCustomSet.new.call(player: @player, token: theirs.token).value!
    assert_equal [ theirs.token ], export.to_h[:followedSets].map { it[:token] }
    assert_not_includes hash.to_json, "Secret garden"
    assert_no_database_id(hash)
  end

  test "a synced Steam library gets its own section: token, dates and games by slug and title in the order stored" do
    library = create_library_set(@player, card_ids: %i[rare_card portal].map { catalog_cards(it).id }, synced_at: Time.utc(2026, 10, 13, 4))

    hash = export.to_h

    assert_equal({ token: library.token, createdAt: library.created_at.utc.iso8601, syncedAt: "2026-10-13T04:00:00Z", notSharedSince: nil,
      games: [ { slug: "blue-depths", title: "Profondeurs bleues" }, { slug: "portal", title: "Portal" } ] }, hash[:steamLibrary])
    assert_equal [], hash[:customSets]
    assert_no_database_id(hash)
  end

  test "a library Steam stopped sharing keeps its games and says since when" do
    create_library_set(@player, card_ids: [ catalog_cards(:portal).id ], library_private_since: Time.utc(2026, 10, 12, 4))

    library = export.to_h[:steamLibrary]

    assert_equal "2026-10-12T04:00:00Z", library[:notSharedSince]
    assert_equal [ "portal" ], library[:games].map { it[:slug] }
  end

  test "the profile carries the Steam games sync turned off" do
    @player.update!(steam_library_sync: false)

    assert_equal false, export(@player.reload).to_h[:profile][:steamLibrarySync]
  end

  test "the player's goals are listed in number order, a game set by kind and key, a custom set by token" do
    mine = Game::CreateCustomSet.new.call(player: @player, name: "Mes favoris", card_ids: %i[portal rare_card common_card].map { catalog_cards(it).id }).value!
    Game::AddGoal.new.call(player: @player, kind: "studio", key: "valve").value!
    Game::AddGoal.new.call(player: @player, custom_set: mine.token).value!
    Game::AddGoal.new.call(player: @friend, kind: "studio", key: "valve").value!

    goals = export.to_h[:goals]

    assert_equal [ { position: 1, setKind: "studio", setKey: "valve" }, { position: 2, customSet: mine.token } ], goals.map { it.except(:createdAt) }
    assert goals.all? { it[:createdAt].present? }
    assert_no_database_id(export.to_h)
  end

  test "the export names the card backs unlocked and the active one" do
    unlock_card_back!(@player, "set-theme-rpg", at: Time.utc(2026, 10, 10, 8))
    Game::ChooseCardBack.new.call(player: @player, back: "set-theme-rpg").value!

    hash = export.to_h

    assert_equal({ active: "set-theme-rpg", activeSeason: nil, unlocked: [ { back: "set-theme-rpg", unlockedAt: "2026-10-10T08:00:00Z" } ] }, hash[:cardBacks])
  end

  test "the export names the active menu theme, and the default one once it is taken off" do
    set_id = insert_set([], {}, key: "rpg")
    record_set_tier!(@player, set_id, "complete")
    Game::ChooseMenuTheme.new.call(player: @player, theme: "rpg").value!

    assert_equal "rpg", export.to_h[:menuTheme]

    Game::ChooseMenuTheme.new.call(player: @player, theme: nil).value!

    assert_equal "default", export.to_h[:menuTheme]
  end

  test "one player's export holds none of another's cards, packs, name, token or code" do
    theirs = create_pack(@friend, cards: Array.new(5, @rare), available_at: 2.minutes.ago)
    Game::OpenPack.new.call(player: @friend).value!
    create_pack(@player, cards: Array.new(5, @common), available_at: 2.minutes.ago)
    Game::OpenPack.new.call(player: @player).value!

    hash = export.to_h

    assert_equal [ "tin-soldier" ], hash[:collection].map { it[:slug] }
    assert_not_includes hash.to_json, theirs.token
    assert_not_includes hash.to_json, "blue-depths"
    assert_names_nobody_else(hash, @friend)
    assert_no_database_id(hash)
  end

  test "a moderated player sees the reports against them and the decisions, never the reporter or the staff member" do
    assert Accounts::ReportPlayer.new.call(reporter: @friend, reported: @player, reason: "inappropriate_name").success?
    assert Accounts::ReportPlayer.new.call(reporter: @player, reported: @friend, reason: "cheating").success?
    assert Accounts::BanPlayer.new.call(staff: @staff, player: @player, reason: "Offensive name").success?
    assert Accounts::UnbanPlayer.new.call(staff: @staff, player: @player.reload).success?

    hash = export(@player.reload).to_h

    received = hash[:reportsReceived].sole
    assert_equal "inappropriate_name", received[:reason]
    assert received[:createdAt]
    assert received[:handledAt]
    assert_equal [ "cheating" ], hash[:reportsFiled].map { it[:reason] }
    assert_equal [ "profile" ], hash[:reportsFiled].map { it[:subject] }
    assert_equal [ [ "ban", "Offensive name" ], [ "unban", nil ] ], hash[:moderationDecisions].map { it.values_at(:kind, :reason) }
    assert hash[:moderationDecisions].all? { it[:createdAt] }
    assert_names_nobody_else(hash, @friend, @staff)
    assert_no_database_id(hash)
  end

  test "the reactions a player made are listed by the entry's token and the reaction, never who else reacted" do
    mine = feed_entry_of(@friend)
    other = feed_entry_of(@staff)
    react(@player, mine, "heart")
    react(@friend, mine, "wow")
    react(@staff, other, "gg")

    hash = export.to_h

    reaction = hash[:feedReactions].sole
    assert_equal({ reaction: "heart", entry: mine.token, entryKind: "repost", reactedAt: reaction[:reactedAt] }, reaction)
    assert reaction[:reactedAt]
    assert_no_database_id(hash)
    assert_names_nobody_else(hash, @friend, @staff)
    assert_equal [ "wow" ], export(@friend).to_h[:feedReactions].map { it[:reaction] }
  end

  test "the file is named by the UTC day of the export" do
    assert_equal "gameble-export-2026-10-14.json", export.filename
    assert_equal "gameble-export-2026-10-15.json", PlayerExport.new(@player, locale: :en, now: Time.utc(2026, 10, 15, 0, 5)).filename
  end

  test "the player's grades, standings, snapshots, seats, notices and pioneer weeks are exported, and nobody else's" do
    [ [ @player, "archives", 3 ], [ @friend, "bourse", 4 ] ].each do |player, service, grade|
      give_grade!(player, service, grade)
      standing!(player, service, figure: 30, percentile: 80)
      service_snapshot!(player, service, week_start: Date.new(2026, 10, 5), figure: 20, percentile: 70)
      seat!(service, 2, player)
      promotion_notice!(player, service, grade)
      seat_notice!(player, 2)
      weekly_pioneer!(player, Date.new(2026, 9, 28) + (player == @player ? 0 : 7))
    end

    hash = export.to_h

    assert_equal [ [ "archives", 3 ] ], hash[:serviceGrades].map { it.values_at(:service, :grade) }
    assert_equal [ [ "archives", 30, 80 ] ], hash[:serviceStandings].map { it.values_at(:service, :figure, :percentile) }
    assert_equal [ { week: "2026-10-05", service: "archives", figure: 20, percentile: 70 } ], hash[:serviceSnapshots]
    assert_equal [ { service: "archives", season: 2 } ], hash[:committeeSeats]
    assert_equal [ [ "archives", 3 ] ], hash[:promotionNotices].map { it.values_at(:service, :grade) }
    assert_equal [ 2 ], hash[:seatNotices].map { it[:season] }
    assert_equal [ "2026-09-28" ], hash[:pioneerWeeks]
    assert [ *hash[:serviceGrades].pluck(:reachedAt), *hash[:serviceStandings].pluck(:updatedAt), *hash[:promotionNotices].pluck(:createdAt), *hash[:seatNotices].pluck(:createdAt) ].all?
    assert_not_includes hash.to_json, "bourse"
    assert_no_database_id(hash)
    assert_names_nobody_else(hash, @friend)
  end

  test "a promotion entry names its service and grade" do
    promotion_entry!(@player, "archives", 3, now: Time.utc(2026, 12, 2, 1))

    promotion = export.to_h[:feedEntries].find { it[:kind] == "promotion" }

    assert_equal({ kind: "promotion", service: "archives", grade: 3, occurredAt: "2026-12-02T01:00:00Z" }, promotion)
  end
end
