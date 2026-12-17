# The decks a duel is played with under the rules in force: season decks, else the lanes decks.
module DuelDecks
  def self.for(player, locale:) = Game::SeasonDuels.in_force? ? ArenaDeckList.new(player) : DeckList.new(player, locale:)
end
