require "test_helper"

class Game::DuelVersion2SchemaTest < ActiveSupport::TestCase
  def refused(&) = assert_raises(ActiveRecord::StatementInvalid) { Game::Duel.transaction(requires_new: true, &) }

  def finished(rules_version, **attributes)
    Game::Duel.create!({ state: "finished", result: "challenger", ending: "ko", ended_at: Time.current, started_at: 1.hour.ago,
      first_caller: "challenger", rules_version: }.merge(attributes))
  end

  test "a finished version-2 row is written without the shooting columns, live or deferred" do
    %w[live deferred practice].each { assert finished(2, mode: it) }
  end

  test "a finished version-2 row needs an ending of the shooting rules and no forfeit" do
    refused { finished(2, ending: nil) }
    refused { finished(2, ending: "points") }
    refused { finished(2, forfeited_by: "opponent") }
  end

  test "a version-2 duel still open holds no ending, and none is ever refused" do
    refused { Game::Duel.create!(rules_version: 2, state: "challenged", ending: "ko") }
    refused { Game::Duel.create!(rules_version: 2, state: "refused", ended_at: Time.current) }
  end

  test "a version-1 duel holds no ending" do
    refused { Game::Duel.create!(rules_version: 1, state: "challenged", ending: "ko") }
  end

  test "the replaced checks are validated" do
    validated = Game::Duel.connection.check_constraints(:game_duels).select(&:validated?).map(&:name)

    assert_includes validated, "game_duels_version_1_ending_check"
    assert_includes validated, "game_duels_version_2_row_check"
  end
end
