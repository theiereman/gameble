module Game
  class ChooseCardBack < Operation
    def call(player:, back:, season: nil)
      player = step require_player(player)
      back = step known(back)

      transaction do
        step lock_bank(player)
        step unlocked(player, back)
        mark = step season_mark(player, back, season)
        store(player, back, mark)
        step publish(CardBackChosen.new(data: { player_id: player.id, back: back.key, season: mark }), stream_name: stream_name(player.id))
        back
      end
    end

    private

    def known(key)
      back = CardBackCatalog.find(key)
      back ? Success(back) : Failure(:unknown_back)
    end

    def unlocked(player, back)
      return Success() if CardBackCatalog.held_by_everyone?(back)

      CardBackUnlock.exists?(player_id: player.id, back: back.key) ? Success() : Failure(:back_locked)
    end

    def season_mark(player, back, requested)
      earned = CardBackSeasons.call(player).fetch(back.key, [])
      return Success(earned.size < 2 ? nil : earned.max) if requested.nil?

      season = Integer(requested.to_s, exception: false)
      return Failure(:unknown_season) unless earned.include?(season)

      Success(earned.size < 2 ? nil : season)
    end

    def store(player, back, mark)
      PlayerState.insert({ player_id: player.id }, unique_by: :player_id)
      PlayerState.where(player_id: player.id).update_all(active_card_back: back.key, active_card_back_season: mark, updated_at: Time.current)
    end
  end
end
