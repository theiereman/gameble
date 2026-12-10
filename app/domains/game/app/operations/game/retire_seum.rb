module Game
  class RetireSeum < ApplicationOperation
    def call
      transaction do
        gauges = DuelSeum.delete_all
        seats = DuelSeat.where(seum_ready: true).update_all(seum_ready: false, updated_at: Time.current)
        publish(SeumRetired.new(data: { gauges:, seats: }), stream_name: Operation.stream_name(nil)) if gauges.positive? || seats.positive?
        gauges
      end
    end
  end
end
