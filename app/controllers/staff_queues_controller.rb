class StaffQueuesController < ApplicationController
  def show
    authorize :staff_queue, :show?
    return redirect_to(home_path, status: :see_other) unless turbo_frame_request?

    @queue = StaffQueue.call
  end
end
