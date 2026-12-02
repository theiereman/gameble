module AnnouncementsHelper
  BANNER_ID = "announcement-banner"
  LINK_PATTERN = %r{https?://[^\s<>"]+[^\s<>".,;:!?)\]]}

  def announcement_banner
    return @announcement_banner if defined?(@announcement_banner)

    @announcement_banner = unless back_office_page?
      Accounts::AnnouncementBanner.for(player: current_player, closed_token: cookies[ApplicationController::CLOSED_ANNOUNCEMENT_COOKIE])
    end
  end

  def linked_announcement_message(message)
    parts = message.split(/(#{LINK_PATTERN})/o)
    safe_join(parts.map.with_index { |part, index| index.odd? ? external_link_to(part, part, class: "announcement__link") : part })
  end
end
