require "test_helper"
require_relative "../../app/domains/game/test/support/game_internals"

# Jobs leave only once their transaction commits
# (config/initializers/active_job.rb): every job class, the packs' own
# (inheriting ActiveJob::Base) and the frameworks' included.
class ActiveJobInitializerTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GameInternals

  class SampleJob < ActiveJob::Base
    def perform = nil
  end

  test "every job class enqueues after commit" do
    jobs = [ ActiveJob::Base, ApplicationJob, SampleJob, ActionMailer::MailDeliveryJob, Turbo::Streams::BroadcastJob ]
    settings = jobs.map { [ it, it.enqueue_after_transaction_commit ] } + game_job_commit_settings

    settings.each do |job, after_commit|
      assert after_commit, "#{job} enqueues inside the transaction"
    end
  end

  test "a job enqueued in a transaction leaves only once it commits" do
    ApplicationRecord.transaction do
      SampleJob.perform_later
      assert_no_enqueued_jobs
    end

    assert_enqueued_jobs 1, only: SampleJob
  end

  test "a job enqueued in a transaction that rolls back never leaves" do
    ApplicationRecord.transaction do
      SampleJob.perform_later
      raise ActiveRecord::Rollback
    end

    assert_no_enqueued_jobs
  end
end
