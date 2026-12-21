require_relative "squad_fixtures"

# A running war between two squads of two players each, written straight into the tables, with the duels and capsules its figures read.
module SquadWars
  include SquadFixtures

  def build_war(starts_at: Time.utc(2026, 12, 14))
    @monday = starts_at
    @ours, @theirs = Array.new(2) { |side| Array.new(2) { |index| squad_player(side, index) } }
    Game::SquadWarRound.create!(starts_at: @monday)
    @war = Game::SquadWar.create!(starts_at: @monday, ends_at: @monday + Game::SquadWar::DURATION)
    @our_side, @their_side = [ @ours, @theirs ].each_with_index.map do |members, index|
      side = Game::SquadWarSide.create!(war: @war, starts_at: @monday, squad: found_squad("Escouade #{index}", members, "public"))
      members.each { Game::SquadWarMember.create!(side:, starts_at: @monday, player_id: it.id) }
      side
    end
  end

  def war_figures = Game::Squads::WarFigures.for(@war)

  def side_figures(side) = war_figures.find { it.side == side }

  def member_figures(side, player) = side_figures(side).members.find { it.player_id == player.id }

  def counters(figures) = [ figures.duels, figures.capsules, figures.sales ]

  def finish_war_duel(winner, loser, at: @monday + 1.day, war: @war, result: "challenger", mode: "live", ending: "life", state: "finished", rules_version: 2)
    finished = state == "finished"
    cards, order = rules_version < 3 ? [ [], [] ] : [ Array.new(8) { {} }, (0...8).to_a ]
    duel = Game::Duel.create!(rules_version:, state:, result: (result if finished), ending: (ending if finished), mode:, squad_war_id: war&.id,
      started_at: at - 1.hour, first_caller: "challenger", challenger_life: 3, opponent_life: 0, ended_at: at, shot_days: (1 if mode == "deferred"),
      challenger_cards: cards, opponent_cards: cards, challenger_draw_order: order, opponent_draw_order: order)
    Game::DuelSeat.create!(duel:, role: "challenger", player_id: winner.id, status: "left")
    Game::DuelSeat.create!(duel:, role: "opponent", player_id: loser.id, status: "left")
    duel
  end

  def finish_lanes_war_duel(winner, loser, at: @monday + 1.day)
    finish_war_duel(winner, loser, at:, ending: "points", rules_version: Game::DuelRules.of_kind(:lanes)::VERSION)
  end

  def move_into_war(duel, challenger:, opponent:)
    Game::Duel.where(id: duel.id).update_all(squad_war_id: @war.id)
    { "challenger" => challenger, "opponent" => opponent }.each { |role, player| Game::DuelSeat.where(duel_id: duel.id, role:).update_all(player_id: player.id) }
  end

  def play_under_season_rules(duel)
    size = Game::DuelRules.arena::DECK_SIZE
    cards = Array.new(size) { duel.challenger_cards.first }
    order = (0...size).to_a
    duel.update_columns(rules_version: Game::DuelRules.arena::VERSION, challenger_cards: cards, opponent_cards: cards,
      challenger_draw_order: order, opponent_draw_order: order)
  end

  def settle_wars! = Game::SquadWar.update_all(status: "settled")

  def sit_out!(squad, reason) = Game::SquadSitOut.create!(squad_id: squad.id, starts_at: Game::Squads.week_start(Time.current), reason:)

  def another_war(starts_at)
    Game::SquadWarRound.create!(starts_at:)
    Game::SquadWar.create!(starts_at:, ends_at: starts_at + Game::SquadWar::DURATION)
  end
end
