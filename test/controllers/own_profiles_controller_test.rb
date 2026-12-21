require "test_helper"
require_relative "../support/active_titles"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/game/test/support/holdings"
require_relative "../../app/domains/game/test/support/set_tiers"
require_relative "../../app/domains/game/test/support/cosmetics"

class OwnProfilesControllerTest < ActionDispatch::IntegrationTest
  include ActiveTitles
  include SteamSignIn
  include CatalogSets
  include Holdings
  include SetTiers
  include Cosmetics

  setup do
    @player = accounts_players(:player)
    @player.update_columns(persona_name: "Gabe the Brave")
  end

  def choose(*fixtures)
    fixtures.map { catalog_card_seasons(it).id }.each do |id|
      hold(@player, id, 1)
      Game::AddToShowcase.new.call(player: @player, card_season_id: id).value!
    end
  end

  def written_statements(&request)
    statements = []
    record = ->(*, payload) { statements << payload[:sql] if payload[:sql].match?(/\A\s*(INSERT|UPDATE|DELETE)\b/i) }
    ActiveSupport::Notifications.subscribed(record, "sql.active_record", &request)
    statements
  end

  def stage_slugs = css_select(".profile-stage__slot > a.card-link").map { it["href"][%r{/cards/([^/]+)/}, 1] }

  test "with no season published Me still links to the achievements and says there is no season" do
    catalog_seasons(:one).update_columns(status: "draft", published_at: nil)
    sign_in(@player)

    get me_path(locale: :en)

    assert_response :success
    assert_select ".profile__no-season"
    assert_select "a.me-achievements__all[href='/en/achievements']"
  end

  test "a visitor is sent to the landing in its locale, without an alert" do
    get me_path(locale: :fr)

    assert_redirected_to home_path(locale: :fr)
    assert_nil flash[:alert]
  end

  test "Me is the player's own profile, a customize panel opening the title and the card back, the showcase, then how it works and the settings" do
    choose(:portal_one)
    sign_in(@player)

    written = written_statements { get me_path(locale: :en) }

    assert_response :success
    assert_empty written
    assert_select "title", /\AMy profile/
    assert_select "main .me[data-controller~=me][data-me-back-value=standard][data-action='back-picker:equipped->me#wear menu-theme-picker:chosen->me#wearTheme'] section.profile"
    assert_select "main h1#profile-heading", "Gabe the Brave"
    assert_select "header.profile-band + section.profile-stage + section.me-customize h2#me-customize-heading", "Customize"
    assert_select ".me-customize a.me-opener[href='#me-title-sheet'][aria-haspopup=dialog][aria-controls=me-title-sheet][data-bottom-sheet-opens=me-title-sheet]" do
      assert_select ".me-opener__kicker", "Title"
      assert_select ".me-opener__value", "Choose a title"
      assert_select ".me-opener__cue", "Change"
    end
    assert_select ".me-customize a.me-back-opener[href='#me-back-sheet'][data-bottom-sheet-opens=me-back-sheet]" do
      assert_select "[data-me-target=preview] .me-opener__value", "Standard"
      assert_select "[data-me-target=preview] img.back-picker__image[alt='']"
      assert_select ".me-opener__kicker", "Card back · only you"
      assert_select ".me-opener__cue", "Change"
    end
    assert_select ".profile-band .button, .profile-band .me-opener", false
    assert_select "header.profile-band + section.profile-stage h2#profile-stage-heading", "Showcase"
    assert_select ".profile-stage__actions [data-stage-flip-target=button] + a.button.button--secondary.button--small[href='/en/me/showcase']", "Edit the showcase"
    assert_select ".profile-stage a.button svg.pixel-icon.button__icon"
    assert_select "#showcase, .profile-showcase", false
    assert_select ".me-showcase-opener, #me-showcase-sheet", false
    assert_select "#profile-achievements-heading + a.me-achievements__all[href='/en/achievements'] #plus-achievements-badge.stream-slot"
    assert_select "main a[href='/en/how-it-works'], main a[href='/en/settings']", false
    assert_select "dialog#me-title-sheet:not([open]).bottom-sheet", 1
    assert_select "dialog#me-back-sheet:not([open]).bottom-sheet .back-picker", 1
    assert_select "#me-title-sheet-title", "Profile title"
    assert_select "#me-back-sheet-title", "Card back"
    assert_select "#me-back-sheet .me-sheet__intro", "Only you see it, on your face-down cards when you open a capsule."
    assert_select "[style]", false
  end

  test "the menu theme opener names the active theme and opens its sheet: a radio group named by its title, the default theme first and checked, each tile wearing its own theme" do
    sign_in(@player)

    written = written_statements { get me_path(locale: :en) }

    assert_empty written
    assert_select ".me-customize a.me-opener[href='#me-theme-sheet'][aria-haspopup=dialog][aria-controls=me-theme-sheet][data-bottom-sheet-opens=me-theme-sheet]" do
      assert_select ".me-opener__kicker", "Menu theme · only you"
      assert_select ".me-opener__value[data-me-target=theme]", "Original blue"
      assert_select ".me-opener__cue", "Change"
    end
    assert_select "dialog#me-theme-sheet:not([open]).bottom-sheet", 1
    assert_select "#me-theme-sheet-title", "Menu theme"
    assert_select "#me-theme-sheet .me-sheet__intro", "Only you see it, in your menus. Each theme set completed at 100% unlocks its own."
    assert_select "#me-theme-sheet .me-sheet__count .visually-hidden", "1 of 44 unlocked"
    assert_select "#me-theme-sheet [data-controller=menu-theme-picker][data-menu-theme-picker-active-value=default][data-action='keydown->menu-theme-picker#move submit->menu-theme-picker#choose']" do
      assert_select "[role=radiogroup][aria-labelledby=me-theme-sheet-title] [role=radio]", 44
      assert_select "[role=radio][aria-checked=true]", 1
      assert_select "p.visually-hidden[role=status][data-menu-theme-picker-target=status]", 1
      assert_select "template[data-menu-theme-picker-target=failure]", 1
    end
    assert_equal [ "default", *Game::MenuThemes::KEYS ], css_select("[data-menu-theme-picker-target=tile]").map { it["data-menu-theme"] }
    assert_select "[data-menu-theme=default][data-key=default][data-name='Original blue'] form[action='/en/personalization/theme']" do
      assert_select "input[name=theme][value='']", 1
      assert_select "button[type=submit][role=radio][aria-checked=true] .menu-theme-picker__name", "Original blue"
      assert_select ".menu-theme-picker__sample[aria-hidden=true]", ""
      assert_select ".menu-theme-picker__state .back-picker__chip--active", /Active/
      assert_select ".menu-theme-picker__state .menu-theme-picker__choose", "Choose"
    end
    assert_select "[data-menu-theme=rpg][data-key=rpg] > button[type=button][role=radio][aria-checked=false][aria-disabled=true][data-action='menu-theme-picker#explain']" do
      assert_select ".menu-theme-picker__name", "RPG"
      assert_select ".menu-theme-picker__sample[aria-hidden=true] img", 0
      assert_select ".menu-theme-picker__sample > .menu-theme-picker__accent + .menu-theme-picker__button", 1
      assert_select ".menu-theme-picker__progress[aria-hidden=true]", "Set not in the current season"
      assert_select ".menu-theme-picker__state .visually-hidden", "Locked. Set not in the current season."
      assert_select "[data-menu-theme-picker-target=note][hidden]", "Complete the RPG set at 100% to unlock this theme."
    end
    assert_select "[data-menu-theme=rpg] form", 0
  end

  test "a chosen theme is checked in its sheet and named by the opener; a locked theme whose set is in the season reads its progress" do
    rpg = insert_set([], { complete: 5 }, key: "rpg")
    record_set_tier!(@player, rpg, "complete", reached_by: "trade")
    Game::ChooseMenuTheme.new.call(player: @player, theme: "rpg").value!
    members = [ catalog_card_seasons(:common_card_one).id, catalog_card_seasons(:rare_card_one).id, *unheld_cards(2) ]
    insert_set(members, { bronze: 1, complete: 4 }, key: "horror")
    hold(@player, members.first, 1)
    sign_in(@player)

    get me_path(locale: :en)

    assert_select "html[data-menu-theme=rpg]"
    assert_select "a[href='#me-theme-sheet'] .me-opener__value", "RPG"
    assert_select "#me-theme-sheet .me-sheet__count .visually-hidden", "2 of 44 unlocked"
    assert_select "[data-controller=menu-theme-picker][data-menu-theme-picker-active-value=rpg]"
    assert_select "[data-key=rpg] form input[name=theme][value=rpg]", 1
    assert_html_fixture "menu_theme_sheet", "[data-controller=menu-theme-picker]"
    assert_select "[data-key=rpg] button[role=radio][aria-checked=true]", 1
    assert_select "[data-key=default] button[role=radio][aria-checked=false]", 1
    assert_select "[data-key=horror] button[aria-disabled=true]" do
      assert_select ".menu-theme-picker__progress[aria-hidden=true]", "Horror set · 1/4 cards"
      assert_select ".menu-theme-picker__state .visually-hidden", "Locked. Horror set, 1 of 4 cards."
    end
  end

  test "the settings are one tap away in the header menu, no link leads to a former Me screen, and with no post the title sheet offers no choice and says how to earn one" do
    sign_in(@player)

    get me_path(locale: :en)

    assert_select "#player-menu a[href='/en/settings']", 1
    assert_select "main a[href='/en/personalization']", false
    assert_select "main a[href^='https://buymeacoffee.com']", false
    assert_select "#me-title-sheet button.filter-chip", 0
    assert_select "#me-title-sheet .me-sheet__note", "No post yet. Rise in a service to earn one."
  end

  test "no tab leads to the profile any more, and its phone header is the top-level one" do
    sign_in(@player)

    get me_path(locale: :fr)

    assert_select "a.tab-bar__tab[href='/fr/me']", false
    assert_select "a.tab-bar__tab[aria-current]", false
    assert_select ".top-bar a.top-bar__phone-back", false
    assert_select ".top-bar__start > a.top-bar__bridge"
    assert_select ".top-bar__title"
  end

  test "the Me page with a stage of two chosen cards is captured for the browser tests" do
    travel_to Time.utc(2026, 1, 14, 12)
    choose(:common_card_one, :rare_card_one)
    unlock_card_back!(@player, "set-theme-rpg")
    sign_in(@player)

    get me_path(locale: :en)

    page = Nokogiri::HTML5(response.body)
    page.css("dialog").remove
    assert_html_fixture "me_page", ".me", html: page.to_html
  end

  test "each unlocked back has a template of its look for the preview, the locked ones none" do
    unlock_card_back!(@player, "set-theme-rpg")
    sign_in(@player)

    get me_path(locale: :en)

    assert_equal %w[amethyste argent emeraude rubis set-theme-rpg standard], css_select("template[data-me-target=back]").map { it["data-key"] }.sort
    rpg = css_select("template[data-me-target=back][data-key='set-theme-rpg']").sole
    assert_equal "RPG", rpg.at_css(".me-opener__value").text
  end

  test "the title sheet offers the member's post, worn and current, then no title as a form" do
    wear_post(@player)
    sign_in(@player)

    get me_path(locale: :fr)

    assert_select ".profile-band .profile-band__title", "Archiviste junior"
    assert_select ".me-customize a[href='#me-title-sheet'] .me-opener__value.profile-title", "Archiviste junior"
    assert_select "#me-title-sheet .me-sheet__intro", "Votre poste s'affiche sur votre profil, dans le fil d'activité et dans vos échanges."
    assert_equal [ "Mon poste : Archiviste junior", "Aucun titre" ], css_select("#me-title-sheet button.filter-chip").map { it.text.strip }
    assert_equal [ "none" ], css_select("#me-title-sheet form input[name=title]").map { it["value"] }
    assert_select "#me-title-sheet form[action='/fr/personalization/title'] input[name=_method][value=patch]", 1
    assert_select "#me-title-sheet button[aria-current=true]", 1
    assert_select "#me-title-sheet button[type=button][aria-current=true][data-action='bottom-sheet#close']", "Mon poste : Archiviste junior"
    assert_select "#me-title-sheet form button[aria-current]", false
    assert_select "#me-title-sheet .me-sheet__note", false
  end

  test "a member who holds a grade but has gone inactive reads the suspended post line, in both languages" do
    wear_post(@player)
    date_claims!(@player, 40.days.ago.utc.to_date)
    sign_in(@player)

    get me_path(locale: :en)
    assert_select "#me-title-sheet .me-sheet__note", "Your post is currently suspended for inactivity. Management invites you to claim your daily bonus to resume it."

    get me_path(locale: :fr)
    assert_select "#me-title-sheet .me-sheet__note", /suspendu pour inactivité/
  end

  test "a staff member's title sheet adds their staff title, and a staff member with no post also reads the no post line" do
    moderator = accounts_players(:moderator)
    sign_in(moderator)

    get me_path(locale: :en)

    assert_equal [ "No title", "Officer" ], css_select("#me-title-sheet button.filter-chip").map { it.text.strip }
    assert_select "#me-title-sheet button[type=button][aria-current=true]", "No title"
    assert_select "#me-title-sheet form input[name=title][value=staff]", 1
    assert_select "#me-title-sheet .me-sheet__note", "No post yet. Rise in a service to earn one."
  end

  test "a staff member with a post who wears the staff title is offered all three, the staff title current, on Me and on the sheet's own page" do
    moderator = accounts_players(:moderator)
    wear_post(moderator)
    Game::ChooseTitleDisplay.new.call(player: moderator, display: "staff").value!
    sign_in(moderator)

    [ me_path(locale: :en), me_sheet_path(:title, locale: :en) ].each do |path|
      get path

      assert_equal [ "My post: Junior Archivist", "No title", "Officer" ], css_select("#me-title-sheet button.filter-chip").map { it.text.strip }
      assert_select "#me-title-sheet button[type=button][aria-current=true]", count: 1, text: "Officer"
      assert_equal %w[post none], css_select("#me-title-sheet form input[name=title]").map { it["value"] }
      assert_select "#me-title-sheet .me-sheet__note", false
    end
  end

  test "a chosen title comes back on Me with its toast and the focus on the title" do
    wear_post(@player)
    Game::ChooseTitleDisplay.new.call(player: @player, display: "none").value!
    sign_in(@player)

    patch personalization_title_path(locale: :en), params: { title: "post" }

    assert_redirected_to me_path(locale: :en)
    follow_redirect!
    assert_select ".toast", /Title equipped/
    assert_select "a[href='#me-title-sheet'][autofocus] .me-opener__value", ACTIVE_TITLE_TEXT
    assert_select "[autofocus]", 1
  end

  test "the owner drags their chosen cards on the stage: each names its card and where to send its place, the cards filling in do not move" do
    choose(:portal_one, :common_card_one)
    hold(@player, catalog_card_seasons(:rare_card_one).id, 1)
    sign_in(@player)

    get me_path(locale: :en)

    floor = css_select(".profile-stage__floor[data-controller=stage-order]").sole
    assert_equal [ "%{title} is now in place %{position} of %{count}.", "The new order could not be saved." ],
      [ floor["data-stage-order-announcement-value"], floor["data-stage-order-failed-value"] ]
    assert_select floor, "ol.profile-stage__fan[data-stage-order-target=list]"
    slots = css_select(".profile-stage__slot[data-stage-order-target=slot]")
    assert_equal [ "/en/cards/portal/seasons/1/showcase", "/en/cards/tin-soldier/seasons/1/showcase" ], slots.map { it["data-url"] }
    assert slots.all? { it["data-action"].include?("pointerdown->stage-order#press") }
    assert_equal 3, css_select(".profile-stage__slot").size
    assert_equal "Place %{position} of %{count}", floor["data-stage-order-placing-value"]
    assert_select floor, "p.profile-stage__placing[data-stage-order-target=placing][aria-hidden=true][hidden]", ""
    assert_select floor, "p#profile-stage-status.visually-hidden[role=status][data-stage-order-target=status][data-turbo-permanent]", ""
    assert_select "#me-showcase-sheet, .showcase-removal__form", false
  end

  test "a single chosen card is not dragged, but the edit link stays" do
    choose(:portal_one)
    sign_in(@player)

    get me_path(locale: :en)

    assert_select "[data-controller=stage-order], [data-stage-order-target]", false
    assert_select ".profile-stage a.button[href='/en/me/showcase']", "Edit the showcase"
  end

  test "an owner with no chosen card gets the stage of their rarest cards and the edit link; a visitor neither the link nor the drag" do
    hold(@player, catalog_card_seasons(:rare_card_one).id, 1)
    hold(@player, catalog_card_seasons(:portal_one).id, 1)
    sign_in(@player)

    get me_path(locale: :en)

    assert_equal 2, css_select(".profile-stage__slot").size
    assert_select ".profile-stage a.button[href='/en/me/showcase']", "Edit the showcase"
    assert_select "[data-controller=stage-order]", false

    delete session_path(locale: :en)
    get brother_path(locale: :en, token: @player.token)

    assert_equal 2, css_select(".profile-stage__slot").size
    assert_select ".profile-stage a[href$='/me/showcase'], [data-controller=stage-order]", false
  end

  test "a visitor of the owner's profile sees the same name, title and showcase order, with no opener, back or sheet" do
    wear_post(@player)
    choose(:portal_one, :common_card_one)
    Game::MoveShowcaseCard.new.call(player: @player, card_season_id: catalog_card_seasons(:common_card_one).id, direction: "earlier").value!
    sign_in(@player)
    get me_path(locale: :en)
    mine = [ css_select("h1#profile-heading").text, css_select(".profile-band__title").text, stage_slugs.first(2) ]

    sign_in(accounts_players(:moderator))
    get brother_path(locale: :en, token: @player.token)

    assert_equal mine, [ css_select("h1#profile-heading").text, css_select(".profile-band__title").text, stage_slugs.first(2) ]
    assert_equal ACTIVE_TITLE_TEXT, mine[1]
    assert_equal %w[tin-soldier portal], stage_slugs.first(2)
    assert_select ".me-opener, .me-back-opener, dialog.bottom-sheet:not(#service-star-sheet), .back-picker, template[data-me-target]", false
    assert_select "[data-controller~=me]", false
  end

  test "a card opened from My profile goes back to it, labelled My profile; without a session the context is ignored" do
    choose(:portal_one)
    sign_in(@player)

    get me_path(locale: :en)
    href = css_select(".profile-stage__slot > a.card-link").sole["href"]
    assert_equal card_season_path(locale: :en, slug: "portal", number: 1, from: "me"), href

    get href
    assert_response :success
    assert_select ".top-bar__phone-back[href=?]", me_path(locale: :en), /My profile/

    delete session_path(locale: :en)
    get card_season_path(locale: :en, slug: "portal", number: 1, from: "me")
    assert_select ".top-bar__phone-back[href=?]", me_path(locale: :en), false
  end

  test "the old Personalization address redirects for good to Me in its locale" do
    get personalization_path(locale: :fr)

    assert_redirected_to "/fr/me"
    assert_response :moved_permanently
  end

  test "in French: the openers, the sheets and the links" do
    choose(:portal_one, :common_card_one)
    sign_in(@player)

    get me_path(locale: :fr)

    assert_select "title", /\AMon profil/
    assert_select "#me-customize-heading", "Personnalisation"
    assert_select "a[href='#me-title-sheet'] .me-opener__kicker", "Titre"
    assert_select "a[href='#me-title-sheet'] .me-opener__value", "Choisir un titre"
    assert_select "a[href='#me-title-sheet'] .me-opener__cue", "Modifier"
    assert_select ".me-back-opener .me-opener__kicker", "Dos de carte · vous seul"
    assert_select ".me-achievements__all", /Tout voir/
    assert_select "#me-title-sheet-title", "Titre de profil"
    assert_select "#me-back-sheet-title", "Dos de carte"
    assert_select "a[href='#me-theme-sheet'] .me-opener__kicker", "Thème de menu · vous seul"
    assert_select "a[href='#me-theme-sheet'] .me-opener__value", "Bleu d'origine"
    assert_select "#me-theme-sheet-title", "Thème de menu"
    assert_select "#me-theme-sheet .me-sheet__intro", "Vous seul le voyez, dans vos menus. Chaque set de thème complété à 100 % débloque le sien."
    assert_select "#me-theme-sheet .me-sheet__count .visually-hidden", "1 sur 44 débloqué"
    assert_select "[data-key=default] .menu-theme-picker__choose", "Choisir"
    assert_select "[data-key=rpg] [data-menu-theme-picker-target=note]", "Complétez le set RPG à 100 % pour débloquer ce thème."
    assert_select ".profile-stage a.button[href='/fr/me/showcase']", "Modifier la vitrine"
    assert_equal "%{title} est maintenant à la place %{position} sur %{count}.", css_select("[data-controller=stage-order]").sole["data-stage-order-announcement-value"]
  end

  test "no database id in the openers, the sheets' forms or the templates" do
    choose(:portal_one, :rare_card_one)
    unlock_card_back!(@player, "set-theme-rpg")
    sign_in(@player)

    get me_path(locale: :en)

    ids = [ @player.id, catalog_card_seasons(:portal_one).id, catalog_card_seasons(:rare_card_one).id ]
    markup = css_select(".me-opener, dialog.bottom-sheet, template[data-me-target], .profile-stage__floor").map(&:to_html).join
      .gsub(/name="authenticity_token" value="[^"]*"/, "").gsub(%r{/seasons/\d+|-(xs|s|m|grid)-[^"]*\.png|\b(19|20)\d\d\b}, "")
    ids.each { assert_no_match(/\b#{it}\b/, markup) }
  end
end
