module Game
  # The chess rating of the season duels: a new player moves fast for ten games, then settles.
  module SeasonElo
    FAST_K = 40
    SETTLED_K = 20
    FAST_GAMES = 10
    SPREAD = 400.0

    def self.expected(rating, other) = 1 / (1 + (10**((other - rating) / SPREAD)))

    def self.k(games) = games < FAST_GAMES ? FAST_K : SETTLED_K

    # The points `rating` gains (or loses) from a duel scored 1, 0.5 or 0 against `other`.
    def self.change(rating:, other:, score:, games:) = (k(games) * (score - expected(rating, other))).round
  end
end
