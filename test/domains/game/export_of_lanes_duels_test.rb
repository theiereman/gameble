require "test_helper"
require_relative "../../../app/domains/game/test/support/lanes_duels"
require_relative "../../../app/domains/accounts/test/support/player_records"

# The data export lists a finished lanes duel with its revealed placements and scores, the opponent unnamed, and a duel in progress as
# the player's own view of it.
class Game::ExportOfLanesDuelsTest < ActiveSupport::TestCase
  include LanesDuels
  include PlayerRecords

  setup do
    befriended_with_decks
    @hugo.update!(persona_name: "Hugo")
    @duel = rigged_lanes_duel(challenger: [ 10, 1 ], opponent: [ 1, 3 ])
    play_lanes_turn(@duel, challenger: [ [ 0, 1 ] ], opponent: [ [ 1, 2 ] ])
    play_lanes_turn(@duel, challenger: [ [ 1, 1 ] ])
  end

  def export(player) = PlayerExport.new(fresh_player(player.id), locale: :en).to_h

  def slug_of(role, index)
    season_id = @duel.snapshot(role)[index][:card_season_id]
    Catalog::CardViews.call([ season_id ], locale: :en).fetch(season_id).id
  end

  def placements(entries) = entries&.map { [ it[:card][:slug], it[:lane] ] }

  test "a finished duel lists every revealed placement and the scores from the player's side" do
    end_duel(@duel)
    @duel.reload

    mine = export(@lea)[:duels].sole
    theirs = export(@hugo)[:duels].sole

    assert_equal [ @duel.challenger_score, @duel.opponent_score ], mine.values_at(:score, :opponentScore)
    assert_equal [ 1, 2 ], mine[:turns].map { it[:number] }
    assert_equal [ [ [ slug_of("challenger", 0), 1 ] ], [ [ slug_of("challenger", 1), 1 ] ] ], mine[:turns].map { placements(it[:you]) }
    assert_equal [ [ [ slug_of("opponent", 1), 2 ] ], [] ], mine[:turns].map { placements(it[:opponent]) }
    assert_equal mine[:turns].map { placements(it[:opponent]) }, theirs[:turns].map { placements(it[:you]) }
    assert_equal [], export(@lea)[:ongoingDuels]
  end

  test "a seat that placed nothing before the turn closed has no placement" do
    @duel.placements.where(role: "opponent", turn: 2).delete_all
    end_duel(@duel)

    assert_nil export(@lea)[:duels].sole[:turns].last[:opponent]
  end

  test "a duel in progress shows no placement the other seat has not revealed and no draw order" do
    commit_lanes_card(@duel, "opponent", card_index: 2, lane: 3)
    commit_lanes_card(@duel, "challenger", card_index: 2, lane: 2)

    mine = export(@lea)
    duel = mine[:ongoingDuels].sole

    assert_equal [], mine[:duels]
    assert_equal 3, duel[:turn]
    assert_equal [ [ slug_of("challenger", 2), 2 ] ], placements(duel[:you][:placed])
    assert_equal [ 1, 2 ], duel[:journal].map { it[:number] }
    assert_not_includes duel[:opponent].keys, :placed
    assert_not_includes duel[:journal].flat_map { placements(it[:opponent]) }.map(&:last), 3
    assert_no_draw_order(mine.to_json, @duel)
    [ "Hugo", @hugo.token, @duel.token ].each { assert_not_includes mine.to_json, it }
  end

  test "a deleted opponent keeps their moves and names nobody" do
    end_duel(@duel)
    Accounts::DeletePlayer.new.call(player: fresh_player(@hugo.id)).value!

    mine = export(@lea)

    assert_equal [ [ slug_of("opponent", 1), 2 ] ], placements(mine[:duels].sole[:turns].first[:opponent])
    assert_not_includes mine.to_json, "Hugo"
  end
end
