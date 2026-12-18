require "test_helper"
require_relative "../support/supporters"
require_relative "../../app/domains/accounts/test/support/player_records"

class PlayerNameComponentTest < ViewComponent::TestCase
  include Supporters
  include PlayerRecords

  setup do
    @owner = create_player(steam_id: "76561198000001111", persona_name: "Alice")
    @viewer = accounts_players(:player)
  end

  def name_for(player, viewer = @viewer) = render_inline(PlayerNameComponent.new(player:, viewer:))

  test "a visible player is a name linked to the profile by token" do
    name_for(@owner)
    assert_selector "a.player-name.player-name--linked[href=\"/en/brothers/#{@owner.token}\"]", text: "Alice"
  end

  test "a squad's crest sits before the linked name, decorative, and before a supporter's badge" do
    squad = Game::Squads::CrestsOf::Crest.new(token: "T" * 24, name: "Night Watch", crest_shape: "shield", crest_pattern: "plain", crest_color_1: "grey", crest_color_2: "sky", crest_icon: "star", crest_icon_color: "white")
    render_inline(PlayerNameComponent.new(player: @owner, viewer: @viewer, crests: { @owner.id => squad }, supporters: Set[@owner.id]))

    assert_selector ".player-name-group > .player-name-crested > svg.crest.crest--size-16[aria-hidden=true] + a.player-name--linked", text: "Alice"
    assert_selector ".player-name-group > .player-name-crested + .supporter-badge"
  end

  test "a player outside every squad gets no crest" do
    render_inline(PlayerNameComponent.new(player: @owner, viewer: @viewer, crests: {}))

    assert_no_selector ".crest"
    assert_no_selector ".player-name-crested"
  end

  test "a visible player is a bare name when the caller asks for no link" do
    render_inline(PlayerNameComponent.new(player: @owner, viewer: @viewer, linked: false))

    assert_selector "span.player-name", text: "Alice"
    assert_no_selector "a"
  end

  test "a private player shows as a bare name with no link" do
    @owner.update_columns(visibility: visibility_value("private"))
    name_for(@owner)

    assert_selector "span.player-name", text: "Alice"
    assert_no_selector "a"
    assert_no_selector ".player-name--linked"
  end

  test "a friends-only player is bare for a stranger" do
    @owner.update_columns(visibility: visibility_value("friends_only"))
    name_for(@owner)

    assert_selector "span.player-name", text: "Alice"
    assert_no_selector "a"
  end

  test "a banned or deleted player shows the anonymous key, never the name" do
    @owner.update_columns(banned_at: Time.current)
    name_for(@owner)
    assert_selector "span.player-name.player-name--anonymous", text: "An anonymous player"
    assert_no_text "Alice"

    @owner.update_columns(banned_at: nil, deleted_at: Time.current, steam_id: nil)
    name_for(@owner)
    assert_selector "span.player-name--anonymous"
    assert_no_selector "a"
  end

  test "a visitor reads a public name as a link and a private one bare" do
    name_for(@owner, nil)
    assert_selector "a.player-name--linked", text: "Alice"

    @owner.update_columns(visibility: visibility_value("private"))
    name_for(@owner, nil)
    assert_no_selector "a"
  end

  test "a player with no usable name shows the fallback name" do
    @owner.update_columns(persona_name: "​")
    name_for(@owner)

    assert_selector "a.player-name", text: I18n.t("shell.player.fallback_name")
  end

  test "the anonymous key reads in French" do
    @owner.update_columns(banned_at: Time.current)
    I18n.with_locale(:fr) { name_for(@owner) }

    assert_selector ".player-name--anonymous", text: "Un joueur anonyme"
  end

  test "a supporter in the list carries the compact VIP badge after the name; anyone else none" do
    grant_supporter(@owner)
    supporters = Game::SupporterStatus.for_players([ @owner ])

    render_inline(PlayerNameComponent.new(player: @owner, viewer: @viewer, supporters:))
    assert_selector ".player-name-group a.player-name + .supporter-badge.supporter-badge--compact[role=note]:not([tabindex])", text: "VIP"

    render_inline(PlayerNameComponent.new(player: @owner, viewer: @viewer))
    assert_no_selector ".supporter-badge"

    render_inline(PlayerNameComponent.new(player: @viewer, viewer: @viewer, supporters:))
    assert_no_selector ".supporter-badge"
  end

  test "a removed or nameless supporter shows no badge" do
    grant_supporter(@owner)
    supporters = Set[@owner.id]

    @owner.update_columns(persona_name: "​")
    render_inline(PlayerNameComponent.new(player: @owner, viewer: @viewer, supporters:))
    assert_no_selector ".supporter-badge"

    @owner.update_columns(persona_name: "Alice", banned_at: Time.current)
    render_inline(PlayerNameComponent.new(player: @owner, viewer: @viewer, supporters:))
    assert_no_selector ".supporter-badge"
  end
end
