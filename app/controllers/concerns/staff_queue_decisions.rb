module StaffQueueDecisions
  extend ActiveSupport::Concern

  included { helper_method :queue }

  private
    def answer_decision(outcome)
      respond_to do |format|
        format.turbo_stream { outcome.is_a?(String) ? show_refusal(outcome) : render(outcome == :decided ? "staff_queues/decided" : outcome) }
        format.html { redirect_back_or_to back_office_path, status: :see_other, **(outcome.is_a?(String) ? { alert: outcome } : {}) }
      end
    end

    def show_refusal(message)
      @message = message
      render "staff_queues/refused"
    end

    def queue = @queue ||= StaffQueue.call
end
