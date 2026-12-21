require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../support/squad_fixtures"

class SquadSettingsControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include SteamSignIn
  include SquadFixtures

  setup do
    @world = build_squad_world
    @squad = @world.public_squad
    @leader, @member = @world.public_members.first(2)
  end

  def settings_path = squad_settings_path(locale: :fr, token: @squad.token)

  test "the leader's rename dialog holds the name field with its counter, and the settings hold the visibility as two pressed buttons, and no hand-over list" do
    sign_in(@leader)

    get settings_path

    assert_select "dialog#squad-rename form[action=?][method=post]", squad_rename_path(locale: :fr, token: @squad.token) do
      assert_select "input[name=_method][value=patch]"
      assert_select "label[for=squad-rename]", "Nom de l'escouade"
      assert_select "input#squad-rename[name=name][value=?]", "Les Veilleurs"
      assert_select ".squad-form__counter", "13 / 24"
      assert_select "button[type=submit]", "Enregistrer"
    end
    assert_select "dialog#squad-rename[open]", 0
    assert_select ".squad__settings #squad-rename", 0
    assert_select "form[action=?] .segmented[role=group][aria-labelledby=squad-visibility-label]", squad_visibility_path(locale: :fr, token: @squad.token) do
      assert_select "button[name=visibility][value=public][aria-pressed=true]", "Publique"
      assert_select "button[name=visibility][value=private][aria-pressed=false]", "Privée"
    end
    assert_select "a.squad__crest-edit[href=?][aria-label=?]", squad_crest_path(locale: :fr, token: @squad.token), "Modifier le blason"
    assert_select "button.squad__name-edit[aria-label=?]", "Renommer l'escouade"
    assert_select "dialog[id^=squad-leadership]", 0
  end

  test "a member reads the visibility as plain text" do
    sign_in(@member)

    get settings_path

    assert_select ".squad__setting", text: /Visibilité\s*Publique/
    assert_select "form[action=?]", squad_rename_path(locale: :fr, token: @squad.token), 0
    assert_select ".squad__settings button[aria-pressed]", 0
    assert_select ".squad__crest-edit, .squad__name-edit", 0
  end

  test "the leader renames the squad and lands back on the squad page" do
    sign_in(@leader)

    patch squad_rename_path(locale: :fr, token: @squad.token), params: { name: "Les Guetteurs" }

    assert_redirected_to squad_path(locale: :fr, token: @squad.token)
    assert_equal "Nom de l'escouade enregistré.", flash[:notice]
    assert_equal "Les Guetteurs", @squad.reload.name
  end

  test "a refused name shows inline under the field, which keeps it" do
    sign_in(@leader)

    { "ab" => "3 caractères au moins.", "garde pleine" => "Ce nom est déjà pris." }.each do |name, line|
      patch squad_rename_path(locale: :fr, token: @squad.token), params: { name: }

      assert_response :unprocessable_content
      assert_select "dialog#squad-rename[open] input#squad-rename.squad-form__input--refused[value=?][aria-invalid=true][aria-describedby=squad-rename-error]", name
      assert_select "#squad-rename-error", line
    end
    assert_equal "Les Veilleurs", @squad.reload.name
  end

  test "a fourth rename in a day is refused with its reason, and a member cannot rename" do
    sign_in(@leader)
    [ "Les Guetteurs", "Les Vigies", "Les Sentinelles" ].each { patch squad_rename_path(locale: :fr, token: @squad.token), params: { name: it } }

    patch squad_rename_path(locale: :fr, token: @squad.token), params: { name: "Les Gardiens" }
    assert_redirected_to squad_path(locale: :fr, token: @squad.token)
    assert_equal I18n.t("errors.game.squad_rename_limit", locale: :fr), flash[:alert]

    sign_in(@member)
    patch squad_rename_path(locale: :fr, token: @squad.token), params: { name: "Les Gardiens" }
    assert_response :forbidden
  end

  test "the leader sets the squad private or public, each said in the status line" do
    sign_in(@leader)

    { "private" => "Escouade privée : elle n'apparaît plus dans l'annuaire.", "public" => "Escouade publique : elle apparaît dans l'annuaire." }.each do |visibility, line|
      patch squad_visibility_path(locale: :fr, token: @squad.token), params: { visibility: }

      assert_redirected_to settings_path
      assert_equal line, flash[:notice]
      assert_equal visibility, @squad.reload.visibility
    end
  end

  test "an unknown visibility is refused with its reason, and a member cannot change it" do
    sign_in(@leader)
    patch squad_visibility_path(locale: :fr, token: @squad.token), params: { visibility: "secret" }
    assert_equal I18n.t("errors.game.invalid_squad_visibility", locale: :fr), flash[:alert]

    sign_in(@member)
    patch squad_visibility_path(locale: :fr, token: @squad.token), params: { visibility: "private" }
    assert_response :forbidden
  end

  test "renames and visibility changes are limited per minute" do
    sign_in(@member)
    token = "a" * 24
    limited = [
      [ SquadNamesController, "squads.rename.throttled", -> { patch squad_rename_path(locale: :fr, token:) } ],
      [ SquadVisibilitiesController, "squads.visibility.throttled", -> { patch squad_visibility_path(locale: :fr, token:) } ]
    ]

    limited.each do |controller, key, request|
      with_counting_rate_limit(controller) { 31.times { instance_exec(&request) } }

      assert_equal I18n.t(key, locale: :fr), flash[:alert], controller.name
    end
  end
end
