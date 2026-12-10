require "support/live_duels"
require_relative "shooting_rules_in_force"

module LanesDuels
  include LiveDuels
  include ShootingRulesInForce

  def befriended_with_decks
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    befriend_online(@lea, @hugo)
    deck_of(@lea, name: "Lea deck")
    deck_of(@hugo, name: "Hugo deck")
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)
  end

  def deck_of(player, name:, size: 8)
    ids = ranked_cards(player, size)
    give_duel_values(ids, attack: 3, defence: 2)
    deck = Game::CreateDeck.new.call(player:, name:).value!
    ids.each.with_index(1) { |id, slot| Game::DeckCard.create!(deck:, slot:, card_season_id: id, card_id: card_of(id)) }
    deck
  end

  def go_offline(player) = Presences.close(player)

  def go_online(player) = Presences.open(player)

  def challenge_of(kind, deferred: false)
    return under_shooting_rules { lanes_challenge(deferred) } if kind == :shooting

    lanes_challenge(deferred)
  end

  def lanes_challenge(deferred)
    deferred ? go_offline(@hugo) : go_online(@hugo)
    Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: (2 if deferred)).value!
  end

  def duel_of(kind, deferred: false)
    return rounds_duel if kind == :rounds

    duel = challenge_of(kind, deferred:)
    accepting = -> { Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value! }
    kind == :shooting ? under_shooting_rules(&accepting) : accepting.call
  end

  def rounds_duel
    duel = Duels.instance_method(:active_duel).bind_call(self)
    duel.save!
    { "challenger" => @lea, "opponent" => @hugo }.each { |role, player| Game::DuelSeat.create!(duel:, role:, player_id: player.id, status: "seated") }
    duel
  end

  # Both decks at the given [ attack, defence ], drawn in the order of the snapshot.
  def rigged_lanes_duel(challenger:, opponent:)
    duel = duel_of(:lanes)
    { challenger:, opponent: }.each do |role, (attack, defence)|
      duel[:"#{role}_cards"] = duel.snapshot(role).map { it.merge(attack:, defence:) }
      duel[:"#{role}_draw_order"] = (0...duel.snapshot(role).size).to_a
    end
    duel.save!
    duel
  end

  # One revealed turn: each side's [ card index, lane ] pairs, none of them for a side that placed nothing.
  def play_lanes_turn(duel, challenger: [], opponent: [])
    { "challenger" => challenger, "opponent" => opponent }.each do |role, cards|
      (cards.empty? ? [ [ nil, nil ] ] : cards).each.with_index(1) do |(card_index, lane), position|
        Game::DuelPlacement.create!(duel:, turn: duel.revealed_turns + 1, role:, position:, card_index:, lane:)
      end
    end
    duel.update!(revealed_turns: duel.revealed_turns + 1, move_number: duel.move_number + 2)
    board = Game::Duel.find(duel.id).revealed_board
    duel.update!(challenger_score: board.scores[:challenger], opponent_score: board.scores[:opponent])
  end

  # A card committed to the turn under way, which the other seat has not seen.
  def commit_lanes_card(duel, role, card_index:, lane:)
    Game::DuelPlacement.create!(duel:, turn: duel.revealed_turns + 1, role:, position: 1, card_index:, lane:)
  end

  def end_duel(duel)
    ended = duel.state == "challenged" ? { state: "lapsed" } : { state: "finished", result: "challenger", ending: { shooting: "life", lanes: "points" }[duel.kind] }
    Game::Duel.where(id: duel.id).update_all(**ended, ended_at: Time.current, move_deadline_at: nil)
    Game::DuelSeat.where(duel_id: duel.id).update_all(status: "left")
    Game::Duel.find(duel.id)
  end

  def end_by_absence(duel)
    end_duel(duel)
    Game::Duel.where(id: duel.id).update_all(ending: "absence")
    Game::Duel.find(duel.id)
  end

  def sweep_duel_deadlines = Game::SweepDuelDeadlinesJob.perform_now

  def deferred_duel_sent = Game::Duel.where(mode: "deferred").sole

  def next_hand_card(token, role = :challenger)
    duel = Game::DuelByToken.call(token)
    Game::DuelRules.for(duel.rules_version).hand(duel.revealed_board, role, duel.draw_order(role)).first
  end

  def perform_the_bot = perform_enqueued_jobs(only: Game::DuelBotJob)

  def practice_duel_state = Game::Duel.practice.sole.state

  def duel_capsules_granted = Game::Pack.where(kind: "duel").count

  def assert_no_draw_order(text, duel)
    assert_no_match(/draw_?order/i, text)
    %i[challenger opponent].map { duel.reload.draw_order(it) }.reject(&:empty?).each do |order|
      assert_not_includes text.delete(" \n"), order.to_json
    end
  end
end
