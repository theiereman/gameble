# The job noting when a player was last seen.
module LastSeenJobs
  def last_seen_job_count = enqueued_jobs.count { it["job_class"] == Accounts::NoteLastSeenJob.name }
  def assert_no_jobs_besides_last_seen(&) = assert_no_enqueued_jobs(except: Accounts::NoteLastSeenJob, &)
  def assert_no_last_seen_job(&) = assert_no_enqueued_jobs(only: Accounts::NoteLastSeenJob, &)
  def assert_last_seen_enqueued(player, at, &) = assert_enqueued_with(job: Accounts::NoteLastSeenJob, args: [ player.id, at ], &)
end
