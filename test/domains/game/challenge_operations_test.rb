require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"

# A live challenge between friends: sent, accepted, refused in silence, cancelled and lapsed under the shooting rules.
class Game::ChallengeOperationsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include ShootingDuels

  setup do
    travel_to Time.zone.now.change(usec: 0)
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea, values: Array.new(8) { |index| [ index + 3, 2 ] }, name: "Lea deck")
    shooting_deck(@hugo, name: "Hugo deck")
    befriend(@lea, @hugo)
  end

  def send_challenge(player = @lea, friend = @hugo) = Game::ChallengeFriend.new.call(player:, friend_token: friend.token)

  def challenge = send_challenge.value!

  def answer(operation, duel, player: @hugo, move_number: duel.move_number)
    operation.new.call(player:, token: duel.token, move_number:)
  end

  def assert_failure(code, result) = assert_equal([ :failure, code ], [ result.failure? && :failure, result.failure ])

  def events(type) = Rails.configuration.event_store.read.of_type([ type ]).count

  test "a challenge to a reachable friend writes the challenger's snapshot, the seats and the 60 second deadline" do
    duel = challenge

    assert_equal [ "challenged", 2, "live", 0, 60.seconds.from_now ],
      [ duel.state, duel.rules_version, duel.mode, duel.move_number, duel.move_deadline_at ]
    assert_equal 8, duel.snapshot(:challenger).size
    assert_nil duel.opponent_cards
    assert_equal [ [ "challenger", "seated", @lea.id ], [ "opponent", "invited", @hugo.id ] ],
      duel.seats.sort_by(&:role).map { [ it.role, it.status, it.player_id ] }
    assert_equal 1, events(Game::DuelChallengeSent)
  end

  test "the lapse job waits for the deadline and two seconds, and is enqueued once the transaction commits" do
    duel = challenge
    job = enqueued_jobs.find { it["job_class"] == "Game::DuelDeadlineJob" }

    assert_equal [ duel.token, 0 ], job["arguments"]
    assert_equal (60.seconds.from_now + 2.seconds).to_i, Time.zone.parse(job["scheduled_at"]).to_i
  end

  test "a friend with no page open, past their lease, a stranger or a private friend is refused" do
    Accounts::Presence.where(player_id: @hugo.id).delete_all
    assert_failure :friend_unreachable, send_challenge

    Presences.open(@hugo, expires_at: 1.second.ago)
    assert_failure :friend_unreachable, send_challenge

    Presences.open(@hugo)
    @hugo.update_columns(visibility: Accounts::Player.visibilities[:private])
    assert_failure :friend_duels_closed, send_challenge

    Game::Friendship.delete_all
    @hugo.update_columns(visibility: Accounts::Player.visibilities[:friends_only])
    assert_failure :not_a_friend, send_challenge
    assert_equal 0, Game::Duel.count
  end

  test "a private challenger cannot challenge a friend" do
    @lea.update_columns(visibility: Accounts::Player.visibilities[:private])

    assert_failure :own_duels_closed, send_challenge
    assert_equal 0, Game::Duel.count
  end

  test "a removed friend cannot be challenged" do
    @hugo.update_columns(banned_at: Time.current)

    assert_failure :friend_removed, send_challenge
    assert_equal 0, Game::Duel.count
  end

  test "an unknown player is not a friend" do
    assert_failure :not_a_friend, Game::ChallengeFriend.new.call(player: @lea, friend_token: "nobody")
  end

  test "each refusal of a challenge reads in both languages" do
    %i[not_a_friend own_duels_closed friend_duels_closed friend_removed].each do |code|
      %i[en fr].each do |locale|
        I18n.with_locale(locale) { assert_not_includes Game::ChallengeFriend.failure_message(code), "Translation missing", "#{locale} #{code}" }
      end
    end
  end

  test "accepting is refused once the friendship ended or either player went private" do
    duel = challenge
    Game::Friendship.delete_all
    assert_failure :not_a_friend, answer(Game::AcceptChallenge, duel)

    befriend(@lea, @hugo)
    @hugo.update_columns(visibility: Accounts::Player.visibilities[:private])
    assert_failure :own_duels_closed, answer(Game::AcceptChallenge, duel)

    @hugo.update_columns(visibility: Accounts::Player.visibilities[:friends_only])
    @lea.update_columns(visibility: Accounts::Player.visibilities[:private])
    assert_failure :friend_duels_closed, answer(Game::AcceptChallenge, duel)

    @lea.update_columns(visibility: Accounts::Player.visibilities[:friends_only], banned_at: Time.current)
    assert_failure :friend_removed, answer(Game::AcceptChallenge, duel)
    assert_equal "challenged", duel.reload.state
  end

  test "a player or a friend already seated or invited in a live seat is busy" do
    duel = challenge
    assert_failure :already_in_duel, send_challenge
    assert_failure :already_in_duel, send_challenge(@hugo, @lea)

    other = accounts_players(:administrator)
    shooting_deck(other)
    befriend(other, @lea)
    befriend(other, @hugo)
    assert_failure :friend_busy, send_challenge(other, @hugo)
    assert_failure :friend_busy, send_challenge(other, @lea)
    assert_equal 1, Game::Duel.count
    assert_equal "challenged", duel.reload.state
  end

  test "without a complete deck the challenge is refused at send and at accept" do
    Game::DeckCard.of_player(@lea.id).delete_all
    assert_failure :deck_incomplete, send_challenge

    shooting_deck(@lea, name: "Another")
    sent = challenge
    Game::DeckCard.of_player(@hugo.id).delete_all
    assert_failure :deck_incomplete, answer(Game::AcceptChallenge, sent)
    assert_equal [ "challenged", "invited" ], [ sent.reload.state, sent.seats.find_by(role: "opponent").status ]
  end

  test "a deck over the budget is refused at send and at accept" do
    Game::DeckCard.of_player(@lea.id).delete_all
    shooting_deck(@lea, name: "Dear", values: Array.new(8) { [ 8, 4 ] })
    assert_failure :deck_over_budget, send_challenge

    Game::DeckCard.of_player(@lea.id).delete_all
    shooting_deck(@lea, name: "Fitting")
    sent = challenge
    Game::DeckCard.of_player(@hugo.id).delete_all
    shooting_deck(@hugo, name: "Dear", values: Array.new(8) { [ 8, 4 ] })
    assert_failure :deck_over_budget, answer(Game::AcceptChallenge, sent)
    assert_equal [ "challenged", "invited" ], [ sent.reload.state, sent.seats.find_by(role: "opponent").status ]
  end

  test "accepting freezes the friend's deck, draws the first shooter and opens both seats" do
    accepted = answer(Game::AcceptChallenge, challenge).value!

    assert_equal [ "active", 1, 30 ], [ accepted.state, accepted.move_number, (accepted.move_deadline_at - Time.current).round ]
    assert_includes %w[challenger opponent], accepted.shooter
    assert_equal accepted.shooter, accepted.first_caller
    assert_equal [ 21, 22 ], [ accepted.challenger_life, accepted.opponent_life ].sort
    assert_equal 8, accepted.snapshot(:opponent).size
    assert_equal %w[seated seated], accepted.seats.map(&:status)
    assert_equal 1, events(Game::DuelChallengeAccepted)
  end

  test "the first shooter is drawn at random" do
    firsts = Array.new(30) do
      duel = answer(Game::AcceptChallenge, challenge).value!
      duel.seats.each { it.update!(status: "left") }
      duel.first_caller
    end

    assert_equal %w[challenger opponent], firsts.uniq.sort
  end

  test "only the invited friend accepts, in time, at the move number sent" do
    duel = challenge

    assert_failure :duel_not_found, answer(Game::AcceptChallenge, duel, player: accounts_players(:administrator))
    assert_failure :not_your_move, answer(Game::AcceptChallenge, duel, player: @lea)
    assert_failure :not_your_move, answer(Game::AcceptChallenge, duel, move_number: 4)
    travel 61.seconds
    assert_failure :challenge_over, answer(Game::AcceptChallenge, duel)
    assert_equal "challenged", duel.reload.state
  end

  test "a refusal takes the friend's invitation and changes nothing the challenger can see" do
    duel = challenge
    before = [ duel.reload.state, duel.move_number, duel.updated_at, duel.seats.find_by(role: "challenger").attributes ]

    answer(Game::RefuseChallenge, duel).value!

    duel.reload
    assert_equal before, [ duel.state, duel.move_number, duel.updated_at, duel.seats.find_by(role: "challenger").attributes ]
    assert_equal "left", duel.seats.find_by(role: "opponent").status
    assert_failure :not_your_move, answer(Game::AcceptChallenge, duel)
    assert_nil Game::PendingChallenge.received(@hugo)
    assert_equal duel, Game::PendingChallenge.sent(@lea)
  end

  test "a refusal notifies the friend's stream only" do
    duel = challenge
    answer(Game::RefuseChallenge, duel).value!

    notices = PlayerStream.notices(Rails.configuration.event_store.read.of_type([ Game::DuelChallengeRefused ]).last)

    assert_equal [ [ @hugo.id, "refused", "opponent" ] ], notices.map { [ it[:player_id], it[:kind], it[:role] ] }
  end

  test "the challenger cancels while challenged and no one else can" do
    duel = challenge

    assert_failure :not_your_move, answer(Game::CancelChallenge, duel, player: @hugo)
    assert_failure :not_your_move, answer(Game::CancelChallenge, duel, player: @lea, move_number: 5)
    answer(Game::CancelChallenge, duel, player: @lea).value!

    duel.reload
    assert_equal [ "cancelled", 1, %w[left left] ], [ duel.state, duel.move_number, duel.seats.map(&:status) ]
    assert_equal 1, events(Game::DuelChallengeCancelled)
    assert_failure :challenge_over, answer(Game::AcceptChallenge, duel, move_number: 1)
    assert_failure :not_your_move, answer(Game::CancelChallenge, duel, player: @lea, move_number: 1)
  end

  test "a challenge unanswered past 60 seconds lapses with no result, and a repeated job does nothing" do
    duel = challenge
    travel 63.seconds

    Game::DuelDeadlineJob.perform_now(duel.token, 0)
    Game::DuelDeadlineJob.perform_now(duel.token, 0)

    duel.reload
    assert_equal [ "lapsed", nil, 1, %w[left left] ], [ duel.state, duel.result, duel.move_number, duel.seats.map(&:status) ]
    assert_equal 1, events(Game::DuelChallengeLapsed)
    assert_equal [ @hugo ], Game::ReachableFriends.call(@lea)
  end

  test "a deck edited after the send or the accept never changes the duel" do
    duel = challenge
    mine = duel.snapshot(:challenger)
    Game::DeckCard.of_player(@lea.id).where(slot: 1).delete_all
    answer(Game::AcceptChallenge, duel).value!
    theirs = duel.reload.snapshot(:opponent)
    Game::DeckCard.of_player(@hugo.id).delete_all

    duel = Game::Duel.find(duel.id)
    assert_equal [ mine, theirs ], [ duel.snapshot(:challenger), duel.snapshot(:opponent) ]
  end

  test "the friend sees the challenger's cards sorted by cost, never in queue order or with a deck name" do
    duel = challenge

    view = Game::DuelView.for(duel, duel.seats.find_by(role: "opponent"), locale: :en)

    assert_instance_of Game::ChallengeView, view
    costs = view.theirs.map { it.attack + it.defence }
    assert_equal costs.sort, costs
    assert_equal [ nil ], view.theirs.map(&:index).uniq
    assert_equal 8, view.theirs.size
    assert_not_includes view.to_h.to_s, "Lea deck"
    assert_empty Game::DuelView.for(duel, duel.seats.find_by(role: "challenger"), locale: :en).theirs
  end

  test "shots play once the challenge is accepted" do
    duel = answer(Game::AcceptChallenge, challenge).value!
    shooter = duel.shooter == "challenger" ? @lea : @hugo

    assert Game::Shoot.new.call(player: shooter, token: duel.token, move_number: 1, card: 0, target: 0).success?
    assert_equal 1, duel.reload.shots.count
  end
end
