module Steam
  class ReadOwnedCards < ApplicationOperation
    def call(steam_id:, api: WebApi.new)
      appids = api.get_owned_games(steamid: steam_id)
      step Failure(:library_private) if appids.nil?

      Catalog::PublishedCardIds.call(source_keys: appids.map { |appid| CardMapping.source_key(appid) })
    rescue WebApi::Unavailable
      step Failure(:steam_unavailable)
    end
  end
end
