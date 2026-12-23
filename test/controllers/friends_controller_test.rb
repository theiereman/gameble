require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../support/supporters"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/holdings"

class FriendsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include CountingRateLimit
  include SteamSignIn
  include Supporters
  include Friendships
  include Holdings

  setup do
    @player = accounts_players(:player)
  end

  test "a player sees their code and an empty friends list" do
    sign_in(@player)

    get friends_path(locale: :fr)

    assert_response :success
    assert_select "title", /Amis/
    assert_select "main h1", "Amis"
    assert_select ".friends__label", "Votre code ami"
    assert_select ".invite-panel__code", "7K2Q-F3NX"
    assert_select ".friends__empty", /Aucun ami pour l'instant\./ do
      assert_select "a[href='#friends-invite']", "Invitez-en un avec votre lien ou votre code."
    end
    assert_select ".friends__panel#friends-invite .friends__heading", "Inviter un ami"
    assert_select ".friends__row", 0
  end

  test "each friend's name opens their profile and their row proposes a trade, both named for them" do
    sam = accounts_players(:moderator)
    sam.update!(persona_name: "Sam", visibility: "public")
    make_friends(@player, sam)
    sign_in(@player)

    get friends_path(locale: :fr)

    assert_select ".friends__friend" do
      assert_select "button.friends__name[type=button][aria-haspopup=dialog][aria-label='Voir le profil de Sam'][data-dialog-opener-dialog-value=?]", "friend-#{sam.token}", "Sam"
      assert_select ".friends__trade a.button.button--secondary[href=?][aria-label='Échange avec Sam']", new_trade_path(locale: :fr, friend: sam.token), "Échange"
      assert_select ".friends__trade a.button.button--secondary[href=?][aria-label='Voir la collection de Sam']", brother_collection_path(locale: :fr, token: sam.token), "Collection"
      assert_select ".button--primary", 0, "the row has no filled button"
      assert_select "> .friends__trade.keypad > :last-child.friends__more"
      assert_select ".friends__closed", 0
      assert_select "button", text: "Voir le profil", count: 0
      assert_select "a[href=?]", brother_path(locale: :fr, token: sam.token), 0
    end
  end

  test "a friend's row opens a new draft even while a trade with them is in progress" do
    sam = accounts_players(:moderator)
    sam.update!(persona_name: "Sam", visibility: "public")
    make_friends(@player, sam)
    portal = catalog_card_seasons(:portal_one).id
    soldier = catalog_card_seasons(:common_card_one).id
    hold(sam, portal, 1)
    hold(@player, soldier, 1)
    trade = Game::ProposeTrade.new.call(player: sam, recipient: @player, offer: { portal => 1 }, request: { soldier => 1 }).value!
    sign_in(@player)

    get friends_path(locale: :fr)
    assert_select ".friends__friend a.button[href=?][aria-label='Échange avec Sam']", new_trade_path(locale: :fr, friend: sam.token), "Échange"
    assert_select ".friends__friend a[href=?]", trade_path(locale: :fr, token: trade.token), 0
  end

  test "a friend's row says trades are closed instead of proposing one when either profile is private" do
    lea = accounts_players(:administrator)
    lea.update!(persona_name: "Léa", visibility: "private")
    make_friends(@player, lea)
    sign_in(@player)

    get friends_path(locale: :fr)
    assert_select ".friends__friend .trades-closed", "Le profil de Léa est privé\u202F: échanges fermés."
    assert_select ".friends__friend a[href=?]", new_trade_path(locale: :fr, friend: lea.token), 0

    lea.update!(visibility: "public")
    @player.update!(visibility: "private")
    get friends_path(locale: :en)
    assert_select ".friends__friend .trades-closed", /Your profile is private: trades are closed\./ do
      assert_select "a.trades-closed__link[href=?]", settings_path(locale: :en)
    end
    assert_select ".friends__friend a[href=?]", new_trade_path(locale: :en, friend: lea.token), 0
  end

  test "each friend shows their presence, most recently seen first, and the player menu counts those online" do
    now = Time.utc(2026, 10, 7, 15, 0)
    friends = { moderator: "Ada", administrator: "Bob" }.map do |key, name|
      friend = accounts_players(key)
      friend.update_columns(persona_name: name)
      make_friends(@player, friend)
      friend
    end
    ada, bob = friends

    travel_to(now) do
      Game::FillBank.new.call(player: ada).value!
      Game::OpenPack.new.call(player: ada).value!
      bob.update_columns(last_seen_at: now - 3.hours)
      sign_in(@player)

      get friends_path(locale: :fr)
      assert_select ".friends__friend", 2
      assert_select ".friends__friend:nth-child(1) .friends__name", "Ada"
      assert_select ".friends__friend:nth-child(1) .friends__presence--active", "Ouvre une capsule"
      assert_select ".friends__friend:nth-child(2) .friends__presence--offline", "Il y a 3 h"
      assert_select ".friends__dot[aria-hidden=true]", 2

      get home_path(locale: :fr)
      assert_select "#player-menu a[href='/fr/friends'] .player-menu__meta", "1 en ligne"

      travel 6.minutes
      bob.update_columns(last_seen_at: Time.current)
      get friends_path(locale: :en)
      assert_select ".friends__friend:nth-child(1) .friends__name", "Bob"
      assert_select ".friends__friend:nth-child(1) .friends__presence--online", "Online"
      assert_select ".friends__friend:nth-child(2) .friends__presence--offline", "6 min ago"
      get home_path(locale: :en)
      assert_select "#player-menu a[href='/en/friends'] .player-menu__meta", "1 online"
    end
  end

  test "a private friend reads Profil privé and is left out of the player menu's count" do
    ada = accounts_players(:moderator)
    ada.update_columns(persona_name: "Ada", last_seen_at: Time.current, visibility: "private")
    make_friends(@player, ada)
    sign_in(@player)

    get friends_path(locale: :fr)
    assert_select ".friends__friend .friends__presence--private", "Profil privé"
    get home_path(locale: :fr)
    assert_select "#player-menu a[href='/fr/friends'] .player-menu__meta", "0 en ligne"

    ada.update_columns(visibility: "friends_only")
    get friends_path(locale: :en)
    assert_select ".friends__friend .friends__presence--online", "Online"
    get home_path(locale: :fr)
    assert_select "#player-menu a[href='/fr/friends'] .player-menu__meta", "1 en ligne"
  end

  test "a friend's profile button opens their profile dialog, whose frame loads the profile lazily" do
    other = accounts_players(:moderator)
    other.update!(persona_name: "Sam")
    make_friends(@player, other)
    sign_in(@player)

    get friends_path(locale: :fr)

    assert_select ".friends__friend button.friends__name[aria-haspopup=dialog][data-dialog-opener-dialog-value=?]", "friend-#{other.token}", "Sam"
    assert_select "dialog#friend-#{other.token}.modal[aria-label=Sam]" do
      assert_select ".modal__title", "Profil"
      assert_select "turbo-frame#friend-profile-#{other.token}[loading=lazy][target=_top][src=?]",
        friend_profile_path(locale: :fr, token: other.token)
    end
  end

  def seat_in_squad(*players)
    squad = Game::Squads::CreateSquad.new.call(player: players.first, name: "Duo").value!
    players.drop(1).each { Game::Squads::JoinSquad.new.call(player: it, squad_token: squad.token).value! }
    squad
  end

  test "without a squad the screen links to the directory" do
    sign_in(@player)

    get friends_path(locale: :en)

    assert_select ".friends__squad a[href=?]", squads_path(locale: :en)
  end

  test "squadmates are listed apart with no remove, and a squadmate who is also a friend appears only among the friends, with a remove that cancels nothing" do
    sam = befriend_sam
    lou = accounts_players(:administrator)
    lou.update!(persona_name: "Lou", visibility: "public")
    seat_in_squad(@player, sam, lou)
    sign_in(@player)

    get friends_path(locale: :en)

    assert_select ".friends__squad .friends__empty", 0
    assert_select ".friends__squad .friends__friend .friends__name", text: "Lou", count: 1
    assert_select ".friends__squad .friends__friend", 1
    assert_select ".friends__roster .friends__friend", 2
    assert_select ".friends__friend .friends__name", text: "Sam", count: 1
    assert_select "dialog#remove-friend-#{lou.token}", 0
    assert_select ".friends__menu-item[data-dialog-opener-dialog-value=?]", "remove-friend-#{lou.token}", 0
    assert_select "dialog#remove-friend-#{sam.token} .remove-friend-dialog__text", /stays in your squad/
  end

  test "the squad panel is left out when every squadmate is already a friend" do
    seat_in_squad(@player, befriend_sam)
    sign_in(@player)

    get friends_path(locale: :en)

    assert_select ".friends__squad", 0
    assert_select ".friends__roster .friends__friend .friends__name", text: "Sam", count: 1
  end

  test "a squadmate who is no friend has no remove in the profile dialog" do
    lou = accounts_players(:administrator)
    lou.update!(persona_name: "Lou", visibility: "public")
    seat_in_squad(@player, lou)
    sign_in(@player)

    get friend_profile_path(locale: :en, token: lou.token)

    assert_response :success
    assert_select ".friends__menu-item[data-dialog-opener-dialog-value^=friend-profile-remove]", 0
  end

  def befriend_sam
    sam = accounts_players(:moderator)
    sam.update!(persona_name: "Sam", visibility: "public")
    @player.update!(persona_name: "Lea")
    make_friends(@player, sam)
    sam
  end

  def open_trade_with(sam)
    portal = catalog_card_seasons(:portal_one).id
    soldier = catalog_card_seasons(:common_card_one).id
    hold(@player, portal, 2)
    hold(sam, soldier, 1)
    trade = Game::ProposeTrade.new.call(player: @player, recipient: sam, offer: { portal => 2 }, request: { soldier => 1 }).value!
    [ trade, holding_of(@player, portal) ]
  end

  def trade_from(sam)
    portal = catalog_card_seasons(:portal_one).id
    depths = catalog_card_seasons(:rare_card_one).id
    hold(sam, depths, 1)
    trade = Game::ProposeTrade.new.call(player: sam, recipient: @player, offer: { depths => 1 }, request: { portal => 1 }).value!
    [ trade, holding_of(sam, depths) ]
  end

  test "each friend's more-actions menu offers to remove them, through a dialog that posts to their token and warns of a trade in progress only when there is one" do
    sam = befriend_sam
    sign_in(@player)

    get friends_path(locale: :fr)

    assert_select ".friends__friend .friends__more" do
      assert_select "button.friends__more-button[type=button][popovertarget=?][aria-label=?]", "friend-actions-#{sam.token}", "Plus d'actions pour Sam"
      assert_select "#friend-actions-#{sam.token}.friends__menu[popover][aria-label=?]", "Plus d'actions pour Sam" do
        assert_select "button.friends__menu-item[type=button][aria-haspopup=dialog][aria-label='Retirer Sam de vos amis'][data-dialog-opener-dialog-value=?]",
          "remove-friend-#{sam.token}", "Retirer"
      end
    end
    assert_select "dialog#remove-friend-#{sam.token}.modal[aria-labelledby=?][aria-describedby=?]", "remove-friend-#{sam.token}-title", "remove-friend-#{sam.token}-text" do
      assert_select "#remove-friend-#{sam.token}-title.modal__title", "Retirer Sam\u202F?"
      assert_select "button.modal__close[aria-label=Fermer][data-action='dialog#close']"
      assert_select "form[method=post][action=?][data-turbo=false]", remove_friend_path(locale: :fr, token: sam.token) do
        assert_select "#remove-friend-#{sam.token}-text", /Sam quitte vos amis et vous quittez les siens\. Aucun message n'est envoyé/
        assert_select ".remove-friend-dialog__trade", 0
        assert_select "button.button--primary[type=submit]", "Retirer"
        assert_select "button.button--secondary[type=button][data-action='dialog#close']", "Annuler"
      end
    end

    open_trade_with(sam)
    get friends_path(locale: :fr)
    assert_select "dialog#remove-friend-#{sam.token} .remove-friend-dialog__trade", "Votre échange en cours avec Sam est annulé et ses cartes sont libérées."

    trade_from(sam)
    get friends_path(locale: :fr)
    assert_select "dialog#remove-friend-#{sam.token} .remove-friend-dialog__trade", "Vos 2 échanges en cours avec Sam sont annulés et leurs cartes sont libérées."
    assert Game::FriendshipBetween.call(@player, sam), "the GET removes nothing"
  end

  test "a private friend's row still offers the removal in its more-actions menu beside the trades-closed line" do
    sam = befriend_sam
    sam.update!(visibility: "private")
    sign_in(@player)

    get friends_path(locale: :fr)

    assert_select ".friends__friend .friends__trade.keypad > .friends__more button[data-dialog-opener-dialog-value=?]", "remove-friend-#{sam.token}", "Retirer"

    sam.update!(visibility: "public")
    @player.update!(visibility: "private")
    get friends_path(locale: :fr)
    assert_select ".friends__friend > .friends__closed .trades-closed", /Votre profil est privé/
    assert_select ".friends__friend .friends__trade a[href=?]", brother_collection_path(locale: :fr, token: sam.token)
    assert_select ".friends__friend .friends__trade.keypad > .friends__more button[data-dialog-opener-dialog-value=?]", "remove-friend-#{sam.token}", "Retirer"
  end

  test "only a private friend's more-actions menu offers the report, whose dialog sends back to Amis" do
    sam = befriend_sam
    sign_in(@player)

    get friends_path(locale: :fr)
    assert_select "#friend-actions-#{sam.token} button[data-dialog-opener-dialog-value=?]", "report-dialog-#{sam.token}", 0
    assert_select "dialog#report-dialog-#{sam.token}", 0

    sam.update!(visibility: "private")
    get friends_path(locale: :fr)

    assert_select "#friend-actions-#{sam.token} button.friends__menu-item[data-dialog-opener-dialog-value=?]", "report-dialog-#{sam.token}", "Signaler"
    assert_select "dialog#report-dialog-#{sam.token} form[action=?]", brother_report_path(locale: :fr, token: sam.token) do
      assert_select "input[type=hidden][name=from][value=friends]"
    end
  end

  test "a friend whose profile is private shows no collection button" do
    sam = accounts_players(:moderator)
    sam.update!(persona_name: "Sam", visibility: "private")
    make_friends(@player, sam)
    sign_in(@player)

    get friends_path(locale: :fr)

    assert_select ".friends__friend .friends__trade a[href=?]", brother_collection_path(locale: :fr, token: sam.token), 0
  end

  test "confirming the removal ends the friendship for both, cancels the trade in progress and frees its copies, silently for the former friend" do
    sam = befriend_sam
    trade, holding = open_trade_with(sam)
    assert_equal 2, holding.reserved
    sign_in(@player)
    get friend_profile_path(locale: :fr, token: sam.token)
    assert_response :success
    get feed_path(locale: :fr, tab: "friends")
    assert_select ".feed__no-friends", 0
    clear_enqueued_jobs

    post remove_friend_path(locale: :fr, token: sam.token)

    assert_redirected_to friends_path(locale: :fr)
    assert_response :see_other
    assert_not Game::FriendshipBetween.call(@player, sam)
    assert_equal "cancelled", trade.reload.status
    assert_equal 0, holding.reload.reserved
    stream_args = enqueued_jobs.select { it[:job] == PlayerStreamJob }.flat_map { ActiveJob::Arguments.deserialize(it[:args]).sole }
    assert_includes stream_args, { player_id: sam.id, topic: "friends" }
    assert_includes stream_args, { player_id: sam.id, topic: "trades" }
    assert stream_args.none? { it.key?(:friend_id) }, "no new-friend toast"

    follow_redirect!
    assert_select ".toasts > .toast--notice" do
      assert_select ".toast__title", "Ami retiré"
      assert_select ".toast__message", "Sam ne fait plus partie de vos amis."
    end
    assert_select ".friends__friend", 0
    get friend_profile_path(locale: :fr, token: sam.token)
    assert_response :not_found
    get feed_path(locale: :fr, tab: "friends")
    assert_select ".feed__no-friends"

    sign_in(sam)
    get friends_path(locale: :fr)
    assert_select ".friends__friend", 0
    assert_select ".toast__title", { text: "Ami retiré", count: 0 }
    assert_no_match(/ne fait plus partie/, response.body)
    get friend_profile_path(locale: :fr, token: @player.token)
    assert_response :not_found
    get feed_path(locale: :fr, tab: "friends")
    assert_select ".feed__no-friends"
  end

  test "removing a player who is not a friend changes nothing and says so" do
    sam = befriend_sam
    stranger = accounts_players(:administrator)
    sign_in(@player)

    post remove_friend_path(locale: :fr, token: stranger.token)
    assert_redirected_to friends_path(locale: :fr)
    follow_redirect!
    assert_select ".toasts > .toast--alert .toast__message", "Ce joueur ne fait pas partie de vos amis."

    post remove_friend_path(locale: :en, token: "a" * 24)
    follow_redirect!
    assert_select ".toasts > .toast--alert .toast__message", "This player is not one of your friends."
    assert Game::FriendshipBetween.call(@player, sam)
  end

  test "a visitor cannot remove a friend" do
    sam = befriend_sam

    post remove_friend_path(locale: :fr, token: sam.token)

    assert_redirected_to home_path(locale: :fr)
    assert_nil flash[:alert]
    assert Game::FriendshipBetween.call(@player, sam)
  end

  test "removals are limited to 20 a minute" do
    sign_in(@player)

    with_counting_rate_limit(FriendsController) do
      21.times { post remove_friend_path(locale: :fr, token: "a" * 24) }
    end

    assert_redirected_to friends_path(locale: :fr)
    assert_equal I18n.t("friends.throttled", locale: :fr), flash[:alert]
  end

  test "a visitor is sent to the landing" do
    get friends_path(locale: :fr)

    assert_redirected_to home_path(locale: :fr)
  end

  test "a supporter friend carries the VIP badge after their name; another friend none" do
    sam = accounts_players(:moderator).tap { it.update!(persona_name: "Sam") }
    lea = accounts_players(:administrator).tap { it.update!(persona_name: "Lea") }
    [ sam, lea ].each { make_friends(@player, it) }
    grant_supporter(sam)
    sign_in(@player)

    get friends_path(locale: :en)

    names = css_select(".friends__friend .friends__who-row").map { [ it.at_css("button.friends__name").text, it.at_css(".supporter-badge--compact").present? ] }
    assert_equal [ [ "Lea", false ], [ "Sam", true ] ], names.sort
  end

  test "a friend's row carries their squad's crest and name, and the friends' squads panel offers to join it" do
    sam = befriend_sam
    squad = Game::Squads::CreateSquad.new.call(player: sam, name: "Night Watch").value!
    squad.update_columns(name_review: "clear")
    sign_in(@player)

    get friends_path(locale: :en)

    assert_select ".friends__friend .friends__squad-line", 1 do
      assert_select "svg.crest.crest--size-16[aria-hidden=true] + a.friends__squad-name[href=?]", squad_path(locale: :en, token: squad.token), "Night Watch"
    end
    assert_select "section.friends__friend-squads[aria-labelledby=friends-squads-heading]" do
      assert_select "h2#friends-squads-heading.kicker", "Your friends' squads"
      assert_select ".squads__row", 1
      assert_select ".squads__row a.squads__name[href=?]", squad_path(locale: :en, token: squad.token), "Night Watch"
      assert_select ".squads__row .squads__facts", "Sam is in it · 1 / 5 members"
      assert_select "form[action=?] button.button--secondary.button--small[aria-label='Join Night Watch']", squad_join_path(locale: :en, token: squad.token), "Join"
      assert_select "a.button--link[href=?]", squads_path(locale: :en), "All squads"
    end
  end

  test "the friends' squads panel leaves out the player's own squad and offers no join to a player already in one" do
    sam = befriend_sam
    lou = accounts_players(:administrator).tap { it.update!(persona_name: "Lou", visibility: "public") }
    make_friends(@player, lou)
    seat_in_squad(@player)
    other = Game::Squads::CreateSquad.new.call(player: lou, name: "Night Watch").value!
    Game::Squads::JoinSquad.new.call(player: sam, squad_token: Game::SquadMembership.squad_of(@player).token).value!
    sign_in(@player)

    get friends_path(locale: :en)

    assert_select ".friends__friend-squads .squads__row", 1 do
      assert_select "a.squads__name[href=?]", squad_path(locale: :en, token: other.token)
      assert_select ".button", 0
    end
    assert_select ".friends__roster .friends__friend .friends__squad-line", 2
  end

  test "a friend whose profile is private shows no squad, on their row or in the friends' squads" do
    sam = befriend_sam
    Game::Squads::CreateSquad.new.call(player: sam, name: "Night Watch").value!
    sam.update!(visibility: "private")
    sign_in(@player)

    get friends_path(locale: :en)

    assert_select ".friends__squad-line", 0
    assert_select ".friends__friend-squads .squads__row", 0
  end

  test "without a friend in a squad, the friends' squads panel says so in one line" do
    sign_in(@player)

    get friends_path(locale: :en)

    assert_select ".friends__friend-squads .empty-state__line", "None of your friends is in a squad."
    assert_select ".friends__friend-squads .squads__row", 0
  end
end
