class ApplicationController < ActionController::Base
  include Pundit::Authorization
  include AppUserAgent
  include PushDeviceSession

  before_action :leave_session_unwritten, if: :prefetch?
  allow_browser versions: :modern, unless: :public_read?, block: :refuse_unsupported_browser

  around_action :read_only_unless_writing
  around_action :switch_locale
  before_action :set_sentry_user
  before_action :note_presence

  after_action :verify_authorized
  after_action :keep_out_of_search_engines, unless: -> { Rails.configuration.x.search_indexing }

  rescue_from Pundit::NotAuthorizedError, with: :refuse

  MOTION_COOKIE = :motion
  FORCED_MOTIONS = { "reduced" => true, "full" => false }.freeze

  PRESENCE_MARK = :seen_at

  CLOSED_ANNOUNCEMENT_COOKIE = :closed_announcement

  helper_method :current_player, :forced_motion, :motion_reduced?, :rarity_aura_hidden?, :running_release

  WRITES_PER_MINUTE = 60

  class_attribute :own_write_limit, default: false, instance_predicate: false

  def self.rate_limit(**options)
    self.own_write_limit = true unless self == ApplicationController
    super
  end

  rate_limit to: WRITES_PER_MINUTE, within: 1.minute, name: "writes", unless: -> { request.get? || request.head? || own_write_limit },
    by: -> { current_player&.id || request.remote_ip },
    with: -> {
      next render_throttled("rate_limit.writes_throttled") if request.format.json?

      redirect_back_or_to home_path, alert: t("rate_limit.writes_throttled"), status: :see_other
    }

  def self.throttle_player(to:, only:, path:, alert:, within: 1.minute)
    rate_limit to:, within:, only:,
      by: -> { current_player&.id || request.remote_ip },
      with: -> {
        next render_throttled(alert) if request.format.json?

        redirect_to instance_exec(&path), alert: t(alert), status: :see_other
      }
  end

  private
    def render_throttled(message_key)
      render json: { error: { code: "throttled", message: t(message_key) } }, status: :too_many_requests
    end

    def public_read?
      false
    end

    # Turbo prefetches a hovered link while the click before it may still be in flight; its session cookie, read before that request's flash was set, would overwrite it.
    def prefetch?
      request.headers["X-Sec-Purpose"] == "prefetch"
    end

    def leave_session_unwritten
      request.session_options[:skip] = true
    end

    def keep_out_of_search_engines
      response.headers["X-Robots-Tag"] = "noindex, nofollow"
    end

    def refuse_unsupported_browser
      render file: ErrorPage.unsupported_browser_file(request), layout: false, status: :not_acceptable
    end

    def read_only_unless_writing(&action)
      if request.get? || request.head?
        ApplicationRecord.connected_to(role: :reading, prevent_writes: true, &action)
      else
        yield
      end
    end

    def switch_locale(&action)
      locale = current_locale
      # Pagy keeps its locale per thread, so it is set on every request.
      Pagy::I18n.locale = locale
      I18n.with_locale(locale, &action)
    end

    def current_locale
      locale = requested_locale
      locale.is_a?(String) && I18n.available_locales.map(&:to_s).include?(locale) ? locale : I18n.default_locale
    end

    def requested_locale
      params[:locale]
    end

    def running_release
      return @running_release if defined?(@running_release)

      @running_release = Accounts::ReleaseVersion.parse(ShellHelper.app_version)
    end

    def current_player
      return @current_player if defined?(@current_player)

      player = Accounts::PlayerById.call(session[:player_id])
      if player&.banned? || player&.deleted?
        session.delete(:player_id)
        player = nil
      end
      @current_player = player
    end

    def motion_setting
      current_player ? current_player.reduced_motion : FORCED_MOTIONS[cookies[MOTION_COOKIE]]
    end

    def forced_motion
      FORCED_MOTIONS.key(motion_setting)
    end

    def motion_reduced?
      forced_motion == "reduced"
    end

    def rarity_aura_hidden?
      current_player.present? && !current_player.rarity_aura
    end

    def write_motion_cookie(setting)
      if setting.nil?
        cookies.delete(MOTION_COOKIE)
      else
        cookies[MOTION_COOKIE] = { value: FORCED_MOTIONS.key(setting), expires: 1.year.from_now, httponly: true, same_site: :lax }
      end
    end

    def write_closed_announcement_cookie(token)
      cookies[CLOSED_ANNOUNCEMENT_COOKIE] = { value: token, expires: 1.year.from_now, httponly: true, same_site: :lax }
    end

    def set_sentry_user
      Sentry.set_user(id: current_player.id) if Sentry.initialized? && current_player
    end

    def note_presence
      return unless current_player

      now = Time.current
      throttle = Accounts::NoteLastSeen::THROTTLE
      return if session[PRESENCE_MARK].to_i > (now - throttle).to_i
      return if current_player.last_seen_at && current_player.last_seen_at > now - throttle

      # Solid Queue writes on its own connection, so enqueueing is not a write under prevent_writes.
      Accounts::NoteLastSeen.later(current_player.id, now)
      session[PRESENCE_MARK] = now.to_i
    end

    def pundit_user
      current_player
    end

    def refuse
      # rescue_from runs outside the switch_locale around_action.
      I18n.with_locale(current_locale) { refuse_in_locale }
    end

    def refuse_in_locale
      if current_player.nil?
        message = t("authorization.sign_in_required")
        refuse_with(:unauthorized, "sign_in_required", message) { redirect_to home_path, status: :see_other }
      else
        message = t("authorization.forbidden")
        refuse_with(:forbidden, "forbidden", message) do
          render html: helpers.tag.p(message, class: "refusal"), layout: "application", status: :forbidden
        end
      end
    end

    def refuse_with(status, code, message, &html)
      respond_to do |format|
        format.html(&html)
        format.json { render json: { error: { code: code, message: message } }, status: status }
        format.any { head status }
      end
    end

    def redirect_refused(operation, result, to)
      redirect_to to, alert: operation.failure_message(result.failure), status: :see_other
    end

    def default_url_options
      { locale: I18n.locale }
    end
end
