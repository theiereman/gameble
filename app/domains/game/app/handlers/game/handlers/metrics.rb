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
        aftermath.finished.each { ActiveRecord.after_all_transactions_commit { count(COUNTERS.fetch(Game::DuelFinished), nil) } }
      end

      def self.emit(event) = record(event, counter: COUNTERS.fetch(event.class), attributes: attributes(event))

      def self.record(event, counter:, attributes: nil, amount: nil)
        count(counter, attributes)
        name, field = amount
        Sentry::Metrics.distribution(name, event.data.fetch(field), unit: "picoin") if name
      rescue StandardError => error
        Rails.error.report(error, handled: true)
      end

      def self.count(name, attributes)
        Sentry::Metrics.count(name, attributes:)
      rescue StandardError => error
        Rails.error.report(error, handled: true)
      end

      def self.attributes(event) = event.is_a?(Game::SlotBought) ? { kind: event.data.fetch(:kind).to_s } : nil
      private_class_method :emit, :count, :attributes
    end
  end
end
