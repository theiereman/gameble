# Sends the staff queue's count to each staff player's private stream: computed when it runs, and only to those who are staff now.
class StaffQueueJob < ApplicationJob
  queue_as :default

  def perform
    staff = Accounts::StaffPlayers.call.to_a
    return if staff.empty?

    count = StaffQueue.count
    staff.each do |player|
      I18n.available_locales.each { PlayerStream.broadcast(player, it, partial: "staff_queues/broadcast", locals: { count: }) }
    end
  end
end
