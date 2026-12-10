module Game
  module FortuneScale
    def self.limit = FortuneIndex::LIMIT

    def self.label(index) = FortuneIndex.label(index)

    def self.expectation(kind) = LuckOdds.of(kind)
  end
end
