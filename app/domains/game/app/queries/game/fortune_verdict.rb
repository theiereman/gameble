module Game
  module FortuneVerdict
    Verdict = Data.define(:player, :index) do
      def label = FortuneIndex.label(index)
    end

    def self.winner(now: Time.current)
      fortune = Fortune.of_period(:last_week, now).ranked.where(player_id: Accounts::Relations.players.visibility_public.select(:id)).first
      Verdict.new(player: Accounts::Relations.players.find(fortune.player_id), index: FortuneIndex.of(fortune.z_score)) if fortune
    end
  end
end
