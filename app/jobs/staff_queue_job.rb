# Sends the staff queue's count to each staff player's private stream: computed when it runs, and only to those who are staff now.
class StaffQueueJob < ApplicationJob
  queue_as :default

  def perform
    staff = Accounts::StaffPlayers.call.to_a
    return if staff.empty?

    count = StaffQueue.count
    staff.each do |player|
      I18n.available_locales.each { broadcast(player, it, count) }
    end
  end

  private

  def broadcast(player, locale, count)
    content = I18n.with_locale(locale) do
      ApplicationController.render(partial: "staff_queues/broadcast", formats: [ :turbo_stream ], locals: { count: })
    end
    Turbo::StreamsChannel.broadcast_stream_to(*PlayerStream.streamables(player, locale), content:)
  end
end
