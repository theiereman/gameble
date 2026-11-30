class DeckRecommendations
  COUNT = 12
  KNOWN_FROM = 60
  OBSCURE = "popularity-low"

  def initialize(entries, placed:, calls:)
    @entries = entries
    @placed = placed
    @calls = calls
  end

  def picks
    games = @placed.to_set(&:game)
    open = @entries.select { it.available? && !games.include?(it.game) }
    queues = asked_calls.map { queue(open, it) }
    picked = []
    round = 0
    while picked.size < COUNT && queues.any? { it.size > round }
      queues.each do |queue|
        break if picked.size >= COUNT

        pick = queue.find { !games.include?(it.game) } or next
        picked << pick
        games << pick.game
      end
      round += 1
    end
    picked
  end

  private
    def asked_calls
      gaps = @calls.select(&:gap?).map(&:key)
      (gaps - [ OBSCURE ]).presence || gaps.presence || @calls.map(&:key)
    end

    def queue(open, call)
      ranked = DeckEditor.ordered(open, call).select { DeckEditor.call_value(it, call) }
      well_known = ranked.select { (it.percentiles[:popularity] || 0) >= KNOWN_FROM }
      call == OBSCURE || well_known.empty? ? ranked : well_known
    end
end
