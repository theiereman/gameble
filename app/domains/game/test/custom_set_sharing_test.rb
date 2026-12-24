require "test_helper"
require "support/custom_sets"
require "support/holdings"
require_relative "../../accounts/test/support/player_records"

class Game::CustomSetSharingTest < ActiveSupport::TestCase
  include CustomSets
  include Holdings
  include PlayerRecords
  include ActiveJob::TestHelper

  setup do
    @owner = accounts_players(:player)
    @follower = accounts_players(:moderator)
    @custom_set = create_custom_set(@owner, name: "Name")
  end

  def show(token = @custom_set.token, player: @owner) = Game::ShowCustomSet.new.call(player:, token:)
  def hide(token = @custom_set.token, player: @owner) = Game::HideCustomSet.new.call(player:, token:)
  def follow(token = @custom_set.token, player: @follower) = Game::FollowCustomSet.new.call(player:, token:)
  def unfollow(token = @custom_set.token, player: @follower) = Game::UnfollowCustomSet.new.call(player:, token:)
  def aim(token = @custom_set.token, player: @follower) = Game::AddGoal.new.call(player:, custom_set: token)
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

    [ [ @custom_set.token, @follower ], [ library.token, @owner ], [ "1" * 24, @owner ], [ nil, @owner ] ].each do |token, player|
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

  test "a followed set shows the author's later edits, counted with the follower's own cards" do
    show.value!
    hold(@follower, catalog_card_seasons(:common_card_one).id)

    follow.value!
    edit(name: "Changed", card_ids: fixture_card_ids.first(4))

    entry = Game::FollowedCustomSets.call(@follower).sole
    assert_equal [ "Changed", 4, 1, @owner, 1, true ], [ entry.own_set.name, entry.own_set.total, entry.own_set.held, entry.owner, entry.followers, entry.followed ]
  end

  test "following twice counts once, and unfollowing what is not followed does nothing" do
    show.value!

    2.times { follow.value! }
    assert_equal 1, Game::CustomSetFollowers.count(@custom_set.token)
    assert_equal 1, Rails.configuration.event_store.read.of_type(Game::CustomSetFollowed).count

    2.times { assert unfollow.success? }
    assert_empty Game::FollowedCustomSets.call(@follower)
    assert_equal 1, Rails.configuration.event_store.read.of_type(Game::CustomSetUnfollowed).count
  end

  test "one's own, a hidden, a library or an unknown set is not followed" do
    library = create_library_set(@owner)

    assert_refused(:custom_set_not_found) { follow }
    show.value!
    assert_refused(:custom_set_not_found) { follow(player: @owner) }
    [ library.token, "1" * 24, nil ].each { |token| assert_refused(:custom_set_not_found) { follow(token) } }
  end

  test "a shown set whose author the player cannot see is neither followed nor listed" do
    show.value!

    [ [ "private", nil ], [ "friends_only", nil ], [ "public", Time.current ] ].each do |visibility, banned_at|
      force_visibility(@owner, visibility, banned_at:)

      assert_refused(:custom_set_not_found) { follow }
      assert_empty Game::ListedCustomSets.call(@follower)
    end
  end

  test "a set hidden then shown again comes back to its followers, without the goal they had on it" do
    show.value!
    follow.value!
    aim.value!

    perform_enqueued_jobs(only: Game::RecheckSharedGoalsJob) { hide.value! }
    assert_empty Game::FollowedCustomSets.call(@follower)
    assert_empty Game::GoalNeeds.call(@follower)

    show.value!
    assert_equal [ @custom_set.token ], Game::FollowedCustomSets.call(@follower).map { it.own_set.token }
    assert_empty Game::GoalNeeds.call(@follower)
  end

  test "an author out of sight, or a deleted account, drops the followers' goals" do
    departures = {
      private: -> { Accounts::SetVisibility.new.call(player: @owner, visibility: "private").value! },
      deleted: -> { Accounts::DeletePlayer.new.call(player: @owner).value! }
    }
    departures.each_value do |leave|
      force_visibility(@owner, "public")
      show.value!
      follow.value!
      aim.value!

      perform_enqueued_jobs(only: Game::RecheckSharedGoalsJob, &leave)

      assert_empty Game::GoalNeeds.call(@follower)
      assert_empty Game::FollowedCustomSets.call(@follower)
    end
    assert_equal 0, Game::CustomSetFollow.count
  end

  test "a friends-only author's set and its goal leave with the friendship" do
    force_visibility(@owner, "friends_only")
    Game::Friendship.create!(low_player_id: [ @owner.id, @follower.id ].min, high_player_id: [ @owner.id, @follower.id ].max)
    show.value!
    follow.value!
    aim.value!

    perform_enqueued_jobs(only: Game::RecheckSharedGoalsJob) { Game::RemoveFriend.new.call(player: @owner, friend: @follower).value! }

    assert_empty Game::GoalNeeds.call(@follower)
    assert_empty Game::FollowedCustomSets.call(@follower)
  end

  test "a goal needs the set to be followed, belongs to each player and goes with the follow" do
    show.value!
    assert_equal :custom_set_not_found, aim.failure

    follow.value!
    [ @follower, @owner ].each { aim(player: it).value! }
    assert_equal [ @owner.token, nil ], [ @follower, @owner ].map { Game::GoalNeeds.call(it).sole.custom_set_owner_token }

    unfollow.value!
    assert_empty Game::GoalNeeds.call(@follower)
    assert_equal 1, Game::GoalNeeds.call(@owner).size
  end

  test "an edit that completes the set for a follower ends their goal" do
    show.value!
    follow.value!
    aim.value!
    %i[rare_card_one portal_one legendary_card_one].each { hold(@follower, catalog_card_seasons(it).id) }

    perform_enqueued_jobs(only: Game::RecheckSharedGoalsJob) { edit(name: "Name", card_ids: fixture_card_ids.last(3)) }

    assert_empty Game::GoalNeeds.call(@follower)
  end

  test "deleting a set deletes its follows and goals, and checks the followers again" do
    show.value!
    follow.value!
    aim.value!

    assert_enqueued_with(job: Game::RecheckSharedGoalsJob, args: [ @follower.id ]) do
      Game::DeleteCustomSet.new.call(player: @owner, token: @custom_set.token).value!
    end
    assert_equal 0, Game::CustomSetFollow.count
    assert_empty Game::GoalNeeds.call(@follower)
  end

  test "fifty sets are followed at most, the hidden ones aside" do
    show.value!
    stub_const(Game::CustomSetFollow, :LIMIT, 1) do
      other = create_custom_set(@owner, name: "Other")
      show(other.token).value!
      follow.value!

      assert_refused(:too_many_followed_sets) { follow(other.token) }
      hide.value!
      assert follow(other.token).success?
    end
  end

  test "the author earns by the number of sets followed, not of followers, and the follower earns nothing" do
    sets = [ @custom_set, *Array.new(4) { create_custom_set(@owner, name: "Set #{it}") } ]
    sets.each { show(it.token).value! }
    followed = ->(player) { Game::AchievementProgress.call(player, [ :custom_sets_followed ]).fetch(:custom_sets_followed) }

    assert_enqueued_with(job: Game::GrantAchievementsJob, args: [ @owner.id ]) { follow.value! }
    follow(player: accounts_players(:administrator)).value!
    assert_equal [ 1, 0 ], [ followed.call(@owner), followed.call(@follower) ]

    sets.drop(1).each { follow(it.token).value! }
    assert_equal 5, followed.call(@owner)
    assert_equal [ 1, 5, 10 ], %i[licence_granted franchise_network industry_standard].map { Game::Achievements.find(it).threshold }
  end

  test "the public sets are listed by followers, by date or by the viewer's progress, and found by name or author" do
    @owner.update_columns(persona_name: "Zoé")
    second = create_custom_set(@owner, name: "Été", card_ids: fixture_card_ids.last(3))
    [ @custom_set, second ].each { show(it.token).value! }
    second_card = catalog_card_seasons(:legendary_card_one).id
    follow.value!
    hold(@follower, second_card)
    names = ->(**options) { Game::ListedCustomSets.call(@follower, **options).map(&:name) }

    assert_equal %w[Name Été], names.call
    assert_equal %w[Été Name], names.call(sort: "newest")
    assert_equal %w[Été Name], names.call(sort: "progress")
    assert_equal %w[Été], names.call(query: "ete")
    assert_equal %w[Name Été], names.call(query: "zoe")
    assert_equal %w[Name], names.call(followed: true)
    assert_empty names.call(friends: true)
    assert_empty names.call(query: "%")
  end

  private
    def refuse_custom_set_name(custom_set)
      Game::RefuseCustomSetName.new.call(staff: @follower, token: custom_set.token, name: custom_set.reload.name).value!
    end
end
