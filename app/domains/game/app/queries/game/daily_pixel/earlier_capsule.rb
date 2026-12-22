module Game
  module DailyPixel
    # A capsule won on a day before today and never collected: today's panel is the only place left to collect it.
    module EarlierCapsule
      def self.waiting?(player, now: Time.current)
        PixelPlay.joins(:puzzle).where(player_id: player.id, capsule_pack_id: nil).where.not(capsule_odds: nil)
          .where(PixelPuzzle.arel_table[:puzzle_date].lt(now.utc.to_date)).exists?
      end
    end
  end
end
