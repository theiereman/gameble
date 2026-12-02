module Accounts
  class CreateBot < ApplicationOperation
    NAME = "Bot".freeze

    def call(owner_id:)
      Player.find_by(bot_of_id: owner_id) || Player.create!(bot_of_id: owner_id, persona_name: NAME, visibility: :private)
    rescue ActiveRecord::RecordNotUnique
      Player.find_by!(bot_of_id: owner_id)
    end
  end
end
