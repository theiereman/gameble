module Game
  module Handlers
    module Metrics
      COUNTERS = {
        Accounts::PlayerRegistered => "player.registered",
        Game::PackOpened => "pack.opened",
        Game::SlotBought => "slot.bought",
        Game::DuelChallengeAccepted => "duel.started",
        Game::DuelFinished => "duel.finished"
      }.freeze
      EVENTS = COUNTERS.keys.freeze

      def self.call(event)
        ActiveRecord.after_all_transactions_commit { emit(event) }
      end

      def self.removed(aftermath)
        aftermath.finished.each { ActiveRecord.after_all_transactions_commit { MetricRecorder.count(COUNTERS.fetch(Game::DuelFinished), nil) } }
      end

      def self.emit(event) = MetricRecorder.record(event, counter: COUNTERS.fetch(event.class), attributes: attributes(event))

      def self.attributes(event) = event.is_a?(Game::SlotBought) ? { kind: event.data.fetch(:kind).to_s } : nil
      private_class_method :emit, :attributes
    end
  end
end
