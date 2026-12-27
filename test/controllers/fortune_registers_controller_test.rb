require "test_helper"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/accounts/test/support/player_records"

# The Flukeometer, a dashboard of this week's or every ranked player, and
# the Fortune section of a profile, both readable without an account.
class FortuneRegistersControllerTest < ActionDispatch::IntegrationTest
  include GamePacks
  include SteamSignIn
  include Friendships
  include PlayerRecords

  setup do
    @player = accounts_players(:player)
    @player.update!(persona_name: "Hugo")
  end

  def open_cards(player, tier)
    create_pack(player, cards: [ fixture_tier_ids[tier - 1] ] * 5)
    Game::OpenPack.new.call(player:).value!
  end

  def stranger(name)
    create_player(steam_id: "76561197960400#{name.sum % 1000}", persona_name: name)
  end

  def befriend(first, second) = make_friends(first, second)

  test "the week's board has one line per player: rank, name, Privileged badge and label, a count per rarity, capsules and the luck last" do
    open_cards(@player, 5)
    open_cards(@player, 1)
    sign_in(@player)

    get fortune_register_path(locale: :en)

    assert_response :success
    assert_select "h1", "The Flukeometer"
    assert_select ".register__mine-label", "Your luck · This week"
    assert_select ".register__mine-index.fortune-index--up", "+500"
    assert_select ".register__mine-rank .fortune__privileged", "PRIVILEGED"
    assert_select ".register__mine-rank", /#1 of 1/
    assert_select ".register__summary .register__figure", text: /Active this week\s*1/
    assert_select ".register__summary .register__figure", text: /Capsules this week\s*2/
    assert_select ".register__summary .register__figure", text: /Privileged of 1\s*1/
    assert_select ".fortune-curve__line--privileged", 1
    assert_select ".fortune-curve__zone-label", "PRIVILEGED"
    assert_select ".register__head", 1
    assert_select ".player-row", 1
    assert_select ".register__cut", false
    assert_select ".player-row:nth-child(1).player-row--privileged.player-row--own" do
      assert_select ".player-row__rank", "1"
      assert_select "button.player-row__name[aria-haspopup=dialog]", "Hugo"
      assert_select ".player-row__who .fortune__privileged", "PRIVILEGED"
      assert_select ".player-row__you", "YOU"
      assert_select ".player-row__label"
      assert_select ".player-row__capsules dt svg.player-row__icon"
      assert_select ".player-row__capsules dt .visually-hidden", "Capsules"
      assert_select ".player-row__capsules dd", "2"
      assert_select ".player-row__rarity svg.player-row__icon", 5
      assert_select ".player-row__figure:first-child.player-row__rarity--5"
      assert_select ".player-row__rarity--1 dd", "5"
      assert_select ".player-row__rarity--3 dd", "0"
      assert_select ".player-row__rarity--5 dd", "5"
      assert_select ".player-row__rarity--5 dt .visually-hidden", "Legendary"
      assert_select ":last-child.player-row__luck .player-row__index.fortune-index--up", "+500"
      assert_select ".player-row__luck .player-row__share-word", "Top"
      assert_select ".player-row__luck .player-row__share-value", "100%"
    end
    assert_select "dialog#player-card-#{@player.token} turbo-frame[src=?][loading=lazy]", brother_summary_path(locale: :en, token: @player.token)
    assert_select "dialog.modal:not(#service-star-sheet):not(#confirm-dialog)", 1
    assert_select "dialog#service-star-sheet", 1
    assert_select "[style]", false
  end

  test "a line marks the Privileged threshold on the week's luck order only" do
    open_cards(@player, 5)
    open_cards(stranger("Other"), 1)

    get fortune_register_path(locale: :en)

    assert_select ".register__rows > li", 3
    assert_select ".register__rows > li:nth-child(2).register__cut", "Privileged threshold · the luckiest 10%"

    get fortune_register_path(locale: :en, sort: "capsules")

    assert_select ".register__cut", false

    get fortune_register_path(locale: :en, period: "all_time")

    assert_select ".register__cut", false
    assert_select ".fortune-curve__line--privileged", false
  end

  test "a private player has no row and counts nowhere, and sees their own index without a rank" do
    @player.update!(visibility: :private)
    open_cards(@player, 5)
    open_cards(stranger("Other"), 1)
    sign_in(@player)

    get fortune_register_path(locale: :en)

    assert_select ".player-row", 1
    assert_select "button.player-row__name", "Other"
    assert_select ".player-row--own", false
    assert_select ".register__summary .register__figure", text: /Active this week\s*1/
    assert_select ".register__mine", false
    assert_no_match "Hugo", css_select(".register__rows").text

    get brother_path(locale: :en, token: @player.token)

    assert_select ".fortune-index__value", "+500"
    assert_select ".fortune__rank", false
    assert_select ".fortune__standing", false
    assert_select ".fortune__privileged", false
  end

  test "a friends-only player is named for a friend and stays an anonymous row for a stranger" do
    @player.update!(visibility: :friends_only)
    open_cards(@player, 1)
    friend = stranger("Friend")
    befriend(friend, @player)

    get fortune_register_path(locale: :en)

    assert_select ".player-row__name--hidden", "Private member"
    assert_select ".player-row__rarity dd", text: "–", count: 5
    assert_select "dialog.modal:not(#confirm-dialog)", false

    sign_in(friend)
    get fortune_register_path(locale: :en)

    assert_select "button.player-row__name", "Hugo"
    assert_select "dialog#player-card-#{@player.token}"
  end

  test "the leaderboard answers a browser too old for the game" do
    get fortune_register_path(locale: :en), headers: { "User-Agent" => "Mozilla/5.0 (Windows NT 6.1; rv:40.0) Gecko/20100101 Firefox/40.0" }

    assert_response :success
  end

  test "a period tab renders the Fortune frame alone" do
    open_cards(@player, 1)

    get brother_path(locale: :en, token: @player.token, fortune: "all_time"), headers: { "Turbo-Frame" => "profile-fortune" }

    assert_response :success
    assert_select "turbo-frame", 1
    assert_select "turbo-frame#profile-fortune .fortune__tabs a[aria-current=true]", "All time"
    assert_select "h1", false
  end

  test "two periods, this week and total, each keeping the order, in French" do
    travel_to(2.weeks.ago) { open_cards(@player, 3) }
    sign_in(@player)

    get fortune_register_path(locale: :fr, period: "all_time", sort: "capsules")

    assert_select "h1", "Le Chattomètre"
    assert_select ".register__periods a", 2
    assert_select ".register__periods a[aria-current=true]", "Total"
    assert_select ".register__periods a[href=?]", fortune_register_path(locale: :fr, sort: "capsules"), "Cette semaine"
    assert_select ".register__sorts a[aria-current=true]", "Le plus de capsules"
    assert_select ".register__sorts a[href=?]", fortune_register_path(locale: :fr, period: "all_time"), "Les plus chanceux"
    assert_select ".player-row.player-row--own", 1
    assert_select ".register__mine-label", "Votre chance · Total"
    assert_select ".register__summary .register__figure", text: /Membres classés\s*1/

    get fortune_register_path(locale: :fr)

    assert_select ".register__periods a[aria-current=true]", "Cette semaine"
    assert_select ".register__empty", "Aucun membre n'a encore ouvert de capsule cette semaine."
    assert_select ".register__mine", false
  end

  test "the period and order switches reload only the register's frame, overview included, and advance the address" do
    open_cards(@player, 3)
    sign_in(@player)

    get fortune_register_path(locale: :en)

    assert_select "section.register > turbo-frame#fortune-register[target=_top][data-controller=frame-focus]" do
      assert_select ".register__overview"
      assert_select ".register__board"
      assert_select ".register__periods a[data-turbo-frame=fortune-register][data-turbo-action=advance]", 2
      assert_select ".register__sorts a[data-turbo-frame=fortune-register][data-turbo-action=advance]", 2
    end
  end

  test "an old last-week link reads this week" do
    travel_to(1.week.ago) { open_cards(@player, 3) }

    get fortune_register_path(locale: :en, period: "last_week")

    assert_response :success
    assert_select ".register__periods a[aria-current=true]", "This week"
    assert_select ".register__empty", "No member has opened a capsule this week yet."
  end

  test "a profile's Fortune section: the week's index, label, rank, Privileged mark and the figures behind it" do
    open_cards(@player, 5)

    get brother_path(locale: :en, token: @player.token)

    assert_response :success
    assert_select "turbo-frame#profile-fortune" do
      assert_select "h2", "Fortune"
      assert_select ".fortune__tabs a[aria-current=true]", "This week"
      assert_select ".fortune-index__value", "+500"
      assert_select ".fortune__label", /RNG's Favourite/
      assert_select ".fortune__privileged", "PRIVILEGED"
      assert_select ".fortune__rank a[href=?]", fortune_register_path(locale: :en), "Rank 1 of 1"
      assert_select ".fortune__standing", /Top\s*100%/
      assert_select ".fortune__compare .luck-detail__figure", "500"
      assert_select ".luck-squares .luck-square.profile-figure--rarity-5", /5 × 100/
      assert_select "details.fortune__details:not([open]) > summary", "Score detail"
      assert_select ".luck-line--cards", 5
      assert_select ".luck-line--packs", 1
      assert_select ".luck-detail__formula dd", /÷ [\d.]+\s+i\s+= [\d.]+ → \+500/
      assert_select ".luck-bell__zone[aria-label='average gap over 1 capsule']"
    end
  end

  test "a profile's score detail shows where each kind of capsule's average comes from" do
    open_cards(@player, 5)
    create_pack(@player, kind: :pixel, cards: [ fixture_tier_ids[4] ] * 3, available_at: 1.minute.ago)
    Game::OpenPack.new.call(player: @player).value!

    get brother_path(locale: :en, token: @player.token)

    assert_select ".luck-line--packs", 2
    assert_select ".luck-line--packs .help-button[data-tip][aria-label]", count: 2
    assert_select ".luck-line--packs:first-of-type .help-button[data-tip^='5 cards × (']"
    assert_select ".luck-line--packs:last-of-type .help-button[data-tip='Odds won in the Pixel game.']"
    assert_select ".luck-line--packs:first-of-type .luck-line__calc", /\A× [\d.]+\z/
    assert_select ".luck-line--packs:last-of-type .luck-line__calc", ""
  end

  test "a profile's score detail names the quota capsules, in both languages" do
    create_pack(@player, kind: :reward, cards: [ fixture_tier_ids[3] ] * 5)
    Game::OpenPack.new.call(player: @player).value!

    { fr: "1 de quota", en: "1 quota capsule" }.each do |locale, name|
      get brother_path(locale:, token: @player.token)

      assert_select ".luck-line--packs .luck-line__name", /\A\s*#{name}\b/
    end
  end

  test "a profile's score detail names the daily mission capsules, in both languages" do
    2.times { create_pack(@player, kind: :daily_mission, cards: [ fixture_tier_ids[1] ] * 3) }
    2.times { Game::OpenPack.new.call(player: @player).value! }

    { fr: "2 de mission du jour", en: "2 from daily missions" }.each do |locale, name|
      get brother_path(locale:, token: @player.token)

      assert_select ".luck-line--packs", 1
      assert_select ".luck-line--packs .luck-line__name", /\A\s*#{name}\b/
      assert_select ".luck-line--packs .luck-line__calc", /\A× [\d.,]+\z/
    end
  end

  test "a profile's score detail keeps the weekly mission capsules apart from the daily ones, each with its average, in both languages" do
    create_pack(@player, kind: :weekly_mission, cards: [ fixture_tier_ids[1], fixture_tier_ids[1], fixture_tier_ids[3] ])
    2.times { create_pack(@player, kind: :daily_mission, cards: [ fixture_tier_ids[1] ] * 3) }
    3.times { Game::OpenPack.new.call(player: @player).value! }

    { fr: [ "2 de mission du jour", "1 de mission de la semaine" ], en: [ "2 from daily missions", "1 from weekly missions" ] }.each do |locale, names|
      get brother_path(locale:, token: @player.token)

      lines = css_select(".luck-line--packs")
      assert_equal names, lines.map { it.at_css(".luck-line__name").text.squish[/\A.*(?:jour|semaine|missions)/] }
      assert_equal 2, lines.map { it.at_css(".luck-line__calc").text.strip }.grep(/\A× [\d.,]+\z/).uniq.size
    end
  end

  test "a player's card for the dialog: name, Add friend for a stranger, the week's share and rarities, then a link to the full profile" do
    open_cards(@player, 5)
    sign_in(create_player(steam_id: "76561197960400102", persona_name: "Stranger"))

    get brother_summary_path(locale: :en, token: @player.token)

    assert_response :success
    assert_select "turbo-frame#player-card-frame-#{@player.token}[target=_top] .player-card" do
      assert_select "h2", "Hugo"
      assert_select "[aria-label=?]", "#{I18n.t("public_profiles.show.add_friend_label", name: "Hugo")}", text: "ADD FRIEND"
      assert_select ".player-card__share", /Top\s*100%/
      assert_select ".player-card__label", /This week · RNG's Favourite/
      assert_select ".player-card__rarity:first-child.player-row__rarity--5 dd", "1"
      assert_select ".player-card__more a.button--link[href=?]", brother_path(locale: :en, token: @player.token)
    end
  end

  test "a hidden player's card is the unavailable page" do
    @player.update!(visibility: :private)

    get brother_summary_path(locale: :en, token: @player.token)

    assert_response :not_found
  end

  test "a profile has no last-week tab" do
    travel_to(1.week.ago) { open_cards(@player, 3) }

    get brother_path(locale: :en, token: @player.token, fortune: "last_week")

    assert_select ".fortune__tabs a", 2
    assert_select ".fortune__tabs a[aria-current=true]", "This week"
  end

  test "the gauge heads the register: a marker for a ranked player, none for a visitor, and the way back leads to the bridge" do
    open_cards(@player, 3)

    get fortune_register_path(locale: :en)

    assert_select ".register__gauge .fortune-curve__line", minimum: 1
    assert_select ".fortune-curve__marker", false

    sign_in(@player)
    get fortune_register_path(locale: :en)

    assert_select ".register__gauge .fortune-curve__marker", 1
    assert_select ".top-bar__phone-back[href=?]", home_path(locale: :en)
  end

  test "a profile's all-time tab, and a period without any pack" do
    travel_to(2.weeks.ago) { open_cards(@player, 1) }

    get brother_path(locale: :en, token: @player.token, fortune: "all_time")
    assert_select ".fortune__tabs a[aria-current=true]", "All time"
    assert_select ".fortune-index__value", /\A-\d+\z/
    assert_select ".fortune__privileged", false
    assert_select ".fortune__rank a[href=?]", fortune_register_path(locale: :en, period: "all_time"), "Rank 1 of 1"

    get brother_path(locale: :en, token: @player.token)
    assert_select ".fortune__empty", "No capsule opened this week yet."
  end
end
