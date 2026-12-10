module Game
  module TierPublishing
    private

    def publish_tiers(player_id, reached)
      reached.each do |set_id, tier|
        event = tier == "complete" ? SetCompleted.new(data: { player_id:, set_id: }) : SetTierReached.new(data: { player_id:, set_id:, tier: })
        publish(event, stream_name: Operation.stream_name(player_id))
      end
      Success()
    end
  end
end
