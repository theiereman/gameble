module Game
  module Market
    module Handlers
      module ReleasePlayerMarket
        def self.call(event)
          player = Accounts::PlayerById.call(event.data.fetch(:player_id))
          Notice.where(player_id: player.id).delete_all
          AltSignal.where(account_id: player.id).or(AltSignal.where(other_account_id: player.id)).delete_all
          TiedAccount.where(low_account_id: player.id).or(TiedAccount.where(high_account_id: player.id)).delete_all
          TieReview.where(low_account_id: player.id).or(TieReview.where(high_account_id: player.id)).delete_all
          RefreshWanted.call(player)
          PendingWantedRefresh.where(player_id: player.id).delete_all
        end
      end
    end
  end
end
