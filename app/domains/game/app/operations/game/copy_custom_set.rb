module Game
  class CopyCustomSet < Operation
    include CustomSetSteps

    def call(player:, token:)
      player = step require_player(player)

      transaction do
        step lock_bank(player)
        original = step shown_to(player, token)
        step not_copied(player, original)
        card_ids = step games_in_range(still_published(original))
        step room_left(player)
        custom_set = CustomSet.create!(player_id: player.id, kind: CustomSet::CUSTOM, name: free_name(player, original.name), **credited(original))
        insert_games(custom_set, card_ids)
        step publish(CustomSetCopied.new(data: { player_id: player.id, custom_set_id: custom_set.id, author_id: custom_set.original_author_id }), stream_name: stream_name(player.id))
        custom_set
      end
    end

    private

    def shown_to(player, token)
      original = CustomSet.shared.where.not(player_id: player.id).find_by(token:) if token.is_a?(String)
      owner = original && Accounts::PlayerDirectory.call.find_by(id: original.player_id)
      ProfileAccess.visible?(player, owner, staff_sees_all: false) ? Success(original) : Failure(:custom_set_not_found)
    end

    def not_copied(player, original)
      CustomSetCopy.token(player, original.token) ? Failure(:already_copied) : Success()
    end

    def credited(original)
      return { original_token: original.original_token, original_author_id: original.original_author_id } if original.original_token

      { original_token: original.token, original_author_id: original.player_id }
    end

    def still_published(original)
      card_ids = CustomSetCardIds.call([ original.id ]).fetch(original.id, [])
      published = Catalog::PublishedCardIds.within(card_ids).to_set
      card_ids.select { published.include?(it) }
    end

    def free_name(player, name)
      candidate = name
      number = 1
      while name_free(player, candidate).failure?
        suffix = " (#{number += 1})"
        candidate = "#{name.first(CustomSetRules::NAME_LIMIT - suffix.length).rstrip}#{suffix}"
      end
      candidate
    end
  end
end
