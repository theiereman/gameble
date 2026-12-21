require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../support/singleton_stub"
require_relative "../support/squad_fixtures"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/squad_wars"
require_relative "../../app/domains/game/test/support/game_packs"

class SquadsControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include SteamSignIn
  include SingletonStub
  include SquadFixtures
  include Friendships
  include SquadWars
  include GamePacks

  setup do
    @world = build_squad_world
    @free = accounts_players(:player)
  end

  test "a visitor is sent to the landing" do
    get squads_path(locale: :fr)

    assert_redirected_to home_path(locale: :fr)
  end

  test "the player menu sends a player without a squad to the directory and a member to their squad" do
    sign_in(@free)
    get own_squad_path(locale: :fr)
    assert_redirected_to squads_path(locale: :fr)

    sign_in(@world.public_members.first)
    get own_squad_path(locale: :fr)
    assert_redirected_to squad_path(locale: :fr, token: @world.public_squad.token)
  end

  test "the directory lists public squads, free seats first, each with its crest and a join button" do
    sign_in(@free)

    get squads_path(locale: :fr)

    assert_response :success
    assert_select "main h1", "Annuaire des escouades"
    assert_select ".squads__heading", /Escouades publiques\s*2/
    assert_select ".squads__row", 2
    assert_select ".squads__row:first-child" do
      assert_select ".squads__name", "Les Veilleurs"
      assert_select ".squads__facts", "4 / 5 membres · 0 victoire"
      assert_select "svg.crest.crest--size-32[aria-hidden=true]"
      assert_select "form[action=?] button[aria-label='Rejoindre Les Veilleurs']", squad_join_path(locale: :fr, token: @world.public_squad.token)
    end
    assert_select ".squads__row:last-child .squads__full", "Complète"
    assert_select ".squads__row", text: /Cercle Secret/, count: 0
    assert_select ".squads__row", text: /Ancienne Garde/, count: 0
    assert_select "dialog#squad-founding-sheet[open]", 0

    get squads_path(locale: :fr, found: 1)
    assert_select "dialog#squad-founding-sheet[open]"
    assert_html_fixture "squad_name_field", "#squad-founding-sheet [data-controller=name-counter]"
  end

  test "an empty directory says so" do
    [ @world.public_squad, @world.full_squad ].each { it.update!(dissolved_at: Time.current) }
    sign_in(@free)

    get squads_path(locale: :fr)

    assert_select ".empty-state, .squads__row", text: /Aucune escouade publique pour l'instant\./
  end

  test "a player in a squad sees the list without join or founding buttons, under a line naming their squad" do
    sign_in(@world.public_members.first)

    get squads_path(locale: :fr)

    assert_select ".squads__line a[href=?]", squad_path(locale: :fr, token: @world.public_squad.token), "Les Veilleurs"
    assert_select "form[action*='/join']", 0
    assert_select "dialog#squad-founding-sheet", 0
    assert_select "button", text: "Créer une escouade", count: 0
  end

  test "a private-profile player sees the join buttons disabled beside the private line" do
    force_visibility(@free, :private)
    sign_in(@free)

    get squads_path(locale: :fr)

    assert_select ".squads__line", /Votre profil est privé\u202F: vous ne pouvez pas rejoindre d'escouade\./
    assert_select ".squads__row:first-child button[aria-disabled=true][aria-describedby=squads-private-line]"
    assert_select "#squads-private-line"
    assert_select "form[action*='/join']", 0
  end

  test "the founding sheet founds a public squad and opens its page" do
    sign_in(@free)

    post squads_path(locale: :fr), params: { name: "Les Pixels Errants", visibility: "public" }

    squad = Game::SquadMembership.squad_of(@free)
    assert_equal "Les Pixels Errants", squad.name
    assert_redirected_to squad_path(locale: :fr, token: squad.token)
    assert_equal "Escouade créée", flash[:toast_title]
  end

  test "a name that is too short, too long or taken is refused inline with the sheet open" do
    sign_in(@free)

    { "ab" => "3 caractères au moins.", ("x" * 25) => "24 caractères au plus.", "les veilleurs" => "Ce nom est déjà pris." }.each do |name, line|
      post squads_path(locale: :fr), params: { name:, visibility: "private" }

      assert_response :unprocessable_content
      assert_select "dialog#squad-founding-sheet[open]" do
        assert_select ".squad-form__error", line
        assert_select ".squad-form__input--refused[value=?]", name
        assert_select "input[name=visibility][value=private][checked]"
      end
    end
    assert_nil Game::SquadMembership.squad_of(@free)
  end

  test "a player already in a squad cannot found another" do
    sign_in(@world.public_members.first)

    post squads_path(locale: :fr), params: { name: "Autre Garde", visibility: "public" }

    assert_response :forbidden
  end

  test "joining a public squad takes one click and lands on its page" do
    sign_in(@free)

    post squad_join_path(locale: :fr, token: @world.public_squad.token)

    assert_redirected_to squad_path(locale: :fr, token: @world.public_squad.token)
    assert_equal @world.public_squad, Game::SquadMembership.squad_of(@free)
    assert_equal "Escouade rejointe", flash[:toast_title]
  end

  test "a full squad says so and a dissolved squad's join goes back to the directory" do
    sign_in(@free)

    post squad_join_path(locale: :fr, token: @world.full_squad.token)
    assert_redirected_to squads_path(locale: :fr)
    assert_equal "Cette escouade vient d'être complétée.", flash[:alert]

    post squad_join_path(locale: :fr, token: @world.dissolved_squad.token)
    assert_redirected_to squads_path(locale: :fr)
    assert_equal I18n.t("errors.game.squad_dissolved", locale: :fr), flash[:alert]
  end

  test "a private squad shows its head alone to a player without a seat or an invitation, its members and record to a member" do
    squad = @world.private_squad
    sign_in(@free)

    get squad_path(locale: :fr, token: squad.token)
    assert_response :success
    assert_select ".squad__head .squad__name", "Cercle Secret"
    assert_select ".squad__tabs", 0
    assert_select ".squad__frame", 0
    assert_select ".squad__heading, .squad__roster", 0

    get squad_record_path(locale: :fr, token: squad.token)
    assert_redirected_to squad_path(locale: :fr, token: squad.token)

    sign_in(@world.private_members.first)
    get squad_path(locale: :fr, token: squad.token)
    assert_select ".squad__tabs"
  end

  test "a private squad cannot be joined from the page" do
    sign_in(@free)

    post squad_join_path(locale: :fr, token: @world.private_squad.token)

    assert_response :forbidden
  end

  test "a private-profile player's join is refused with its reason" do
    force_visibility(@free, :private)
    sign_in(@free)

    post squad_join_path(locale: :fr, token: @world.public_squad.token)

    assert_equal I18n.t("errors.game.profile_private", locale: :fr), flash[:alert]
    assert_nil Game::SquadMembership.squad_of(@free)
  end

  test "the squad page shows the head, the three tabs and the members, the leader first" do
    sign_in(@world.public_members.second)

    get squad_path(locale: :fr, token: @world.public_squad.token)

    assert_response :success
    assert_select ".squad__name", "Les Veilleurs"
    assert_select ".squad__head svg.crest.crest--size-96[aria-hidden=true]"
    assert_select ".squad__facts", /Publique\s+4 \/ 5 membres\s+0 victoire/
    assert_select "nav.tabs a.tabs__tab", 3
    assert_select "nav.tabs a.tabs__tab--current[aria-current=page]", "Membres"
    assert_select ".war-roster__table tbody tr", 4
    assert_select ".war-roster__table tbody tr:first-child .war-roster__role", "Chef d'escouade"
    assert_select ".squad__join", 0
  end

  test "a viewer outside the squad sees a join button and no settings tab" do
    sign_in(@free)

    get squad_path(locale: :fr, token: @world.public_squad.token)

    assert_select ".squad__join form[action=?]", squad_join_path(locale: :fr, token: @world.public_squad.token)
    assert_select "nav.tabs a.tabs__tab", 2
    assert_select "nav.tabs a[href=?]", squad_settings_path(locale: :fr, token: @world.public_squad.token), 0
  end

  test "a friends-only member's row has no profile link for a viewer outside the squad, and one for a friend" do
    shy = @world.public_members.third
    force_visibility(shy, :friends_only)
    sign_in(@free)

    get squad_path(locale: :fr, token: @world.public_squad.token)
    assert_select ".war-roster__member a[href=?]", brother_path(locale: :fr, token: shy.token), 0
    assert_select ".war-roster__member", text: /#{Regexp.escape(shy.persona_name)}/

    make_friends(@free, shy)
    get squad_path(locale: :fr, token: @world.public_squad.token)
    assert_select ".war-roster__member a[href=?]", brother_path(locale: :fr, token: shy.token)
  end

  test "a dissolved squad's token answers 404 at all three addresses" do
    sign_in(@free)

    [ squad_path(locale: :fr, token: @world.dissolved_squad.token), squad_record_path(locale: :fr, token: @world.dissolved_squad.token),
      squad_settings_path(locale: :fr, token: @world.dissolved_squad.token), squad_path(locale: :fr, token: "a" * 24) ].each do |path|
      get path
      assert_response :not_found
    end
  end

  test "the record tab has its empty state" do
    sign_in(@free)

    get squad_record_path(locale: :fr, token: @world.public_squad.token)

    assert_select "nav.tabs a.tabs__tab--current", "Palmarès"
    assert_select ".tabs__panel", /Aucune guerre pour l'instant\./
  end

  test "the record tab lists a settled war with the result, the score, the tiebreak and the week, and the head counts the win" do
    build_war(starts_at: Time.utc(2026, 12, 7))
    finish_war_duel(@ours.first, @theirs.first, at: @monday + 1.day)
    open_capsules!(@theirs.first, 2, on: @monday + 2.days)
    Game::Squads::SettleWar.new.call(war: @war, now: @monday + 8.days).value!
    sign_in(@free)

    get squad_record_path(locale: :fr, token: @their_side.squad.token)

    assert_select ".squad__war", 1
    assert_select ".squad__war-name", "Escouade 0"
    assert_select ".squad__war-result--won", "Victoire"
    assert_select ".squad__war-fronts", /50[[:space:]]?% – 50[[:space:]]?%/
    assert_select ".squad__war-week", text: "Départagé aux capsules"
    assert_select ".squad__war-week", text: "semaine du 7 décembre"
    assert_select ".visually-hidden", /\AVictoire contre Escouade 0, 50[[:space:]]?% à 50[[:space:]]?%, départagée aux capsules, semaine du 7 décembre\z/
    assert_select ".squad__facts", /1 victoire/
    get squad_record_path(locale: :fr, token: @our_side.squad.token)
    assert_select ".squad__war-result", "Défaite"
    assert_select ".squad__facts", /0 victoire/
  end

  test "only members open the settings" do
    sign_in(@free)
    get squad_settings_path(locale: :fr, token: @world.public_squad.token)
    assert_response :forbidden

    sign_in(@world.public_members.second)
    get squad_settings_path(locale: :fr, token: @world.public_squad.token)
    assert_response :success
    assert_select ".squad__setting", text: /Quitter l'escouade/
    assert_select "dialog#squad-leave"
  end

  test "a leader with members left hands over before leaving, then leaves" do
    leader, successor = @world.public_members.first, @world.public_members.second
    sign_in(leader)

    get squad_settings_path(locale: :fr, token: @world.public_squad.token)
    assert_select "dialog#squad-leave", 0, "a leader with members left hands over first"
    assert_select ".squad__note", "Nommez un autre chef avant de quitter l'escouade."

    post squad_leadership_path(locale: :fr, token: @world.public_squad.token), params: { successor: successor.token }
    assert_redirected_to squad_path(locale: :fr, token: @world.public_squad.token)
    assert_equal "Nouveau chef", flash[:toast_title]
    assert_equal successor.id, @world.public_squad.reload.leader_id

    post leave_squad_path(locale: :fr)
    assert_redirected_to squads_path(locale: :fr)
    assert_nil Game::SquadMembership.squad_of(leader)
    assert_equal "Escouade quittée", flash[:toast_title]
  end

  test "a member who is not the leader cannot hand over, and a hand-over to a stranger is refused" do
    sign_in(@world.public_members.second)
    post squad_leadership_path(locale: :fr, token: @world.public_squad.token), params: { successor: @world.public_members.third.token }
    assert_response :forbidden

    sign_in(@world.public_members.first)
    post squad_leadership_path(locale: :fr, token: @world.public_squad.token), params: { successor: @free.token }
    assert_equal I18n.t("errors.game.not_a_member", locale: :fr), flash[:alert]
  end

  test "a leader with members left cannot leave, and a player without a squad is refused" do
    sign_in(@world.public_members.first)
    post leave_squad_path(locale: :fr)
    assert_equal I18n.t("errors.game.leader_must_hand_over", locale: :fr), flash[:alert]

    sign_in(@free)
    post leave_squad_path(locale: :fr)
    assert_response :forbidden
  end

  test "a leave refused as not in squad after the squad was read goes back to the squads list" do
    sign_in(@world.public_members.second)
    refusing = Object.new.tap { |operation| operation.define_singleton_method(:call) { |**| Dry::Monads::Failure(:not_in_squad) } }

    stub_singleton(Game::Squads::LeaveSquad, :new, -> { refusing }) { post leave_squad_path(locale: :fr) }

    assert_redirected_to squads_path(locale: :fr)
  end

  test "the squad actions are limited per minute" do
    sign_in(@free)
    token = "a" * 24
    limited = [
      [ SquadsController, "squads.create.throttled", -> { post squads_path(locale: :fr), params: { name: "ab" } } ],
      [ SquadJoinsController, "squads.join.throttled", -> { post squad_join_path(locale: :fr, token:) } ],
      [ SquadLeavesController, "squads.leave.throttled", -> { post leave_squad_path(locale: :fr) } ],
      [ SquadLeadershipsController, "squads.leadership.throttled", -> { post squad_leadership_path(locale: :fr, token:) } ]
    ]

    limited.each do |controller, key, request|
      with_counting_rate_limit(controller) { 31.times { instance_exec(&request) } }

      assert_equal I18n.t(key, locale: :fr), flash[:alert], controller.name
    end
  end

  test "the squad page names the opponent of the week, or why a member has none" do
    monday = Time.current.utc.beginning_of_week
    Game::Squads::StartRound.new.call(starts_at: monday).value!
    Game::Squads::PairWar.new.call(squad_a: @world.public_squad, squad_b: @world.full_squad, starts_at: monday).value!
    sign_in(@world.public_members.first)

    get squad_path(locale: :en, token: @world.public_squad.token)

    assert_select ".squad__war-link a[href=?]", war_path(locale: :en)

    sign_in(@world.private_members.first)
    get squad_path(locale: :en, token: @world.private_squad.token)

    assert_select ".squad__war-note", "A squad needs 2 active members to be paired."
  end

  test "a member who joined after the pairing reads that they play next Monday's war, a rostered member does not" do
    pair_public_and_full_squads
    Game::Squads::JoinSquad.new.call(player: @free, squad_token: @world.public_squad.token).value!

    sign_in(@free)
    get squad_path(locale: :en, token: @world.public_squad.token)
    assert_select ".squad__war-note", "You joined after this war began: you play next Monday's war."

    sign_in(@world.public_members.second)
    get squad_path(locale: :en, token: @world.public_squad.token)
    assert_select ".squad__war-note", 0
  end

  test "the leave dialog names the lost war capsule only for a member on the roster while the war runs" do
    pair_public_and_full_squads
    Game::Squads::JoinSquad.new.call(player: @free, squad_token: @world.public_squad.token).value!

    sign_in(@world.public_members.second)
    get squad_settings_path(locale: :en, token: @world.public_squad.token)
    assert_select ".squad__dialog-form p", /lose this week's war capsule/

    sign_in(@free)
    get squad_settings_path(locale: :en, token: @world.public_squad.token)
    assert_select ".squad__dialog-form p", text: /war capsule/, count: 0
  end

  private

  def pair_public_and_full_squads
    monday = Time.current.utc.beginning_of_week
    Game::Squads::StartRound.new.call(starts_at: monday).value!
    Game::Squads::PairWar.new.call(squad_a: @world.public_squad, squad_b: @world.full_squad, starts_at: monday).value!
  end

  test "only the leader reads why the name is hidden or refused, with the way to rename it" do
    squad = @world.public_squad
    leader, member = @world.public_members.first(2)

    [ [ "flagged", "Le nom de l'escouade est masqué le temps que l'équipe de modération le vérifie." ],
      [ "confirmed", "Ce nom a été refusé. Choisissez-en un autre." ] ].each do |review, sentence|
      squad.update_columns(name_review: review)
      placeholder = I18n.with_locale(:fr) { Game::Squads::DisplayName.for(squad, nil) }
      sign_in(leader)

      get squad_path(locale: :fr, token: squad.token)
      assert_select ".squad__name-notice .squad__note", "#{sentence} Les autres joueurs voient «\u202f#{placeholder}\u202f»."
      assert_select ".squad__name-notice a[href=?]", squad_settings_path(locale: :fr, token: squad.token), text: "Renommer"

      get squad_settings_path(locale: :fr, token: squad.token)
      assert_select ".squad__name-notice .squad__note", /#{Regexp.escape(sentence)}/
      assert_select ".squad__name-notice a", 0
    end

    sign_in(member)
    get squad_path(locale: :fr, token: squad.token)
    assert_select ".squad__name-notice", 0
  end
end
