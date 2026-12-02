module Game
  module DuelSeatByKey
    UUID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

    def self.call(stream_key)
      return nil unless stream_key.is_a?(String) && UUID.match?(stream_key)

      DuelSeat.find_by(stream_key:)
    end
  end
end
