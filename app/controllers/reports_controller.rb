class ReportsController < ApplicationController
  throttle_player to: 10, only: %i[create squad message], path: -> { home_path }, alert: "reports.create.throttled"

  def create
    authorize :report, :create?

    reported = Accounts::PlayerByToken.call(params[:token])
    return render "public_profiles/unavailable", status: :not_found unless reportable?(reported)

    result = Accounts::ReportPlayer.new.call(reporter: current_player, reported:, reason: params[:reason])
    back = params[:from] == "friends" ? friends_path : brother_path(token: reported.token)
    if result.success?
      redirect_to back, notice: t(".sent"), status: :see_other
    else
      redirect_refused Accounts::ReportPlayer, result, back
    end
  end

  def squad
    authorize :report, :create?

    subject = Game::Squads::NameForReport.call(current_player, params[:token])
    return render "squads/unavailable", status: :not_found if subject.failure?

    named = subject.value!
    result = Accounts::ReportPlayer.new.call(reporter: current_player, reported: named.player, reason: "inappropriate_name",
      subject_kind: "squad_name", subject_token: named.token, subject_text: named.text)
    back = squad_path(token: named.token)
    if result.success?
      redirect_to back, notice: t("reports.create.squad_sent"), status: :see_other
    else
      redirect_refused Accounts::ReportPlayer, result, back
    end
  end

  def message
    authorize :report, :create?

    subject = Game::Conversations::MessageForReport.call(current_player, params[:token])
    raise ActiveRecord::RecordNotFound if subject.failure?

    written = subject.value!
    result = Accounts::ReportPlayer.new.call(reporter: current_player, reported: written.player, reason: params[:reason],
      subject_kind: "trade_message", subject_token: written.token, subject_text: written.text)
    back = trade_path(token: written.trade_token)
    if result.success?
      redirect_to back, notice: t("reports.create.message_sent", name: helpers.friend_name(written.player)), status: :see_other
    else
      redirect_refused Accounts::ReportPlayer, result, back
    end
  end

  private
    def reportable?(reported)
      Game::ProfileAccess.visible?(current_player, reported) || Game::Connections.connected?(current_player, reported)
    end
end
