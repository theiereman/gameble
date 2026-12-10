require "test_helper"
require_relative "../support/running_release"
require_relative "../support/claude_writer_stubs"

class PrepareReleaseNoteJobTest < ActiveSupport::TestCase
  include ActionCable::TestHelper
  include RunningRelease
  include ClaudeWriterStubs

  setup do
    @administrator = accounts_players(:administrator)
    @note = write_release_note("v1.3.0", state: "preparing")
    with_anthropic_key
  end

  def changes
    Accounts::ReleaseChanges.new(since: "v1.2.1", head: "v1.3.0-rc.1", commits: [ { subject: "feat(booster): a capsule opens at once", credits: [] } ])
  end

  def condensed
    Accounts::CondensedChanges.new(changes, {
      "title" => "Les capsules s'ouvrent à l'instant", "intro" => "",
      "lines" => [ { "section" => "features", "text" => "Une capsule s'ouvre tout de suite.", "sources" => %w[f1] } ], "dropped" => []
    })
  end

  def prepare(condense:, translate: ->(**) { { title: "Capsules open at once", body: "## New\n- A capsule opens right away." } })
    changes = self.changes
    stub_singleton(Accounts::GithubReleaseChanges, :for, ->(_version) { changes }) do
      stub_singleton(Accounts::ClaudeWriter, :condense, condense) do
        stub_singleton(Accounts::ClaudeWriter, :translate, translate) { PrepareReleaseNoteJob.perform_now(@administrator, @note.token) }
      end
    end
  end

  test "Claude's condensed and translated note becomes the draft, and the list refreshes" do
    suggestion = condensed
    prepare(condense: ->(_changes) { suggestion })

    @note.reload
    assert_predicate @note, :draft?
    assert_equal [ "Les capsules s'ouvrent à l'instant", "## Nouveautés\n- Une capsule s'ouvre tout de suite." ], [ @note.title_fr, @note.body_fr ]
    assert_equal [ "Capsules open at once", "## New\n- A capsule opens right away." ], [ @note.title_en, @note.body_en ]
    assert_broadcasts(BackOffice::ReleaseNotesController::LIST_STREAM, 1)
  end

  test "without Claude's answer the draft is written from the commits" do
    prepare(condense: ->(_changes) { nil })

    @note.reload
    assert_predicate @note, :draft?
    assert_equal "## Nouveautés\n- A capsule opens at once", @note.body_fr
    assert_equal "## New\n- A capsule opens at once", @note.body_en
  end

  test "without a key Claude is not asked and the draft is written from the commits" do
    without_anthropic_key
    prepare(condense: ->(_changes) { flunk "Claude is asked without a key" })

    assert_equal "## Nouveautés\n- A capsule opens at once", @note.reload.body_fr
  end

  test "when GitHub gives no commits the note becomes a blank draft" do
    stub_singleton(Accounts::GithubReleaseChanges, :for, ->(_version) { nil }) { PrepareReleaseNoteJob.perform_now(@administrator, @note.token) }

    assert_predicate @note.reload, :draft?
    assert_equal "## Nouveautés\n- Les capsules s'ouvrent d'un coup", @note.body_fr
  end

  test "an unexpected error still hands the note over as a draft, then fails the job" do
    assert_raises(ArgumentError) { prepare(condense: ->(_changes) { raise ArgumentError, "broken" }) }

    assert_predicate @note.reload, :draft?
    assert_broadcasts(BackOffice::ReleaseNotesController::LIST_STREAM, 1)
  end
end
