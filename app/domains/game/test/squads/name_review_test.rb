require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"
require_relative "../../../accounts/test/support/moderation_records"
require "support/claude_writer_stubs"

# Claude screens each squad name after commit; a suspicious one is hidden from everyone but the leader.
class Game::Squads::NameReviewTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GamePacks
  include SquadFixtures
  include ModerationRecords
  include ClaudeWriterStubs

  setup do
    @world = build_squad_world
    @leader = @world.public_members.first
    @squad = @world.public_squad
    @staff = accounts_players(:moderator)
    @squad.update_columns(name_review: "pending")
  end

  def rename(name, player: @leader) = Game::Squads::RenameSquad.new.call(player:, name:)
  def record(result, key: @squad.name_key) = Game::Squads::RecordNameReview.new.call(squad_token: @squad.token, name_key: key, result:)
  def confirm(key: @squad.name_key) = Game::Squads::ConfirmNameFlag.new.call(staff: @staff, squad_token: @squad.token, name_key: key)
  def dismiss(key: @squad.name_key) = Game::Squads::DismissNameFlag.new.call(staff: @staff, squad_token: @squad.token, name_key: key)
  def review = @squad.reload.name_review
  def notices = Game::SquadNotice.where(kind: "name_hidden", subject_token: @squad.token)
  def shown_to(viewer) = Game::Squads::DisplayName.for(@squad.reload, viewer)

  test "founding and renaming a squad enqueue the check after commit with the name key" do
    player = @world.private_profile.tap { it.update!(visibility: :public) }
    assert_enqueued_jobs 1, only: Game::Squads::CheckSquadNameJob do
      Game::Squads::CreateSquad.new.call(player:, name: "Nouvelle Garde").value!
    end
    assert_equal "nouvellegarde", enqueued_jobs.find { it["job_class"] == Game::Squads::CheckSquadNameJob.name }["arguments"].last

    assert_enqueued_with(job: Game::Squads::CheckSquadNameJob, args: [ @squad.token, "gardenoire" ]) { rename("Garde Noire").value! }
    assert_equal [ "Garde Noire", "pending" ], @squad.reload.then { [ it.name, it.name_review ] }
  end

  test "renaming is for the leader, refuses a taken or invalid name and stops at three a day" do
    assert_equal :not_leader, rename("Garde Noire", player: @world.public_members.second).failure
    assert_equal :squad_name_taken, rename("garde  PLEINE").failure
    assert_equal :invalid_squad_name, rename("ab").failure

    assert_equal %w[Un Deux Trois].map { "Garde #{it}" }, %w[Un Deux Trois].map { rename("Garde #{it}").value!.name }
    assert_equal :squad_rename_limit, rename("Garde Quatre").failure
    @squad.update!(renamed_on: Date.yesterday)
    assert rename("Garde Quatre").success?
    assert_equal 1, @squad.reload.renames_today
  end

  test "a verdict of ok clears the name and a suspicious one flags it for its leader's bell" do
    assert_equal "clear", record(:ok).value!.name_review

    @squad.update_columns(name_review: "pending")
    event_count = -> { Rails.configuration.event_store.read.of_type([ Game::SquadNameReviewed ]).count }
    assert_difference event_count, 1 do
      assert_equal "flagged", record(:suspicious).value!.name_review
    end
    assert_equal [ @leader.id ], notices.pluck(:player_id)
  end

  test "a failed check leaves the name hidden from others as unchecked and tells nobody" do
    @squad.update_columns(name_review: "pending")
    assert_equal "unchecked", record(nil).value!.name_review
    assert_equal I18n.t("squads.hidden_name", serial: @squad.serial), shown_to(@world.public_members.second)
    assert_equal @squad.name, shown_to(@leader)
    assert_empty notices
  end

  test "a name waiting for its check is hidden from others, shown to its leader without a refusal notice" do
    @squad.update_columns(name_review: "pending")

    assert_equal I18n.t("squads.hidden_name", serial: @squad.serial), shown_to(@world.public_members.second)
    assert_equal @squad.name, shown_to(@leader)
    assert_not Game::Squads::DisplayName.refused?(@squad)
  end

  test "a verdict for an old name, or for a name staff decided, is ignored" do
    @squad.update_columns(name_review: "pending")
    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      assert_equal "pending", record(:suspicious, key: "anciennom").value!.name_review
    end
    @squad.update_columns(name_review: "confirmed")
    assert_equal "confirmed", record(:ok).value!.name_review
    @squad.update_columns(name_review: "clear")
    assert_equal "clear", record(:suspicious).value!.name_review
  end

  test "a flagged name shows the placeholder to everyone but the leader" do
    record(:suspicious)

    assert_equal @squad.name, shown_to(@leader)
    assert_equal "Cellule opérationnelle n° #{@squad.serial}", I18n.with_locale(:fr) { shown_to(@world.public_members.second) }
    assert_equal "Operational cell no. #{@squad.serial}", shown_to(nil)
    assert_equal "Operational cell no. #{@squad.serial}", Game::Squads::CrestsOf.for([ @world.public_members.second ]).values.sole.name
    assert_equal @squad.name, Game::Squads::CrestsOf.for([ @world.public_members.second ], viewer: @leader).values.sole.name
  end

  test "staff confirming keeps the name hidden and refuses it to the leader, dismissing shows it" do
    record(:suspicious)
    assert_equal "confirmed", confirm.value!.name_review
    assert_equal "Operational cell no. #{@squad.serial}", shown_to(@world.public_members.second)
    assert_equal [ :name_refused ], Game::SquadNotices.call(@leader).map(&:kind)

    assert_equal "clear", dismiss.value!.name_review
    assert_equal @squad.name, shown_to(@world.public_members.second)
    assert_empty notices
    assert_empty Game::SquadNotices.call(@leader)
  end

  test "staff decisions need the name key they saw, a staff member and a name awaiting a decision" do
    record(:suspicious)
    assert_equal :name_changed, confirm(key: "autre").failure
    assert_equal :name_changed, dismiss(key: "autre").failure
    assert_equal :staff_required, Game::Squads::ConfirmNameFlag.new.call(staff: @leader, squad_token: @squad.token, name_key: @squad.name_key).failure
    assert_equal "flagged", review

    @squad.update_columns(name_review: "pending")
    assert_equal :name_not_reviewable, confirm.failure
    assert_equal :name_not_reviewable, dismiss.failure
  end

  test "the job asks Claude, and the new failure codes read in both locales" do
    @squad.update_columns(name_review: "pending")
    with_name_screening("suspicious") do |claude|
      Game::Squads::CheckSquadNameJob.perform_now(@squad.token, @squad.name_key)
      assert_equal 1, claude.requests.size
    end
    assert_equal "flagged", review

    @squad.update_columns(name_review: "pending")
    with_name_screening("ok") { Game::Squads::CheckSquadNameJob.perform_now(@squad.token, "anciennom") }
    assert_equal "pending", review

    %i[en fr].each do |locale|
      I18n.with_locale(locale) do
        %i[squad_rename_limit name_changed name_not_reviewable staff_required].each do |code|
          assert_not_includes Game::Squads::RenameSquad.failure_message(code), "translation missing", "#{locale} #{code}"
        end
        assert_not_includes Accounts::ScreenName.failure_message(:screening_unavailable), "translation missing"
      end
    end
  end

  test "a failed or timed out check leaves the name unchecked" do
    @squad.update_columns(name_review: "pending")
    with_name_screening(Anthropic::Errors::APITimeoutError.new(url: URI("https://api.anthropic.com"))) do
      Game::Squads::CheckSquadNameJob.perform_now(@squad.token, @squad.name_key)
    end
    assert_equal "unchecked", review
  end

  test "the sweep marks a stale pending name unchecked and screens unchecked names again, 20 at most" do
    @squad.update_columns(name_review: "pending", name_review_at: 20.minutes.ago)
    @world.full_squad.update_columns(name_review: "pending", name_review_at: 1.minute.ago)

    assert_enqueued_jobs 1, only: Game::Squads::CheckSquadNameJob do
      Game::Squads::SweepJob.perform_now
    end
    assert_equal "unchecked", review
    assert_equal "pending", @world.full_squad.reload.name_review

    clear_enqueued_jobs
    21.times { |index| Game::Squad.create!(name: "Retry #{index + 100}", name_key: "retry#{index + 100}", leader_id: @leader.id, name_review: "unchecked", name_review_at: index.minutes.ago, **Game::Squads::Crest.columns) }
    assert_enqueued_jobs Game::Squads::NAME_RETRIES_PER_RUN, only: Game::Squads::CheckSquadNameJob do
      Game::Squads::SweepJob.perform_now
    end
  end

  def name_report(number, token: @squad.token)
    squad_name_report!(reporter: create_player(steam_id: "7656119796080#{number.to_s.rjust(4, "0")}"), reported: @leader, token:, text: @squad.name)
  end

  test "confirming or dismissing a name closes the reports about it in the same transaction and leaves other squads' alone" do
    mine = [ name_report(1), name_report(2) ]
    other = name_report(3, token: @world.full_squad.token)
    @squad.update_columns(name_review: "flagged")

    assert confirm.success?
    assert_equal [ true, true ], mine.map { !it.reload.handled_at.nil? }
    assert_nil other.reload.handled_at

    later = name_report(4)
    assert dismiss.success?
    assert_not_nil later.reload.handled_at
  end

  test "a refused decision closes no report" do
    report = name_report(5)

    assert_equal :name_changed, confirm(key: "autre").failure
    assert_nil report.reload.handled_at
  end

  test "a leader replaces a name staff refused with another, hidden until it is checked, and never with the same one" do
    refused = @squad.name
    record(:suspicious)
    confirm.value!

    assert_equal :squad_name_hidden, rename(refused.upcase).failure
    assert_equal [ "confirmed", refused ], @squad.reload.then { [ it.name_review, it.name ] }

    assert rename("Garde Noire").success?
    assert_equal [ "pending", "Garde Noire" ], @squad.reload.then { [ it.name_review, it.name ] }
    assert_equal I18n.t("squads.hidden_name", serial: @squad.serial), shown_to(@world.public_members.second)
    assert_empty Game::SquadNotices.call(@leader)
  end

  test "a squad that dissolves closes the open reports about its name" do
    report = name_report(6)

    @world.private_members.each { Game::Squads::RemovePlayerFromSquad.new.call(player: it).value! }
    assert_nil report.reload.handled_at

    @world.public_members.each { Game::Squads::RemovePlayerFromSquad.new.call(player: it).value! }
    assert_not_nil report.reload.handled_at
  end
end
