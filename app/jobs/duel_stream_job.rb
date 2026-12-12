class DuelStreamJob < ApplicationJob
  queue_as :duels

  def perform(duel_id, **)
    duel = Game::DuelForBoard.call(duel_id)
    return unless duel&.started? && duel.lanes?

    humans = Accounts::PlayersById.call(duel.seats.filter_map(&:player_id)).reject(&:bot?).map(&:id)
    duel.seats.select { humans.include?(it.player_id) }.each do |seat|
      I18n.available_locales.each do |locale|
        I18n.with_locale(locale) { broadcast(seat, LanesBoard.new(duel, seat, locale:)) }
      end
    end
  end

  private

  def broadcast(seat, board)
    Turbo::StreamsChannel.broadcast_replace_to(*DuelStream.streamables(seat.stream_key), target: "duel-board", partial: "duels/lanes/board", locals: { board: })
  end
end
