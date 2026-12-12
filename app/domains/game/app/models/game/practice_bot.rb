module Game
  # The private player a human practises against: one per human, made the first time.
  module PracticeBot
    def self.player_for(human) = Accounts::CreateBot.new.call(owner_id: human.id).value!
  end
end
