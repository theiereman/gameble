# Each seat of a duel has its own stream, named by the seat's key and the locale; a job renders the seat's board once
# a placement, a reveal or a change of presence commits.
module DuelStream
  EVENTS = [ Game::PracticeDuelStarted, Game::DuelChallengeAccepted, Game::DuelCardsPlaced,
    Game::DuelTurnRevealed, Game::DuelFinished, Game::DuelPresenceChanged, Game::ArenaRatingsChanged ].freeze

  BATCH = AfterCommitBatch.new(:duel_stream_batches) { |duel_ids| duel_ids.uniq.each { DuelStreamJob.perform_later(it) } }

  class << self
    def streamables(stream_key, locale = I18n.locale) = [ "duel", stream_key.to_s, locale.to_s ]

    def name(stream_key, locale) = streamables(stream_key, locale).join(":")

    def removed(aftermath)
      BATCH.add(aftermath.finished.map(&:duel_id))
    end

    def call(event)
      BATCH.add([ event.data.fetch(:duel_id) ])
    end
  end
end
