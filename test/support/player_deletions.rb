module PlayerDeletions
  extend ActiveSupport::Concern

  included do
    setup do
      @player = accounts_players(:player)
      @other = accounts_players(:moderator)
    end
  end

  def delete(player = @player) = Accounts::DeletePlayer.new.call(player:)
end
