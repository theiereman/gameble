require "test_helper"
require_relative "../support/game_packs"
require_relative "../support/game_trades"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"
require_relative "../support/feed_reactions"
require_relative "../support/supporters"

# The activity feed, readable without an account: newest pulls and first
# discoveries first, under the All and Friends tabs (Friends a player's)
# and the type filters; a GET writes nothing. Each test reads it as a
# stranger to every player it shows, unless it signs one of them in.
class FeedsControllerTest < ActionDispatch::IntegrationTest
  include GamePacks
  include GameTrades
  include GameSets
  include SteamSignIn
  include FeedReactions
  include Supporters

  setup do
    @player = accounts_players(:player)
    @player.update!(persona_name: "Hugo")
    sign_in_new_player("76561197960287990")
  end

  def open_epic(player = @player)
    create_pack(player, cards: [ fixture_tier_ids[3] ] * 5)
    Game::OpenPack.new.call(player:).value!
  end

  def befriend(first, second)
    Game::Friendship.create!(low_player_id: [ first.id, second.id ].min, high_player_id: [ first.id, second.id ].max)
  end

  def friends_and_strangers
    @friend = accounts_players(:moderator).tap { it.update!(persona_name: "Sam") }
    @stranger = accounts_players(:administrator).tap { it.update!(persona_name: "Léa") }
    befriend(@player, @friend)
    [ @player, @friend, @stranger ].each { open_epic(it) }
    sign_in(@player)
  end

  def names = css_select(".feed__sentence .feed__name").map(&:text).uniq.sort

  test "a stranger reads the pulls of Epic or better, each linking its player and game, with no discovery chip" do
    open_epic

    get feed_path(locale: :en)

    assert_response :success
    assert_select "main h1", "Activity feed"
    assert_select ".feed__tab[aria-current]", "All"
    assert_select ".feed__filter[aria-current]", "Everything"
    assert_select ".feed__entry:not(.feed__entry--set)", 5
    assert_select ".feed__entry--filler", 0
    assert_select ".feed__sentence .feed__name", text: "Hugo"
    assert_select ".feed__tag--epic", /Epic/
    assert_select ".feed__sentence a.feed__name[href^=?]", "/en/brothers/"
    assert_select ".feed__sentence a.feed__game[href=?]", card_path(locale: :en, slug: "portal")
    assert_select "[style]", 0
    assert_select ".feed__chip", 0
  end

  test "each entry also carries the post a phone shows; All without a filter listens to the public stream, its list named for new entries, with a polite status line" do
    open_epic

    get feed_path(locale: :fr)

    assert_select ".feed__entry:not(.feed__entry--set)" do |entries|
      entries.each do |entry|
        assert_select entry, ".feed__byline .feed__avatar"
        assert_select entry, ".feed__byline .feed__name", "Hugo"
        assert_select entry, ".feed__headline .feed__headline-kicker", /\A(A tiré|Première découverte)\z/
        assert_select entry, ".feed__headline .feed__headline-title a.feed__game"
      end
    end
    assert_select ".feed__entry--epic", 5
    assert_select ".feed__entry--decor-pull, .feed__entry--decor-discovery", 5
    assert_equal %w[live:fr], stream_names
    assert_select "section.feed[data-controller=feed-announcer]"
    assert_select "section.feed[data-controller=feed-announcer]" do |section|
      templates = JSON.parse(section.sole["data-feed-announcer-templates-value"])
      assert_equal "3 nouvelles entrées dans le fil.", templates["other"].sub("%{count}", "3")
      assert_equal "1 nouvelle entrée dans le fil.", templates["one"]
      assert templates["zero"]
    end
    assert_select "ul#feed-entries.feed__list[data-feed-announcer-target=list] > li.feed__entry", 6
    assert_select ".feed p.visually-hidden[role=status][data-feed-announcer-target=status]", text: ""
  end

  test "a supporter's entries carry the VIP badge after their name, asked in one query whatever the number of entries" do
    sam = accounts_players(:moderator).tap { it.update!(persona_name: "Sam") }
    grant_supporter(@player)
    2.times { open_epic }
    open_epic(sam)

    assert_queries_match(/supporter_at/, count: 1) { get feed_path(locale: :en) }

    assert_select ".feed__entry:not(.feed__entry--set)", 15
    pulls = ".feed__entry:not(.feed__entry--set)"
    badged = css_select("#{pulls} .feed__sentence a.feed__name + .supporter-badge.supporter-badge--compact")
    assert_equal 10, badged.size
    assert_equal [ "Hugo" ], badged.map { it.previous_element.text }.uniq
    assert_select "#{pulls} .feed__who a.feed__name + .supporter-badge", 10
    assert_select "#{pulls} .feed__sentence .supporter-badge[aria-label=?]", "VIP, Donated on Tipeee", 10
  end

  test "a trade's headline names the partner and both games" do
    open_epic
    trade_with(accounts_players(:moderator).tap { it.update!(persona_name: "Sam") })

    get feed_path(locale: :en, filter: "trades")

    assert_select ".feed__headline-kicker", "Trade with Sam"
    assert_select ".feed__headline-title", "Portal for Blue Depths"
    assert_select ".feed__entry[class*=feed__entry--epic]", 0
    assert_select ".feed__entry--decor-trade", 1
  end

  test "an empty feed says so" do
    get feed_path(locale: :en)

    assert_response :success
    assert_select ".feed__empty", "Nothing here yet."
  end

  test "a hidden player's pull is not shown" do
    open_epic
    @player.update!(visibility: :private)

    get feed_path(locale: :en)

    assert_select ".feed__entry", 0
  end

  test "a GET writes no row" do
    open_epic

    assert_no_difference -> { Game::FeedEntry.count + Rails.configuration.event_store.read.count + Game::Pack.count } do
      get feed_path(locale: :en)
    end
  end

  test "each kind of entry but the sets, the verdict, the duel stats and the Direction's announcements has its filter" do
    assert_equal Game::FeedEntry::KINDS - %w[set verdict duel_stats promotion reorganisation nomination], FeedsController::FILTERS.values
  end

  test "pulls shows the pulls under the chosen filter and keeps the tab" do
    open_epic

    get feed_path(locale: :en, filter: "pulls")

    assert_response :success
    assert_select ".feed__filter[aria-current]", "Pulls"
    assert_select ".feed__entry", 5
  end

  test "a filter with nothing says so, in French and English" do
    open_epic

    %w[discoveries trades reposts].each do |filter|
      get feed_path(locale: :fr, filter:)
      assert_select ".feed__entry", 0
      assert_select ".feed__empty", "Rien pour l'instant dans ce filtre."
    end

    get feed_path(locale: :en, filter: "trades")
    assert_select ".feed__empty", "Nothing in this filter yet."
  end

  test "an unknown filter is the whole feed" do
    open_epic

    get feed_path(locale: :en, filter: "bogus")

    assert_response :success
    assert_select ".feed__filter[aria-current]", "Everything"
    assert_select ".feed__entry", 6
    assert_select ".feed__entry--set", 1
  end

  test "a private or banned player's pulls are gone under a filter" do
    open_epic
    @player.update!(visibility: :private)

    get feed_path(locale: :en, filter: "pulls")
    assert_select ".feed__entry", 0

    @player.update!(visibility: :public, banned_at: Time.current)
    get feed_path(locale: :en, filter: "pulls")
    assert_select ".feed__entry", 0
    assert_select ".feed__empty", "Nothing in this filter yet."
  end

  test "a first discovery shows with its gold chip under the whole feed and Discoveries, in French and English" do
    rare = fixture_tier_ids[2]
    Game::FirstDiscovery.where(card_season_id: rare).delete_all
    create_pack(@player, cards: [ rare ] * 5)
    Game::OpenPack.new.call(player: @player).value!

    get feed_path(locale: :fr)
    assert_select ".feed__entry", 1
    assert_select ".feed__entry--filler", 0
    assert_select ".feed__meta .feed__chip", "Première découverte"
    assert_select ".feed__sentence", /trouvée par Hugo pour la première fois dans la communauté/

    get feed_path(locale: :en, filter: "discoveries")
    assert_select ".feed__filter[aria-current]", "Discoveries"
    assert_select ".feed__meta .feed__chip", "First discovery"
    assert_select ".feed__sentence", /found by Hugo for the first time in the community/

    get feed_path(locale: :en, filter: "pulls")
    assert_select ".feed__entry", 0
  end

  test "an entry's time is the instant in UTC, for the browser to show in its own time" do
    travel_to(Time.utc(2026, 10, 14, 23, 30)) { open_epic }

    get feed_path(locale: :fr)

    assert_select ".feed__entry time.feed__time[datetime='2026-10-14T23:30:00Z'][data-controller=local-time][data-local-time-style-value=datetime]",
      text: "2026-10-14 23:30 UTC"
  end

  def repost(card_season_id)
    Game::Holding.create!(player_id: @player.id, card_season_id:, quantity: 1)
    Game::RepostCard.new.call(player: @player, card_season_id:).value!
  end

  test "a repost reads as a sentence with the REPOST tag and its thumbnail framed in its rarity, in French and English" do
    repost(catalog_card_seasons(:portal_one).id)

    get feed_path(locale: :fr)
    assert_select ".feed__entry", 1
    assert_select ".feed__sentence", "Hugo a reposté Portal."
    assert_select ".feed__tag.feed__tag--repost", "Repost"
    assert_select ".feed__tag--epic", 0
    assert_select ".feed__chip", 0
    assert_select "a.feed__thumb.feed__thumb--framed.feed__thumb--epic[href=?]", card_path(locale: :fr, slug: "portal")

    get feed_path(locale: :en)
    assert_select ".feed__sentence", "Hugo reposted Portal."
    assert_select "[style]", 0
  end

  test "Reposts shows only the reposts, each with its tag" do
    open_epic
    repost(catalog_card_seasons(:common_card_one).id)

    get feed_path(locale: :en, filter: "reposts")

    assert_select ".feed__filter[aria-current]", "Reposts"
    assert_select ".feed__entry", 1
    assert_select ".feed__entry .feed__tag--repost", 1
    assert_select ".feed__thumb--common", 1

    get feed_path(locale: :en)
    assert_select ".feed__entry", 7
    assert_select ".feed__entry:first-child .feed__sentence", "Hugo reposted Tin Soldier."
  end

  test "a hidden player's repost is not shown" do
    repost(catalog_card_seasons(:portal_one).id)
    @player.update!(visibility: :private)

    get feed_path(locale: :en, filter: "reposts")

    assert_select ".feed__entry", 0
  end

  test "All shows everyone's entries, current, beside Friends" do
    friends_and_strangers

    get feed_path(locale: :en)

    assert_equal %w[All Friends], css_select(".feed__tabs .feed__tab").map { |tab| tab.text.strip }
    assert_select ".feed__tabs[aria-label=?]", "Whose events"
    assert_select ".feed__tab[aria-current]", count: 1, text: "All"
    assert_select "a.feed__tab[href=?]", feed_path(locale: :en, tab: "friends"), text: "Friends"
    assert_equal %w[Hugo Léa Sam], names
  end

  test "the tabs, the six types inline and one chip naming the type in force share the controls; the types also wait in a bottom sheet" do
    get feed_path(locale: :en, filter: "trades")

    assert_select ".feed__controls", 1
    assert_select ".feed__controls > nav", 2
    assert_select ".feed__controls > nav:first-child.feed__tabs"
    assert_select ".feed__controls > nav.feed__tabs + nav.feed__filters.feed__filters--inline[aria-label=?]", "Filter by type"
    assert_equal %w[Everything Pulls Discoveries Trades Reposts Sales], css_select(".feed__controls .feed__filter").map { it.text.strip }
    assert_select ".feed__controls a.filter-chip", 9
    assert_select ".feed__controls > a.filter-chip.feed__type-opener:last-child[href='#feed-types'][aria-haspopup=dialog][aria-controls=feed-types]" \
      "[data-bottom-sheet-opens=feed-types] > .filter-chip__text", "Type: Trades"
    assert_select ".feed__controls .filter-chip[aria-current=true]", 2
    assert_select ".feed__tab.filter-chip[aria-current=true]", "All"
    assert_select ".feed__controls .feed__filter[aria-current=true]", "Trades"
    assert_select "dialog#feed-types.bottom-sheet[aria-labelledby=feed-types-title]" do
      assert_select "#feed-types-title", "Filter by type"
      assert_select "nav.feed__filters[aria-label=?]", "Filter by type"
      assert_equal %w[Everything Pulls Discoveries Trades Reposts Sales], css_select("dialog#feed-types .feed__filter").map { it.text.strip }
      assert_select "a.feed__filter.filter-chip > .filter-chip__text", 6
      assert_select ".feed__filter[aria-current=true]", count: 1, text: "Trades"
    end
    assert_select ".feed__controls .segmented, .feed__controls .segmented__option", false
    assert_select "[data-controller~=current-chips]", false
    assert_select "[style]", 0
  end

  test "the type sheet's links keep the tab and the tabs keep the type, the opener naming the type in French" do
    friends_and_strangers

    get feed_path(locale: :fr, tab: "friends", filter: "reposts")

    assert_select ".feed__type-opener .filter-chip__text", "Type\u202f: Reposts"
    assert_select "dialog#feed-types a.feed__filter[href=?]", feed_path(locale: :fr, tab: "friends"), text: "Tout"
    %w[pulls discoveries trades reposts].each do |filter|
      assert_select "dialog#feed-types a.feed__filter[href=?]", feed_path(locale: :fr, tab: "friends", filter:)
    end
    assert_select "a.feed__tab[href=?]", feed_path(locale: :fr, filter: "reposts"), text: "Tous"
    assert_select "a.feed__tab[href=?][aria-current=true]", feed_path(locale: :fr, tab: "friends", filter: "reposts"), text: "Amis"

    get feed_path(locale: :fr)
    assert_select ".feed__type-opener .filter-chip__text", "Type\u202f: Tout"
  end

  test "Friends shows only the friends' entries, not the player's own nor a stranger's" do
    friends_and_strangers

    get feed_path(locale: :en, tab: "friends")

    assert_response :success
    assert_select ".feed__tab[aria-current]", count: 1, text: "Friends"
    assert_select ".feed__entry", 6
    assert_equal %w[Sam], names
    assert_select ".feed__no-friends", 0
  end

  test "Friends · Pulls shows the friends' pulls, each row keeping the other's choice" do
    friends_and_strangers
    add_repost(@friend)

    get feed_path(locale: :fr, tab: "friends", filter: "pulls")

    assert_select ".feed__tab[aria-current]", "Amis"
    assert_select ".feed__filter[aria-current]", "Tirages"
    assert_select ".feed__entry", 5
    assert_select ".feed__tag--repost", 0
    assert_equal %w[Sam], names
    assert_select "a.feed__tab[href=?]", feed_path(locale: :fr, filter: "pulls"), text: "Tous"
    assert_select "a.feed__tab[href=?]", feed_path(locale: :fr, tab: "friends", filter: "pulls"), text: "Amis"
    assert_select "a.feed__filter[href=?]", feed_path(locale: :fr, tab: "friends"), text: "Tout"
    %w[pulls discoveries trades reposts].each do |filter|
      assert_select "a.feed__filter[href=?]", feed_path(locale: :fr, tab: "friends", filter:)
    end

    get feed_path(locale: :fr, tab: "friends", filter: "reposts")
    assert_select ".feed__entry", 1
    assert_select ".feed__sentence", "Sam a reposté Portal."
  end

  test "Friends without a friend invites to add some, in French and English" do
    open_epic
    sign_in(@player)

    get feed_path(locale: :fr, tab: "friends")

    assert_response :success
    assert_select ".feed__entry", 0
    assert_select ".feed__empty", 0
    assert_select ".feed__no-friends" do
      assert_select "p", "Ajoutez des amis pour suivre leurs tirages."
      assert_select "a.button.button--primary[href=?]", friends_path(locale: :fr), "Ajouter des amis"
    end

    get feed_path(locale: :en, tab: "friends", filter: "trades")
    assert_select ".feed__no-friends p", "Add friends to follow their pulls."
    assert_select ".feed__no-friends a[href=?]", friends_path(locale: :en), "Add friends"
  end

  test "Friends with friends but nothing under the filter says the filter's empty line" do
    friends_and_strangers

    get feed_path(locale: :en, tab: "friends", filter: "trades")

    assert_select ".feed__entry", 0
    assert_select ".feed__no-friends", 0
    assert_select ".feed__empty", "Nothing in this filter yet."
  end

  test "a private friend's entries are absent from the Friends tab" do
    friends_and_strangers
    @friend.update!(visibility: :private)

    get feed_path(locale: :en, tab: "friends")

    assert_select ".feed__entry", 0
    assert_select ".feed__empty", "Nothing here yet."
  end

  test "a visitor reads All with its filters and its live stream, filtered by visibility as anyone's" do
    open_epic
    hidden = accounts_players(:administrator).tap { it.update!(persona_name: "Léa", visibility: :private) }
    open_epic(hidden)
    reset!

    get feed_path(locale: :fr)

    assert_response :success
    assert_select "main h1", "Fil d'activité"
    assert_select ".top-bar__title", "Activité"
    assert_equal %w[Hugo], names
    assert_select ".feed__tab[aria-current]", "Tous"
    assert_equal %w[live:fr], stream_names
    assert_select "ul#feed-entries"

    get feed_path(locale: :en, filter: "pulls")

    assert_response :success
    assert_select ".feed__filter[aria-current]", "Pulls"
    assert_select ".feed__entry", 5
    assert_equal %w[Hugo], names
  end

  test "a visitor's Friends tab is greyed and disabled; a friends query reads All" do
    open_epic
    reset!

    get feed_path(locale: :fr, tab: "friends", filter: "pulls")

    assert_response :success
    assert_select ".feed__tab[aria-current]", count: 1, text: "Tous"
    assert_select ".feed__controls .feed__tabs button.feed__tab.filter-chip[type=button][disabled]", "Amis"
    assert_select "a.feed__tab", count: 1
    assert_select "a[href*='tab=friends']", false
    assert_select "a[href$='/friends']", false
    assert_select ".feed__no-friends", false
    assert_select ".feed__entry", 5
    assert_select "dialog#feed-types .feed__filter[href=?]", feed_path(locale: :fr, filter: "trades")
    assert_select ".feed__controls a.feed__type-opener[href='#feed-types']", "Type\u202f: Tirages"
  end

  test "a visitor's back leads to the landing; a player's leads to the bridge" do
    reset!

    get feed_path(locale: :fr)

    assert_select ".top-bar__phone-back", false
    assert_select ".top-bar__start > a.top-bar__bridge[href='/fr']"
    assert_select "a.top-bar__phone-back", false

    sign_in(@player)
    get feed_path(locale: :fr)

    assert_select "a.top-bar__phone-back[href='/fr']", /Pont/
    assert_select "a.feed__tab[href=?]", feed_path(locale: :fr, tab: "friends"), text: "Amis"
    assert_select "button.feed__tab", false
  end

  test "an unknown tab is All" do
    friends_and_strangers

    get feed_path(locale: :en, tab: "zzz")

    assert_select ".feed__tab[aria-current]", "All"
    assert_equal %w[Hugo Léa Sam], names
  end

  # The page's public streams, without the signed-in player's own.
  def stream_names
    all_stream_names.grep_v(/\Areactions:/)
  end

  def all_stream_names
    css_select("turbo-cable-stream-source:not([channel=PlayerStreamChannel])").map { Turbo::StreamsChannel.verified_stream_name(it["signed-stream-name"]) }
  end

  test "an empty All keeps its live list for the first entry, beside the empty line" do
    get feed_path(locale: :en)

    assert_select "ul#feed-entries", 1
    assert_select "ul#feed-entries > li", 0
    assert_select ".feed__empty", "Nothing here yet."
    assert_equal %w[live:en], stream_names
  end

  test "a filtered view and the Friends tab are read at render: no stream, no live announcer, no status line" do
    friends_and_strangers

    { feed_path(locale: :en, filter: "pulls") => 15, feed_path(locale: :en, tab: "friends") => 6 }.each do |path, entries|
      get path
      assert_select ".feed__entry", entries
      assert_select ".feed [role=status]:not(#reaction-status), [data-controller=feed-announcer]", 0
      assert_equal [], stream_names, path
    end
  end

  def add_repost(player)
    card_season_id = catalog_card_seasons(:portal_one).id
    Game::Holding.find_or_create_by!(player_id: player.id, card_season_id:) { it.quantity = 1 }
    Game::RepostCard.new.call(player:, card_season_id:).value!
  end

  def trade_with(partner)
    conclude_trade(@player, partner, offer: { catalog_card_seasons(:portal_one).id => 1 },
      request: { catalog_card_seasons(:rare_card_one).id => 1 })
  end

  test "a trade reads as both players trading their best cards, both thumbnails framed, with the Trade tag, under All and Trades" do
    open_epic
    trade_with(accounts_players(:moderator).tap { it.update!(persona_name: "Sam") })

    get feed_path(locale: :fr, filter: "trades")
    assert_select ".feed__filter[aria-current]", "Échanges"
    assert_select ".feed__entry", 1
    assert_select ".feed__sentence", "Hugo et Sam ont échangé Portal contre Profondeurs bleues"
    assert_select ".feed__tag.feed__tag--trade", /Échange/
    assert_select ".feed__tag.feed__tag--trade .pixel-icon"
    assert_select ".feed__thumbs a.feed__thumb.feed__thumb--framed.feed__thumb--epic[href=?]", card_path(locale: :fr, slug: "portal")
    assert_select ".feed__thumbs a.feed__thumb.feed__thumb--framed.feed__thumb--rare", 1
    assert_select ".feed__tag--epic", 0

    get feed_path(locale: :en)
    assert_select ".feed__entry", 8, "five pulls, the trade, and each player's completion of the Valve set"
    assert_select ".feed__entry:first-child .feed__sentence", "Hugo and Sam traded Portal for Blue Depths"
    assert_select ".feed__entry:first-child .feed__tag--trade", /Trade/
    assert_select "[style]", 0
  end

  test "a trade with a hidden player is not shown to a stranger" do
    sam = accounts_players(:moderator)
    trade_with(sam)
    sam.update!(visibility: :friends_only)

    get feed_path(locale: :en, filter: "trades")
    assert_select ".feed__entry", 0

    get feed_path(locale: :en)
    assert_select ".feed__entry", 0
  end

  test "Friends shows a trade with a friend on either side, under Trades too" do
    friend = accounts_players(:moderator).tap { it.update!(persona_name: "Sam") }
    viewer = accounts_players(:administrator)
    befriend(viewer, friend)
    friend.update!(visibility: :friends_only)
    trade_with(friend)
    sign_in(viewer)

    get feed_path(locale: :en, tab: "friends", filter: "trades")
    assert_select ".feed__entry", 1
    assert_select ".feed__sentence", "Hugo and Sam traded Portal for Blue Depths"

    get feed_path(locale: :en, tab: "friends")
    assert_equal [ "Hugo and Sam traded Portal for Blue Depths", "Sam completes the Valve set." ],
      css_select(".feed__entry .feed__sentence").map(&:text)
  end

  def record_legacy_tier_entry(player, set_id, tier)
    Game::FeedEntry.create!(kind: "set", player_id: player.id, set_id:, tier:, set_count: 1, notable: true, occurred_at: Time.current)
  end

  def reach_roguelike_silver(player = @player)
    common, uncommon, rare, = fixture_tier_ids
    theme = insert_set([ common, uncommon, rare, *unheld_cards(2) ], { silver: 2, gold: 3, complete: 5 })
    Game::Holding.create!(player_id: player.id, card_season_id: uncommon, quantity: 1)
    create_pack(player, cards: [ common ] * 5)
    Game::OpenPack.new.call(player:).value!
    record_legacy_tier_entry(player, theme, "silver")
  end

  test "a stranger reads a set reached naming the player, the set and the tier's badge in the headline, with no thumbnail" do
    reach_roguelike_silver

    get feed_path(locale: :en)

    assert_select ".feed__entry.feed__entry--set", 1 do
      assert_select ".feed__sentence", "Hugo reaches silver in the Roguelike set."
      assert_select ".feed__headline-kicker", /\AReaches\s*Silver\z/
      assert_select ".feed__headline-kicker .feed__tag.feed__tier--silver", "Silver"
      assert_select ".feed__tier-notches i", 2
      assert_select ".feed__tier", 1
      assert_select ".feed__thumb, .card", 0
    end
    assert_select "[style]", 0

    get feed_path(locale: :fr)
    assert_select ".feed__entry--set .feed__sentence", "Hugo atteint l'argent du set Roguelike."
    assert_select ".feed__entry--set .feed__headline-kicker", /\AAtteint\s*Argent\z/
  end

  test "a rank reached shows its rank's badge in the headline only, behind its rank's mark" do
    common, uncommon, rare, legendary = fixture_tier_ids.values_at(0, 1, 2, 4)
    theme = insert_set([ common, uncommon, rare, legendary, fixture_tier_ids[3] ], Catalog::TierTable.tiers(5))
    [ uncommon, rare ].each { Game::Holding.create!(player_id: @player.id, card_season_id: it, quantity: 1) }
    create_pack(@player, cards: [ common ] * 5)
    Game::OpenPack.new.call(player: @player).value!
    record_legacy_tier_entry(@player, theme, "master")

    get feed_path(locale: :en)

    assert_select ".feed__entry.feed__entry--set", 1 do
      assert_select ".feed__sentence", "Hugo reaches the Master tier in the Roguelike set."
      assert_select ".feed__headline-kicker", /\AReaches the\s*Master\s*tier\z/
      assert_select ".feed__headline-kicker .feed__tag.feed__tier--master", "Master"
      assert_select ".feed__tier-mark > svg.pixel-icon.rank-mark.rank-mark--master.rank-mark--fine[aria-hidden=true]", 1
      assert_select ".feed__tier-notches", 0
      assert_select ".feed__tier", 1
    end

    get feed_path(locale: :fr)
    assert_select ".feed__entry--set .feed__sentence", "Hugo atteint le palier Maître du set Roguelike."
    assert_select ".feed__entry--set .feed__headline-kicker", /\AAtteint le palier\s*Maître\z/
  end

  test "a private player's set line is not shown, and no filter is for sets" do
    reach_roguelike_silver
    @player.update!(visibility: :private)

    get feed_path(locale: :en)
    assert_select ".feed__entry", 0

    @player.update!(visibility: :public)
    %w[pulls discoveries trades reposts].each do |filter|
      get feed_path(locale: :en, filter:)
      assert_select ".feed__entry--set", 0
    end
  end

  def add_pulls(count)
    pack = create_pack(@player)
    from = 1.hour.ago
    rows = Array.new(count) do |index|
      at = from + index.seconds
      { kind: "pull", player_id: @player.id, pack_id: pack.id, card_season_id: fixture_tier_ids[3], position: index, rarity: 4,
        notable: true, occurred_at: at, created_at: at, updated_at: at }
    end
    Game::FeedEntry.insert_all!(rows)
  end

  def next_link = css_select(".feed__pages a[rel=next]").first

  test "a feed longer than a page links to the older entries with an opaque cursor, opened as a page without JavaScript and as a stream carrying the bars with it" do
    add_pulls(Game::FeedEntries::LIMIT + 5)

    get feed_path(locale: :en)

    assert_select ".feed__list#feed-entries > .feed__entry", Game::FeedEntries::LIMIT
    assert_select ".feed__pages[data-next-page-target=pages] a[rel=next][href*=\"cursor=\"]", 1
    href = next_link["href"]
    cursor = Rack::Utils.parse_query(URI(href).query)["cursor"]
    assert_no_match(/\d{4}-\d{2}-\d{2}/, cursor)
    assert_no_match(/\d{10}/, cursor)

    get href
    assert_response :success
    assert_select ".feed__entry", 5
    assert_select ".feed__pages", 0
    assert_select "section.feed[data-controller=feed-announcer]", 0

    get href, headers: { "Accept" => Mime[:turbo_stream].to_s }
    assert_equal Mime[:turbo_stream], response.media_type
    assert_select "turbo-stream[action=append][target=feed-entries] .feed__entry", 5
    assert_select "turbo-stream[action=append][target=feed-entries] .feed__entry .feed__reactions", 5
    assert_select "turbo-stream[action=replace][target=feed-pages]"
  end

  def newer_link = css_select("#feed-newer a[rel=prev]").first

  def entry_ids = css_select(".feed__entry").map { it["id"] }

  test "an entry on the first page opens the live feed as it is, that entry marked" do
    add_pulls(5)
    target = Game::FeedEntry.newest_first.second

    get feed_path(locale: :en, entry: target.token)

    assert_select ".feed__entry", 5
    assert_select "#entry-#{target.token}.feed__entry--target[aria-current=true]"
    assert_select ".feed__entry--target", 1
    assert_select "#feed-newer[hidden]"
    assert_select "section.feed[data-controller=feed-announcer]"
  end

  test "an entry deeper down opens the feed around it: a page of newer entries above, the older below, read at render" do
    add_pulls(Game::FeedEntries::LIMIT * 3)
    ordered = Game::FeedEntry.newest_first.to_a
    target = ordered[Game::FeedEntries::LIMIT * 2]

    get feed_path(locale: :en, entry: target.token)

    expected = ordered[Game::FeedEntries::LIMIT, Game::FeedEntries::LIMIT * 2].map { "entry-#{it.token}" }
    assert_equal expected, entry_ids
    assert_select "#entry-#{target.token}.feed__entry--target"
    assert_select "section.feed[data-controller=feed-announcer]", 0
    assert_select ".feed__newest[hidden] a.feed__newest-pill[href='/en/feed']", text: /Newest/
    assert_includes newer_link["href"], "newer="
    assert_nil next_link

    get newer_link["href"], headers: { "Accept" => Mime[:turbo_stream].to_s }
    assert_select "turbo-stream[action=prepend][target=feed-entries] .feed__entry", Game::FeedEntries::LIMIT
    assert_select "turbo-stream[action=prepend][target=feed-entries] #entry-#{ordered.first.token}"
    assert_select "turbo-stream[action=replace][target=feed-newer] template div#feed-newer[hidden]"
  end

  test "an entry nobody may see opens the feed's first page" do
    add_pulls(Game::FeedEntries::LIMIT + 5)
    target = Game::FeedEntry.newest_first.last
    @player.update!(visibility: :private)
    open_epic(accounts_players(:moderator))

    get feed_path(locale: :fr, entry: target.token)

    assert_response :success
    assert_select ".feed__entry--target", 0
    assert_nil newer_link
    get feed_path(locale: :fr, entry: "unknown")
    assert_select ".feed__entry--target", 0
  end

  test "the cursor keeps the filter" do
    add_pulls(Game::FeedEntries::LIMIT + 5)

    get feed_path(locale: :en, filter: "pulls")

    assert_includes next_link["href"], "filter=pulls"
  end

  test "a tampered cursor serves the first page" do
    add_pulls(Game::FeedEntries::LIMIT + 5)

    get feed_path(locale: :en, cursor: "tampered")

    assert_response :success
    assert_select ".feed__entry", Game::FeedEntries::LIMIT
  end

  test "a visitor sees a counter per reaction on each entry and cannot react" do
    entry = open_epic.then { Game::FeedEntry.where(kind: "pull").first }
    react(accounts_players(:moderator), entry, "heart")
    reset!

    get feed_path(locale: :en)

    entries = css_select(".feed__entry").size
    assert_select ".feed__reactions[role=group]", entries
    assert_select ".feed__reactions .feed__reaction", entries * Game::FeedReaction::KINDS.size
    assert_select ".feed__reactions button", 0
    assert_select "[data-reaction-count='#{ReactionStream.slot(entry.token, "heart")}']", "1"
    assert_equal [ "reactions:en", "live:en" ], all_stream_names
    assert_select "#reaction-status[role=status]"
  end

  test "a player reacts from each entry, the own reaction marked" do
    entry = open_epic.then { Game::FeedEntry.where(kind: "pull").first }
    react(@player, entry, "wow")
    sign_in(@player)

    get feed_path(locale: :en)

    entries = css_select(".feed__entry").size
    assert_select ".feed__reaction-pill button", entries * Game::FeedReaction::KINDS.size
    assert_select ".feed__reaction-choice", entries * Game::FeedReaction::KINDS.size
    assert_select "button[data-reaction-toggle]", entries - 1
    assert_select "#reactions-#{entry.token} .feed__reaction--mine[data-reaction-kind=wow][aria-pressed=true]", 1
    assert_select "#reactions-#{entry.token} .feed__reaction-choice[aria-pressed=true][data-reaction-kind=wow]", 1
    assert_select "form[action='/en/feed/entries/#{entry.token}/reaction']", 2 * Game::FeedReaction::KINDS.size + 1
  end

  test "the counters of a page are read in one query whatever the number of entries" do
    open_epic
    sign_in(@player)
    counts = lambda do |&block|
      queries = []
      subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, payload| queries << payload[:sql] if payload[:name] != "SCHEMA" && payload[:sql].include?("game_feed_reactions") }
      block.call
      queries.size
    ensure
      ActiveSupport::Notifications.unsubscribe(subscriber)
    end

    few = counts.call { get feed_path(locale: :en) }
    5.times { open_epic }
    many = counts.call { get feed_path(locale: :en) }

    assert_equal 1, few
    assert_equal 1, many
  end

  test "no name and no database id comes with a counter" do
    entry = open_epic.then { Game::FeedEntry.where(kind: "pull").first }
    react(accounts_players(:moderator), entry, "heart")

    get feed_path(locale: :en)

    bars = css_select(".feed__reactions").map(&:to_html).join
    assert_no_match(/Sam|moderator|8fRbREJutTNEvhJdRHHihZ78/, bars)
    assert_no_match(%r{entries/#{entry.id}/}, bars)
  end

  test "the weekly verdict names its player and links to the register, with no card and no reactions" do
    Game::FeedEntry.record_verdict(player_id: @player.id, week_start: Date.new(2026, 11, 2), now: Time.utc(2026, 11, 2))

    get feed_path(locale: :fr)

    assert_response :success
    assert_select ".feed__entry .feed__sentence", /Le Chattomètre a rendu son verdict/ do
      assert_select "a[href=?]", fortune_register_path(locale: :fr), "Voir le classement"
    end
    assert_select ".feed__tag--verdict", "Verdict"
    assert_select ".feed__entry:has(.feed__tag--verdict) .feed__thumb, .feed__entry:has(.feed__tag--verdict) .reactions", false
  end

  def record_duel_stats(moves, week_start: Date.new(2026, 11, 16))
    Game::FeedEntry.record_duel_stats(moves:, week_start:, now: week_start.to_time(:utc))
  end

  def duel_move(card_season, stat, from, to) = { "card_season_id" => card_season.id, "stat" => stat, "from" => from, "to" => to }

  test "the weekly duel stats post lists each moved card linked to its edition, its stat and both percentiles, with no player, card or reactions" do
    portal, legendary = catalog_card_seasons(:portal_one, :legendary_card_one)
    record_duel_stats([ duel_move(portal, "popularity", 55.4, 62.0), duel_move(legendary, "rating", 70.5, 40.2) ])

    get feed_path(locale: :fr)

    assert_response :success
    assert_select ".feed__entry--duel-stats" do
      assert_select ".feed__headline-kicker", "Duel"
      assert_select ".feed__headline-title", "Le cours des cartes a bougé."
      assert_select ".feed__move", 2
      assert_select ".feed__move:nth-child(1)", "Portal, popularité en hausse, de 55 à 62" do
        assert_select "a.feed__game[href=?]", card_season_path(locale: :fr, slug: "portal", number: 1), "Portal"
      end
      assert_select ".feed__move:nth-child(2)", "Couronne d'or, note en baisse, de 71 à 40" do
        assert_select "a.feed__game[href=?]", card_season_path(locale: :fr, slug: "golden-crown", number: 1)
      end
      assert_select ".feed__byline, .feed__thumb, .feed__tag, .reactions", false
    end
    assert_select ".feed__entry--duel-stats [style]", false
  end

  test "the duel stats post reads in English, and drops a moved card no longer in the catalog" do
    portal = catalog_card_seasons(:portal_one)
    record_duel_stats([ duel_move(portal, "circulation", 12.0, 30.0), { "card_season_id" => 0, "stat" => "release", "from" => 1.0, "to" => 2.0 } ])

    get feed_path(locale: :en)

    assert_select ".feed__entry--duel-stats .feed__headline-title", "The cards' standing has moved."
    assert_select ".feed__entry--duel-stats .feed__move", 1
    assert_select ".feed__entry--duel-stats .feed__move", "Portal, circulation up, from 12 to 30"
  end

  test "a duel stats post whose moved cards are all gone from the catalog is not drawn" do
    record_duel_stats([ { "card_season_id" => 0, "stat" => "release", "from" => 1.0, "to" => 2.0 } ])

    get feed_path(locale: :en)

    assert_response :success
    assert_select ".feed__entry--duel-stats", false
  end

  test "the older and newer pages draw a duel stats post with its rows" do
    add_pulls(Game::FeedEntries::LIMIT + 5)
    record_duel_stats([ duel_move(catalog_card_seasons(:portal_one), "popularity", 10.0, 20.0) ], week_start: 1.week.ago.to_date.beginning_of_week)
    post = Game::FeedEntry.find_by!(kind: "duel_stats")
    get feed_path(locale: :en)

    get next_link["href"], headers: { "Accept" => Mime[:turbo_stream].to_s }

    assert_select "turbo-stream[action=append][target=feed-entries] .feed__entry--duel-stats .feed__move", "Portal, popularity up, from 10 to 20"

    get feed_path(locale: :en, newer: FeedCursor.encode([ post.occurred_at - 1.second, 0 ])), headers: { "Accept" => Mime[:turbo_stream].to_s }

    assert_select "turbo-stream[action=prepend][target=feed-entries] .feed__entry--duel-stats .feed__move", "Portal, popularity up, from 10 to 20"
  end

  test "the duel stats post stays out of Friends and the type filters" do
    record_duel_stats([ duel_move(catalog_card_seasons(:portal_one), "popularity", 10.0, 20.0) ])
    friends_and_strangers

    get feed_path(locale: :en)
    assert_select ".feed__entry--duel-stats", 1

    get feed_path(locale: :en, tab: "friends")
    assert_select ".feed__entry"
    assert_select ".feed__entry--duel-stats", false

    get feed_path(locale: :en, filter: "pulls")
    assert_select ".feed__entry--duel-stats", false
  end

  test "a visitor reads a promotion and the reorganisation of services, with no card, no reactions and no byline for the Direction" do
    Game::FeedEntry.record_reorganisation(now: 2.hours.ago)
    Game::FeedEntry.record_promotion(player_id: @player.id, service: "archives", grade: 3, now: 1.hour.ago)

    get feed_path(locale: :fr)

    assert_response :success
    assert_select ".feed__entry:nth-child(1)" do
      assert_select ".feed__headline-kicker", "Promotion"
      assert_select ".feed__headline-title", "Archiviste"
      assert_select ".feed__sentence", /Hugo.* a été promu au poste d'Archiviste\./
      assert_select ".feed__byline a[href=?]", brother_path(locale: :fr, token: @player.token)
    end
    assert_select ".feed__entry:nth-child(2)" do
      assert_select ".feed__headline-kicker", "La Direction"
      assert_select ".feed__sentence", "La Direction a procédé à une réorganisation des services."
      assert_select ".feed__byline", false
    end
    assert_select ".feed__entry .feed__thumb, .feed__entry .reactions", false

    get feed_path(locale: :en)

    assert_select ".feed__sentence", /Hugo.* has been promoted to Archivist\./
    assert_select ".feed__entry .feed__headline-kicker", "Management"
    assert_select ".feed__sentence", "Management has carried out a reorganisation of services."
  end

  test "a visitor reads Management's nomination of the Executive Committee once, under the kicker of Management, with no byline" do
    Game::FeedEntry.record_nomination(season_number: 2, now: 1.hour.ago)

    get feed_path(locale: :fr)

    assert_response :success
    assert_select ".feed__entry", 1
    assert_select ".feed__entry" do
      assert_select ".feed__headline-kicker", "La Direction"
      assert_select ".feed__sentence", "La Direction a le plaisir d'annoncer la composition du Comité de direction pour la saison 2."
      assert_select ".feed__byline, .feed__thumb, .reactions", false
    end

    get feed_path(locale: :en)

    assert_select ".feed__entry .feed__headline-kicker", "Management"
    assert_select ".feed__sentence", "Management is pleased to announce the Executive Committee for season 2."
  end
end
