require_relative "player_records"
require_relative "moderation_records"
require_relative "announcement_records"
require "support/singleton_stub"

# What the accounts tables hold, arranged and counted for the tests of the web layer.
module AccountRows
  include PlayerRecords
  include ModerationRecords
  include AnnouncementRecords
  include SingletonStub

  def update_player!(player, **attributes) = Accounts::Player.find(player.id).update!(attributes)
  def update_every_player!(**attributes) = Accounts::Player.update_all(attributes)
  def stored_visibility(name) = Accounts::Player.visibilities.fetch(name)
  def email_hash_of(address) = Accounts::EmailHash.call(address)

  def add_identity!(player, provider:, uid:) = Accounts::Identity.create!(player:, provider:, uid:)
  def identity_count = Accounts::Identity.count
  def delete_identities!(player) = Accounts::Identity.where(player_id: player.id).delete_all

  def record_moderation_action!(**attributes) = Accounts::ModerationAction.create!(**attributes)
  def moderation_action_count = Accounts::ModerationAction.count
  def last_moderation_kind(player) = Accounts::ModerationAction.where(player:).order(:id).last.kind

  def report_count = Accounts::Report.count
  def unhandled_report_count = Accounts::Report.unhandled.count
  def sole_report = Accounts::Report.sole
  def awaiting_report_against?(player) = Accounts::Report.where(reported: player, handled_at: nil).exists?
  def handle_all_reports! = Accounts::Report.update_all(handled_at: Time.current)

  def report_at!(reported, reporter:, reason:, created_at:)
    Accounts::Report.create!(reporter:, reported:, reason:, created_at:)
  end

  def sole_announcement = Accounts::Announcement.sole
  def show_announcement!(message_en:, message_fr:) = Accounts::Announcement.create!(message_en:, message_fr:, shown: true)
  def announcement_dismissal_count = Accounts::AnnouncementDismissal.count

  def feedback_count = Accounts::Feedback.count
  def push_device_count = Accounts::PushDevice.count
  def sole_push_device = Accounts::PushDevice.sole

  def release_note_count = Accounts::ReleaseNote.count
  def release_note_read?(note, player) = Accounts::ReleaseNoteRead.exists?(release_note_id: note.id, player_id: player.id)
  def release_note_read_count = Accounts::ReleaseNoteRead.count
  def release_note_reader_ids = Accounts::ReleaseNoteRead.pluck(:player_id)

  def stubbing_translation(replacement, &) = stub_singleton(Accounts::ClaudeWriter, :translate, replacement, &)
  def stubbing_wording_translations(replacement, &) = stub_singleton(Accounts::ClaudeWriter, :translate_wordings, replacement, &)
  def stubbing_release_changes(replacement, &) = stub_singleton(Accounts::GithubReleaseChanges, :for, replacement, &)

  # Sets the adapter GitHub is read through; answers the one it replaces.
  def swap_release_changes_adapter(adapter)
    Accounts::GithubReleaseChanges.connection_adapter.tap { Accounts::GithubReleaseChanges.connection_adapter = adapter }
  end

  def last_seen_job_count = enqueued_jobs.count { it["job_class"] == Accounts::NoteLastSeenJob.name }
  def assert_no_jobs_besides_last_seen(&) = assert_no_enqueued_jobs(except: Accounts::NoteLastSeenJob, &)
  def assert_no_last_seen_job(&) = assert_no_enqueued_jobs(only: Accounts::NoteLastSeenJob, &)
  def assert_last_seen_enqueued(player, at, &) = assert_enqueued_with(job: Accounts::NoteLastSeenJob, args: [ player.id, at ], &)
end
