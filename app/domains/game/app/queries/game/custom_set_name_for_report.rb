module Game
  module CustomSetNameForReport
    Subject = Data.define(:player, :token, :text)

    def self.call(reporter, owner, token)
      custom_set = SharedCustomSets.find(owner, token) if reporter && ProfileAccess.visible?(reporter, owner, staff_sees_all: false)
      return Dry::Monads::Failure(:custom_set_not_found) unless custom_set

      Dry::Monads::Success(Subject.new(player: owner, token: custom_set.token, text: custom_set.name))
    end
  end
end
