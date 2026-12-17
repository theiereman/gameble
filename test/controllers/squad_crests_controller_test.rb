require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/squad_fixtures"

class SquadCrestsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include SquadFixtures

  ROOT = "[data-controller~=crest-editor]".freeze
  CHOICE = { shape: "banner", pattern: "chevron", color_1: "violet", color_2: "gold", icon: "eagle" }.freeze

  setup do
    @world = build_squad_world
    @squad = @world.public_squad
    @leader = @world.public_members.first
  end

  def editor_path(squad = @squad) = squad_crest_path(locale: :fr, token: squad.token)

  def crest_columns = @squad.reload.slice(:crest_shape, :crest_pattern, :crest_color_1, :crest_color_2, :crest_icon).symbolize_keys

  def checked(field) = css_select("input[name='crest[#{field}]'][checked]").map { it["value"] }

  test "the leader reaches the editor from the settings and finds the squad's crest preselected" do
    sign_in(@leader)

    get squad_settings_path(locale: :fr, token: @squad.token)
    assert_select ".squad__setting", text: /Blason/ do
      assert_select "a.button--link[href=?]", editor_path, "Modifier le blason"
    end

    get editor_path
    assert_response :success
    assert_select "h1.visually-hidden", "Blason de Les Veilleurs"
    assert_select "svg.crest.crest--size-160[role=img][aria-label=?]", "Blason : écu, uni, bleu profond et or, étoile"
    assert_select ".crest-editor__name", "Les Veilleurs"
    assert_equal [ [ "shield" ], [ "plain" ], [ "deep" ], [ "gold" ], [ "star" ] ], %i[shape pattern color_1 color_2 icon].map { checked(it) }
    assert_select "[role=radiogroup][aria-labelledby=crest-editor-shape] input[type=radio]", 6
    assert_select "[role=radiogroup][aria-labelledby=crest-editor-pattern] input[type=radio]", 6
    assert_select "[role=radiogroup][aria-labelledby=crest-editor-color-1] input[type=radio]", 10
    assert_select "[role=radiogroup][aria-labelledby=crest-editor-color-2] input[type=radio]", 10
    assert_select "[role=radiogroup][aria-labelledby=crest-editor-icon] input[type=radio]", 8
    assert_select "#crest-editor-color-1", text: /Couleur 1\s*·\s*Bleu profond/
    assert_select "label.crest-editor__option", text: "Fleur de lys"
    assert_select "template[data-crest-editor-target=template]", 6 + 36 + 8
    assert_select "button[type=submit].button--primary", "Enregistrer"
    assert_select "[style]", 0
    assert_html_fixture "crest_editor", ROOT
  end

  test "a member who is not the leader is refused the editor and the save, and sees no link to it" do
    before = crest_columns
    sign_in(@world.public_members.second)

    get editor_path
    assert_response :forbidden
    patch editor_path, params: { crest: CHOICE }
    assert_response :forbidden
    get squad_settings_path(locale: :fr, token: @squad.token)
    assert_select "a[href=?]", editor_path, 0
    assert_equal before, crest_columns
  end

  test "the leader saves the crest and lands on the settings with the toast" do
    sign_in(@leader)

    patch editor_path, params: { crest: CHOICE }

    assert_redirected_to squad_settings_path(locale: :fr, token: @squad.token)
    assert_equal "Blason enregistré.", flash[:notice]
    assert_equal({ crest_shape: "banner", crest_pattern: "chevron", crest_color_1: "violet", crest_color_2: "gold", crest_icon: "eagle" }, crest_columns)
  end

  test "a piece outside its list re-renders the editor with the inline line and keeps every other choice" do
    sign_in(@leader)
    before = crest_columns

    patch editor_path, params: { crest: CHOICE.merge(icon: "skull") }

    assert_response :unprocessable_content
    assert_equal before, crest_columns
    assert_select "p#crest-editor-failed[tabindex='-1'][autofocus]", "Le blason n'a pas été enregistré. Réessayez."
    assert_select "button[type=submit][aria-describedby=crest-editor-failed]"
    assert_equal [ [ "banner" ], [ "chevron" ], [ "violet" ], [ "gold" ], [ "star" ] ], %i[shape pattern color_1 color_2 icon].map { checked(it) }
    assert_select "svg[role=img][aria-label=?]", "Blason : bannière, chevron, violet et or, étoile"
    assert_select "[data-crest-editor-saved-value*=shield]"
  end

  test "a dissolved or unknown squad has no editor, and its save goes back to the directory" do
    sign_in(@world.former_leader)

    get editor_path(@world.dissolved_squad)
    assert_response :not_found
    get squad_crest_path(locale: :fr, token: "a" * 24)
    assert_response :not_found

    patch editor_path(@world.dissolved_squad), params: { crest: CHOICE }
    assert_redirected_to squads_path(locale: :fr)
    assert_equal I18n.t("errors.game.squad_dissolved", locale: :fr), flash[:alert]
  end
end
