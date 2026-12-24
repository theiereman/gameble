module Game
  module CustomSetNames
    def self.call(tokens)
      tokens.empty? ? {} : CustomSet.custom.where(token: tokens).pluck(:token, :name).to_h
    end
  end
end
