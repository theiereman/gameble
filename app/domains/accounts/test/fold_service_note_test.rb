require "test_helper"

class Accounts::FoldServiceNoteTest < ActiveSupport::TestCase
  setup { @player = accounts_players(:player) }

  def fold(note_id, folded: true) = Accounts::FoldServiceNote.new.call(player_id: @player.id, note_id:, folded:)

  def folded = @player.reload.folded_notes

  test "folding keeps the latest notes and unfolding forgets one" do
    fold("exceptional:abc")
    (1..6).each { fold("window:#{it}") }
    fold("window:6")
    assert_equal (1..6).map { "window:#{it}" }, folded

    fold("window:3", folded: false)
    assert_not_includes folded, "window:3"
  end

  test "anything else than a note is refused" do
    [ nil, "", "window:", "window:1x", "exceptional:", "a" * 200 ].each do |note_id|
      assert_equal Dry::Monads::Failure(:invalid_note), fold(note_id), note_id.inspect
    end
    assert_empty folded
  end
end
