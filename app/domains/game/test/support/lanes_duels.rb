require "support/live_duels"
require_relative "shooting_rules_in_force"

module LanesDuels
  include LiveDuels
  include ShootingRulesInForce

  def befriended_with_decks
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    befriend(@lea, @hugo)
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

  def end_duel(duel)
    ended = duel.state == "challenged" ? { state: "lapsed" } : { state: "finished", result: "challenger", ending: { shooting: "life", lanes: "points" }[duel.kind] }
    Game::Duel.where(id: duel.id).update_all(**ended, ended_at: Time.current, move_deadline_at: nil)
    Game::DuelSeat.where(duel_id: duel.id).update_all(status: "left")
    Game::Duel.find(duel.id)
  end

  def assert_no_draw_order(text, duel)
    assert_no_match(/draw_?order/i, text)
    %i[challenger opponent].map { duel.reload.draw_order(it) }.reject(&:empty?).each do |order|
      assert_not_includes text.delete(" \n"), order.to_json
    end
  end
end
