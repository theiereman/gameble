require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"

class Game::Squads::CreateSquadTest < ActiveSupport::TestCase
  include GamePacks
  include SquadFixtures

  setup do
    @player = accounts_players(:player)
    @world = build_squad_world
  end

  def create(name = "Les Aigles", player: @player, **options) = Game::Squads::CreateSquad.new.call(player:, name:, **options)

  test "founding makes a public squad of one led by the founder, with the default crest" do
    squad = create.value!

    assert_equal "Les Aigles", squad.name
    assert_equal "lesaigles", squad.name_key
    assert squad.public?
    assert_equal @player.id, squad.leader_id
    assert_equal [ @player.id ], Game::SquadMember.where(squad_id: squad.id).pluck(:player_id)
    assert_equal Game::Squads::Crest.columns, squad.slice(*Game::Squads::Crest.columns.keys).symbolize_keys
    assert_equal "pending", squad.name_review
    assert_equal 24, squad.token.size
    assert_not_nil squad.serial
  end

  test "a private squad can be founded, and the change time is stamped" do
    squad = create(visibility: "private").value!

    assert_not squad.public?
    assert_in_delta Time.current, Game::PlayerState.find_by!(player_id: @player.id).squad_changed_at, 5
  end

  test "founding is published once, with the squad token and the founder" do
    squad = create.value!

    assert_equal [ { squad_token: squad.token, name_key: squad.name_key, player_ids: [ @player.id ] } ], game_events(@player, Game::SquadCreated).map(&:data)
  end

  test "a player already in a squad cannot found another" do
    assert_equal :already_in_squad, create(player: @world.public_members.first).failure
  end

  test "a second founding within an hour is refused, then allowed after it" do
    squad = create.value!
    Game::Squads::LeaveSquad.new.call(player: @player).value!

    assert_equal :squad_cooldown, create("Les Faucons").failure
    travel_to(Game::Squads::SQUAD_CHANGE_COOLDOWN.from_now + 1.minute) { assert create("Les Faucons").success? }
    assert squad.reload.dissolved?
  end

  test "a name needs 3 to 24 characters without control or invisible ones" do
    [ "ab", "a" * 25, "", nil, "Les\u0000Aigles", "Les​Aigles", "Les‮Aigles", "  ab  ", "!!!!" ].each do |name|
      assert_equal :invalid_squad_name, create(name).failure, name.inspect
    end
    assert create("abc").success?
  end

  test "a name that looks like the placeholder is refused" do
    assert_equal :invalid_squad_name, create("Cellule opérationnelle n° 12").failure
  end

  test "a name is unique ignoring case, accents and look-alikes, while live" do
    create("Les Aigles").value!

    [ "les aigles", "LÉS AIGLÈS", "Les-Aigles", "Ｌes Aigles" ].each do |name|
      assert_equal :squad_name_taken, create(name, player: accounts_players(:moderator)).failure, name
    end
    assert_equal :squad_name_taken, create("Les Veilleurs", player: accounts_players(:moderator)).failure
  end

  test "a dissolved squad's name can be taken again" do
    assert create("Ancienne Garde").success?
  end

  test "an unknown visibility is refused" do
    assert_equal :invalid_squad_visibility, create(visibility: "friends").failure
  end

  test "a private-profile or banned player cannot found" do
    assert_equal :profile_private, create(player: @world.private_profile).failure
    assert_equal :player_required, create(player: @world.banned).failure
  end

  test "a refusal writes nothing" do
    assert_no_difference [ -> { Game::Squad.count }, -> { Game::SquadMember.count }, -> { Rails.configuration.event_store.read.count } ] do
      create("ab")
      create(player: @world.private_profile)
    end
  end
end
