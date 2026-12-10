module AvatarsHelper
  def player_avatar(player, class_name:)
    pixel_icon(portrait_of(player).icon, class: class_name)
  end

  def preload_avatars(players)
    missing = players.compact.reject { known_portraits.key?(it.id) }
    known_portraits.merge!(Game::ActiveAvatar.portraits(missing)) unless missing.empty?
  end

  private
    def portrait_of(player)
      return Game::ActiveAvatar::Portrait.new(avatar: Game::AvatarCatalog.default, animated: false) if player.nil?

      preload_avatars([ player ])
      known_portraits.fetch(player.id)
    end

    def known_portraits
      @known_portraits ||= {}
    end
end
