# Sends each staff player's chip badge and Back-office line again on their private stream: the queue counted when it runs, and only to those who are staff now.
class StaffQueueJob < ApplicationJob
  queue_as :default

  def perform
    staff = Accounts::StaffPlayers.call.to_a
    return if staff.empty?

    count = StaffQueue.count
    staff.each do |player|
      pending = PlayerMenuPending.call(player, staff_queue_count: count)
      I18n.available_locales.each { PlayerStream.broadcast(player, it, partial: "staff_queues/broadcast", locals: { count:, pending: }) }
    end
  end
end
