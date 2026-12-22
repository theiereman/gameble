require "test_helper"
require "support/custom_sets"
require_relative "support/capacity_slots"
require_relative "../../accounts/test/support/player_records"
require_relative "../../catalog/test/support/card_seasons"

class Game::CustomSetSharingTest < ActiveSupport::TestCase
  include CustomSets
  include CapacitySlots
  include PlayerRecords
  include CardSeasons
  include ActiveJob::TestHelper

  setup do
    @owner = accounts_players(:player)
    @copier = accounts_players(:moderator)
    @custom_set = create_custom_set(@owner, name: "Name")
  end

  def show(token = @custom_set.token, player: @owner) = Game::ShowCustomSet.new.call(player:, token:)
  def hide(token = @custom_set.token, player: @owner) = Game::HideCustomSet.new.call(player:, token:)
  def copy(token = @custom_set.token, player: @copier) = Game::CopyCustomSet.new.call(player:, token:)
  def shown_tokens = Game::SharedCustomSets.call(@owner).map(&:token)

  def edit(name:, card_ids: fixture_card_ids.first(3))
    Game::EditCustomSet.new.call(player: @owner, token: @custom_set.token, name:, card_ids:).value!
  end

  def assert_refused(code)
    assert_no_difference -> { custom_set_count + custom_set_game_count + Rails.configuration.event_store.read.count } do
      assert_equal code, yield.failure
    end
  end

  test "a set is private until shown, and private again once hidden" do
    assert_empty shown_tokens

    show.value!
    assert_equal [ @custom_set.token ], shown_tokens
    assert Game::SharedCustomSets.find(@owner, @custom_set.token).shared?
    assert_equal 1, Rails.configuration.event_store.read.of_type(Game::CustomSetShown).count

    hide.value!
    assert_empty shown_tokens
    assert_nil Game::SharedCustomSets.find(@owner, @custom_set.token)
    assert_equal 1, Rails.configuration.event_store.read.of_type(Game::CustomSetHidden).count
  end

  test "another player's token or a library set is neither shown nor hidden" do
    library = create_library_set(@owner)

    [ [ @custom_set.token, @copier ], [ library.token, @owner ], [ "1" * 24, @owner ], [ nil, @owner ] ].each do |token, player|
      assert_refused(:custom_set_not_found) { show(token, player:) }
      assert_refused(:custom_set_not_found) { hide(token, player:) }
    end
  end

  test "a refused name, in any case, is not shown again until it changes" do
    edit(name: "Été")
    refuse_custom_set_name(@custom_set)

    assert_refused(:name_refused) { show }
    edit(name: "ÉTÉ")
    assert_refused(:name_refused) { show }

    edit(name: "Other")
    assert show.success?
  end

  test "an edit keeps a shown set shown, unless it takes the refused name back" do
    edit(name: "Barred")
    refuse_custom_set_name(@custom_set)
    edit(name: "Fine")
    show.value!

    edit(name: "New name", card_ids: fixture_card_ids.last(3))
    assert_equal [ [ "New name", fixture_card_ids.last(3).sort ] ], Game::SharedCustomSets.call(@owner).map { [ it.name, it.card_ids.sort ] }

    edit(name: "barred")
    assert_empty shown_tokens
  end

  test "a copy is a private set of the copier with the same name and games, which later edits leave alone" do
    show.value!

    copied = copy.value!

    assert_equal [ @copier.id, "Name", nil ], [ copied.player_id, copied.name, copied.shared_at ]
    assert_equal custom_set_game_ids(@custom_set), custom_set_game_ids(copied)
    assert_equal [ copied.id ], Rails.configuration.event_store.read.stream("Game::Player$#{@copier.id}").of_type(Game::CustomSetCopied).to_a.map { it.data[:custom_set_id] }

    edit(name: "Changed", card_ids: fixture_card_ids.last(3))
    assert_equal [ "Name", fixture_card_ids.first(3) ], [ copied.reload.name, custom_set_game_ids(copied) ]
  end

  test "a copy takes the next free number, its name cut to fit" do
    edit(name: "a" * 40)
    show.value!
    [ "a" * 40, "#{"a" * 36} (2)" ].each { create_custom_set(@copier, name: it) }

    assert_equal "#{"a" * 36} (3)", copy.value!.name
  end

  test "a set is copied once, renamed or not, until its copy is deleted" do
    show.value!
    copied = copy.value!
    Game::EditCustomSet.new.call(player: @copier, token: copied.token, name: "Mine", card_ids: fixture_card_ids.last(3)).value!

    assert_refused(:already_copied) { copy }
    assert_equal copied.token, Game::CustomSetCopy.token(@copier, @custom_set.token)

    Game::DeleteCustomSet.new.call(player: @copier, token: copied.token).value!
    assert copy.success?
  end

  test "a copy of a copy credits the first author, who has the set already" do
    show.value!
    copied = copy.value!
    show(copied.token, player: @copier).value!
    third = accounts_players(:administrator)

    second = copy(copied.token, player: third).value!

    assert_equal [ [ @custom_set.token, @owner.id ] ] * 2, [ copied, second ].map { [ it.original_token, it.original_author_id ] }
    assert_refused(:already_copied) { copy(player: third) }
    assert_refused(:already_copied) { copy(copied.token, player: @owner) }

    Game::DeleteCustomSet.new.call(player: @owner, token: @custom_set.token).value!
    assert_equal [ @custom_set.token, @owner.id ], second.reload.then { [ it.original_token, it.original_author_id ] }
  end

  test "the author of copied sets earns by the number of sets copied, not of copies" do
    sets = [ @custom_set, *Array.new(4) { create_custom_set(@owner, name: "Set #{it}") } ]
    sets.each { show(it.token).value! }
    copied = ->(player) { Game::AchievementProgress.call(player, [ :custom_sets_copied ]).fetch(:custom_sets_copied) }

    2.times { |index| copy(player: [ @copier, accounts_players(:administrator) ][index]).value! }
    assert_equal [ 1, 0 ], [ copied.call(@owner), copied.call(@copier) ]

    sets.drop(1).each { copy(it.token).value! }
    assert_equal 5, copied.call(@owner)
    assert_equal [ 1, 5, 10 ], %i[licence_granted franchise_network industry_standard].map { Game::Achievements.find(it).threshold }
  end

  test "an author whose account is deleted leaves the copies without their name" do
    show.value!
    copied = copy.value!

    Accounts::DeletePlayer.new.call(player: @owner).value!

    assert_equal [ @custom_set.token, nil ], copied.reload.then { [ it.original_token, it.original_author_id ] }
  end

  test "a copy re-checks the achievements of the copier and of the author" do
    show.value!

    assert_enqueued_with(job: Game::GrantAchievementsJob, args: [ @owner.id ]) { copy.value! }
  end

  test "a copy needs a free slot" do
    show.value!
    5.times { create_custom_set(@copier, name: "Set #{it}") }

    assert_refused(:too_many_sets) { copy }
  end

  test "one's own, a hidden, a library or an unknown set is not copied" do
    library = create_library_set(@owner)

    assert_refused(:custom_set_not_found) { copy }
    show.value!
    assert_refused(:custom_set_not_found) { copy(player: @owner) }
    [ library.token, "1" * 24, nil ].each { |token| assert_refused(:custom_set_not_found) { copy(token) } }
  end

  test "a shown set whose profile the copier cannot see is not copied" do
    show.value!

    [ [ "private", nil ], [ "friends_only", nil ], [ "public", Time.current ] ].each do |visibility, banned_at|
      force_visibility(@owner, visibility, banned_at:)

      assert_refused(:custom_set_not_found) { copy }
    end
  end

  test "a copy keeps only the games still in the catalog, and needs three of them" do
    edit(name: "Name", card_ids: fixture_card_ids.first(4))
    show.value!
    gone = fixture_card_ids.first
    unpublish_card!(gone)

    assert_equal fixture_card_ids.first(4) - [ gone ], custom_set_game_ids(copy.value!)

    unpublish_card!(fixture_card_ids.second)
    assert_refused(:too_few_games) { copy(player: accounts_players(:administrator)) }
  end

  private
    def unpublish_card!(card_id)
      unrate!(Catalog::CardSeasonFacts.call.where(card_id:).pluck(:id))
    end

    def refuse_custom_set_name(custom_set)
      Game::RefuseCustomSetName.new.call(staff: @copier, token: custom_set.token, name: custom_set.reload.name).value!
    end
end
