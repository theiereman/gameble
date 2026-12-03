module ShellHelper
  PIXEL_DIRECTORY = Rails.root.join("app/frontend/images/pixel").freeze
  PIXEL_NAME = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/

  PIXEL_CACHE = Concurrent::Map.new
  CHEVRON_SOURCE = Rails.root.join("app/frontend/images/lucide/chevron-right.svg").read.strip.freeze

  class UnknownPixelIcon < ArgumentError; end

  def pixel_icon(name, **attrs)
    trusted_svg = ShellHelper.pixel_source(name.to_s)
    attrs = attrs.merge(class: [ "pixel-icon", attrs[:class] ].compact.join(" "), aria: { hidden: true }, focusable: false)
    trusted_svg.sub("<svg ", "<svg #{tag.attributes(attrs)} ").html_safe
  end

  def chevron_icon(**attrs)
    attrs = attrs.merge(class: [ "chevron-icon", attrs[:class] ].compact.join(" "), aria: { hidden: true }, focusable: false)
    ShellHelper::CHEVRON_SOURCE.sub("<svg ", "<svg #{tag.attributes(attrs)} ").html_safe
  end

  def self.pixel_source(name)
    raise UnknownPixelIcon, "unknown pixel icon: #{name.inspect}" unless name.match?(PIXEL_NAME)

    cache = Rails.env.development? ? {} : PIXEL_CACHE
    cache.fetch(name) do
      path = PIXEL_DIRECTORY.join("#{name}.svg")
      raise UnknownPixelIcon, "unknown pixel icon: #{name.inspect}" unless path.file?

      cache[name] = path.read.strip.freeze
    end
  end

  def shell_version
    ShellHelper.app_version
  end

  def self.app_version(env = ENV)
    env["GAMEBLE_VERSION"].presence || env["KAMAL_VERSION"].to_s.sub(/_uncommitted_.*\z/, "")[0, 7].presence || "dev"
  end

  def back_office_page?
    controller_path.start_with?("back_office/")
  end

  SCREEN_LABELS = {
    "library#show" => :sets,
    "library#cards" => :collection,
    "library#sets" => :all_sets,
    "library#set" => :set,
    "custom_sets#show" => :set,
    "brotherhood_sets" => :set,
    "custom_sets" => :sets,
    "cards" => :card,
    "boosters" => :booster,
    "packs" => :booster,
    "trades" => :trades,
    "friends" => :friends,
    "friend_profiles" => :profile,
    "public_profiles#set" => :set,
    "public_profiles" => :profile,
    "settings" => :profile,
    "sign_ins" => :sign_in,
    "feeds" => :feed,
    "markets" => :market,
    "market/listings" => :listing,
    "market/my_bids" => :my_bids,
    "market/my_sales" => :my_sales,
    "market/orders" => :order,
    "market/my_orders" => :my_orders,
    "market/shops" => :shop,
    "market/archive_purchases" => :shop,
    "market/entrustments" => :entrust,
    "market/wanted_choices" => :entrust,
    "slot_purchases" => :slot,
    "market/sales" => :market,
    "achievements" => :achievements,
    "pages#legal" => :legal,
    "pages#how_it_works" => :how_it_works,
    "own_profiles" => :me,
    "market/exchanges" => :exchange,
    "decks" => :decks,
    "duels" => :duels
  }.freeze

  def shell_top_level_screen?
    return false if current_player.nil? || back_office_page? || content_for?(:phone_back) || content_for?(:no_back)

    %w[boosters trades markets duels].include?(controller_path) ||
      %w[pages#home own_profiles#show library#show library#cards library#sets].include?("#{controller_path}##{action_name}")
  end

  def shell_tabs
    return visitor_tabs unless current_player

    [
      [ :hub, "tab-hub", home_path, page_if((controller_path == "pages" && action_name == "home") || %w[feeds fortune_registers].include?(controller_path)) ],
      [ :booster, "tab-capsule", booster_path, page_if(%w[boosters packs].include?(controller_path)) ],
      [ :sets, "tab-sets", library_path, page_if(%w[library cards custom_sets grand_inventories pioneer_rankings brotherhood_sets].include?(controller_path)) ],
      [ :trades, "tab-trades", exchanges_path, exchanges_tab_current ],
      [ :duels, "tab-duels", duels_path, duels_tab_current ]
    ]
  end

  def visitor_tabs
    on_all_cards = (controller_path == "library" && action_name == "cards") || controller_path == "cards"
    [
      [ :landing, "tab-hub", home_path, page_if(controller_path == "pages" && action_name == "home") ],
      [ :all_cards, "tab-collection", library_cards_path, page_if(on_all_cards) ]
    ]
  end

  EXCHANGES_ROOTS = %w[markets market/my_bids market/my_sales].freeze

  def exchanges_tab_current
    if (controller_path == "trades" && action_name == "index") || EXCHANGES_ROOTS.include?(controller_path)
      "page"
    elsif %w[trades market/listings market/shops market/archive_purchases].include?(controller_path)
      "true"
    end
  end

  def duels_tab_current
    case controller_path
    when "duels" then "page"
    when "decks" then "true"
    end
  end

  def page_if(current) = ("page" if current)

  def shell_home_label
    current_player ? t("shell.top_bar.home") : t("shell.top_bar.landing")
  end

  def shell_back_label
    current_player ? t("shell.top_bar.back") : t("shell.top_bar.back_landing")
  end

  def native_top_bar?
    hotwire_native_app? && current_player.present? && !back_office_page? && app_bridge_components.include?("top-bar")
  end

  def app_bridge_components
    app_user_agent[/bridge-components: \[([^\]]*)\]/, 1].to_s.split
  end

  def native_top_bar_data
    return {} unless native_top_bar?

    { controller: "bridge--top-bar", action: "click->bridge--top-bar#navigate", "bridge--top-bar-url-value": top_bar_path }
  end

  def phone_back_link(label, path, every_width: false, leaving: false, **options)
    variant = leaving ? "button--danger" : "button--secondary"
    link_to path, class: class_names("button", variant, "button--small top-bar__phone-back", "top-bar__phone-back--every-width": every_width), **options do
      safe_join([ pixel_icon("arrow-left", class: "button__icon"), tag.span(label, class: "button__label") ])
    end
  end

  def sign_in_button(label, origin:, class:, aria_label: nil)
    link_to label, sign_in_path(origin:), class:, aria: { label: aria_label }.compact
  end

  def shell_screen_label
    key = screen_label_key
    t("shell.screens.#{key}") if key
  end

  def native_screen_label
    controller_path == "pages" && action_name == "home" ? t("shell.top_bar.back") : shell_screen_label
  end

  def shell_screen_labels
    key = screen_label_key
    I18n.available_locales.to_h { |locale| [ locale.to_s, t("shell.screens.#{key}", locale: locale) ] } if key
  end

  def screen_label_key
    back_office_page? ? :back_office : SCREEN_LABELS["#{controller_path}##{action_name}"] || SCREEN_LABELS[controller_path]
  end

  def shell_bank
    return @shell_bank if defined?(@shell_bank)

    @shell_bank = @bank || (current_player && Game::BankSummary.reserve(current_player))
  end

  def shell_trades_waiting
    return @shell_trades_waiting if defined?(@shell_trades_waiting)

    @shell_trades_waiting = current_player && Game::TradesWaiting.call(current_player)
  end

  def shell_invitations_waiting
    return @shell_invitations_waiting if defined?(@shell_invitations_waiting)

    @shell_invitations_waiting = current_player && Game::InvitationsWaiting.call(current_player)
  end

  def shell_duels_in_progress
    return @shell_duels_in_progress if defined?(@shell_duels_in_progress)

    @shell_duels_in_progress = Game::DuelInProgress.badge(current_player)
  end

  def shell_achievements_unclaimed
    return @shell_achievements_unclaimed if defined?(@shell_achievements_unclaimed)

    @shell_achievements_unclaimed = Game::UnclaimedAchievements.count(current_player)
  end

  def shell_friends_online
    @shell_friends_online ||= Game::FriendsPresence.online_count(current_player)
  end

  def shell_player_pending
    shell_invitations_waiting + shell_achievements_unclaimed
  end

  def shell_received_challenge
    @shell_received_challenge ||= DuelChallenge.received(current_player, locale: I18n.locale)
  end

  def player_stream_tag
    return if current_player.nil? || back_office_page?

    turbo_stream_from(*PlayerStream.streamables(current_player), channel: PlayerStreamChannel)
  end

  def shell_games_by_rarity
    @shell_games_by_rarity ||= Game::HeldGames.by_rarity(current_player)
  end

  def shell_rarity_legend
    @shell_rarity_legend ||= Game::RarityLegend.call(current_player)
  end

  def shell_next_pack_in(bank)
    return if bank.nil? || bank[:reserve_full] || bank[:next_available_at].nil?

    [ (bank[:next_available_at] - Time.current).ceil, 0 ].max
  end

  DAY_SECONDS = 24 * 60 * 60

  def daily_bonus_seconds(bank)
    (bank[:next_bonus_at] - Time.current).ceil.clamp(0, DAY_SECONDS)
  end

  def format_clock(seconds)
    format("%02d:%02d:%02d", seconds / 3600, seconds % 3600 / 60, seconds % 60)
  end

  def format_remaining(seconds)
    seconds = [ seconds.to_i, 0 ].max
    hours, rest = seconds.divmod(3600)
    minutes, seconds = rest.divmod(60)
    hours.positive? ? format("%d:%02d:%02d", hours, minutes, seconds) : format("%02d:%02d", minutes, seconds)
  end

  def bank_changed_json(bank)
    { available: bank[:available], special: bank[:special], reserveFull: bank[:reserve_full], nextAvailableAt: bank[:next_available_at]&.utc&.iso8601,
      serverTime: Time.current.utc.iso8601 }.to_json
  end
end
