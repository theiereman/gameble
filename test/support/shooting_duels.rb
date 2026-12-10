require_relative "decks"
require_relative "../../app/domains/game/test/support/shooting_rules_in_force"

# Builds version-2 duels: a player's deck of eight ranked editions, a practice duel against the bot, and a duel whose
# frozen cards a test chooses.
module ShootingDuels
  include Decks

  def self.included(base)
    super
    base.include ShootingRulesInForce
    base.setup { force_shooting_rules }
    base.teardown { release_shooting_rules }
  end

  # A deck of eight ranked editions the player holds, each with the given [attack, defence]; the deck.
  def shooting_deck(player, values: Array.new(8) { [ 5, 3 ] }, name: "Practice deck")
    ids = ranked_cards(player, 8)
    ids.zip(values).each { |id, (attack, defence)| Catalog::CardSeason.where(id:).update_all(duel_attack: attack, duel_defence: defence) }
    deck = Game::CreateDeck.new.call(player:, name:).value!
    ids.each.with_index(1) { |id, slot| Game::DeckCard.create!(deck:, slot:, card_season_id: id, card_id: card_of(id)) }
    deck
  end

  def start_practice(player) = Game::StartPracticeDuel.new.call(player:).value!

  # Gives the duel's two frozen decks the given [attack, defence] pairs, the first shooter, and no shot played.
  def rig(duel, challenger:, opponent:, first: "challenger")
    lives = first == "challenger" ? [ 22, 21 ] : [ 21, 22 ]
    duel.shots.destroy_all
    duel.update!(challenger_cards: frozen(duel, :challenger, challenger), opponent_cards: frozen(duel, :opponent, opponent),
      first_caller: first, shooter: first, challenger_life: lives[0], opponent_life: lives[1], move_number: 0, move_deadline_at: nil)
    duel.reload
  end

  def frozen(duel, role, pairs)
    ids = duel.snapshot(role).map { it[:card_season_id] }
    pairs.each_with_index.map { |(attack, defence), index| { card_season_id: ids.fetch(index % ids.size), attack:, defence: } }
  end

  def seat_of(duel, role) = Game::DuelSeat.find_by!(duel_id: duel.id, role: role.to_s)

  def shoot(player, duel, card:, target:, **options)
    Game::Shoot.new.call(player:, token: duel.token, move_number: duel.reload.move_number, card:, target:, **options)
  end
end
