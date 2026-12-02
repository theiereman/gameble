class DuelStreamJob < ApplicationJob
  queue_as :duels

  def perform(duel_id)
    duel = Game::Duel.includes(:seats, :shots).find_by(id: duel_id)
    return unless duel&.shooting? && duel.started?

    humans = Accounts::PlayersById.call(duel.seats.filter_map(&:player_id)).reject(&:bot?).map(&:id)
    duel.seats.select { humans.include?(it.player_id) }.each do |seat|
      I18n.available_locales.each do |locale|
        I18n.with_locale(locale) do
          Turbo::StreamsChannel.broadcast_replace_to(*DuelStream.streamables(seat.stream_key, locale), target: "duel-board",
            partial: "duels/board", locals: { board: DuelBoard.new(duel, seat, locale:) })
        end
      end
    end
  end
end
