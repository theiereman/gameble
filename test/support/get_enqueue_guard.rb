# A GET writes nothing to the primary, and the only work it may leave behind is
# a job named here; any other job enqueued while a GET or HEAD runs fails the test.
module GetEnqueueGuard
  ALLOWED_JOBS = {
    "Accounts::NoteLastSeenJob" => "the player's last-seen housekeeping, throttled, enqueued on any signed-in page",
    "CardShareImageJob" => "the card page's missing share preview is rendered once, apart from the request",
    "ReadOnlyProbeController::ProbeJob" => "the test-only probe that proves enqueueing from a GET is permitted"
  }.freeze

  MUTEX = Mutex.new
  VIOLATIONS = []
  READING_KEY = :get_enqueue_guard_reading

  def self.install
    ActiveSupport::Notifications.subscribe("start_processing.action_controller") do |*, payload|
      ActiveSupport::IsolatedExecutionState[READING_KEY] = %w[GET HEAD].include?(payload[:method])
    end
    ActiveSupport::Notifications.subscribe("process_action.action_controller") do
      ActiveSupport::IsolatedExecutionState[READING_KEY] = false
    end
    ActiveSupport::Notifications.subscribe("enqueue.active_job") do |*, payload|
      name = payload[:job].class.name
      next unless ActiveSupport::IsolatedExecutionState[READING_KEY] && !ALLOWED_JOBS.key?(name)

      MUTEX.synchronize { VIOLATIONS << name }
    end
  end

  def self.reset = MUTEX.synchronize { VIOLATIONS.clear }

  def self.violations = MUTEX.synchronize { VIOLATIONS.uniq }
end
