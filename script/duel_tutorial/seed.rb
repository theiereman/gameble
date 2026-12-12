# Prepares one scene of the duel tutorial on a throwaway database and prints the path to record as JSON.
# Run by script/duel_tutorial/record; it rigs duel values and draw orders, so never point it at real data.
raise "gameble_tutorial_* databases only" unless ActiveRecord::Base.connection.current_database.start_with?("gameble_tutorial_")

scene = ARGV.fetch(0)
player = Accounts::SignIn.new.call(steam_id: DevSignInsController.steam_id(0), persona_name: DevSignInsController.persona_name(0)).value!
deck = Game::Deck.find_by!(player_id: player.id, name: "Balanced")

def place(player, duel, turn, cards)
  Game::PlaceCards.new.call(player:, token: duel.token, turn:, cards: cards.map { |card, lane| { card:, lane: } }).value!
end

# Each side's first cards take these duel values, [ATK, DEF], and are drawn in this order.
def rig(duel, challenger:, opponent:)
  { challenger:, opponent: }.each do |role, values|
    cards = duel.snapshot(role).map.with_index do |card, index|
      attack, defence = values[index]
      attack ? card.merge(attack:, defence:) : card
    end
    duel[:"#{role}_cards"] = cards
    duel[:"#{role}_draw_order"] = (0...cards.size).to_a
  end
  duel.move_deadline_at = 1.hour.from_now
  duel.save!
end

def practice_duel(player, deck, **values)
  duel = Game::StartPracticeDuel.new.call(player:, deck_token: deck.token).value!
  rig(duel, **values)
  [ duel, Accounts::PlayersById.call(duel.seats.map(&:player_id)).find(&:bot?) ]
end

path =
  case scene
  when "stats", "deck"
    "/duels/decks/#{deck.token}"
  when "place"
    duel, = practice_duel(player, deck, challenger: [ [ 6, 2 ], [ 4, 3 ], [ 2, 2 ], [ 9, 2 ] ], opponent: [])
    "/duels/#{duel.token}"
  when "reveal"
    duel, bot = practice_duel(player, deck, challenger: [ [ 6, 2 ], [ 3, 2 ], [ 4, 2 ], [ 9, 2 ] ], opponent: [ [ 2, 1 ], [ 1, 3 ] ])
    place(bot, duel, 1, [ [ 0, 1 ], [ 1, 2 ] ])
    "/duels/#{duel.token}"
  when "wear"
    duel, bot = practice_duel(player, deck, challenger: [ [ 2, 3 ], [ 3, 2 ], [ 5, 1 ], [ 9, 2 ] ], opponent: [ [ 3, 2 ], [ 6, 1 ] ])
    place(bot, duel, 1, [ [ 0, 1 ], [ 1, 2 ] ])
    "/duels/#{duel.token}"
  when "win"
    duel, bot = practice_duel(player, deck, challenger: [ [ 3, 3 ], [ 3, 3 ], [ 4, 2 ], [ 5, 2 ] ], opponent: [ [ 9, 1 ], [ 8, 1 ], [ 3, 1 ], [ 2, 1 ] ])
    (1..3).each do |turn|
      place(bot, duel, turn, [ [ turn - 1, turn ] ])
      place(player, duel, turn, [ [ turn - 1, turn ] ])
    end
    Game::SeeDuelTurns.new.call(player:, token: duel.token, turn: 3).value!
    place(bot, duel, 4, [ [ 3, 1 ] ])
    "/duels/#{duel.token}"
  end

puts({ path: }.to_json)
