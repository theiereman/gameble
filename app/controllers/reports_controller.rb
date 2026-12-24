class ReportsController < ApplicationController
  throttle_player to: 10, only: %i[create squad message custom_set], path: -> { home_path }, alert: "reports.create.throttled"

  def create
    authorize :report, :create?

    reported = Accounts::PlayerByToken.call(params[:token])
    return render "public_profiles/unavailable", status: :not_found unless reportable?(reported)

    result = Accounts::ReportPlayer.new.call(reporter: current_player, reported:, reason: params[:reason])
    answer_report(result, report_origin(reported), t(".sent"))
  end

  def squad
    authorize :report, :create?

    subject = Game::Squads::NameForReport.call(current_player, params[:token])
    return render "squads/unavailable", status: :not_found if subject.failure?

    named = subject.value!
    result = Accounts::ReportPlayer.new.call(reporter: current_player, reported: named.player, reason: "inappropriate_name",
      subject_kind: "squad_name", subject_token: named.token, subject_text: named.text)
    answer_report(result, squad_path(token: named.token), t("reports.create.squad_sent"))
  end

  def custom_set
    authorize :report, :create?

    owner = Accounts::PlayerByToken.call(params[:token])
    subject = Game::CustomSetNameForReport.call(current_player, owner, params[:set_token])
    raise ActiveRecord::RecordNotFound if subject.failure?

    named = subject.value!
    result = Accounts::ReportPlayer.new.call(reporter: current_player, reported: named.player, reason: "inappropriate_name",
      subject_kind: "custom_set_name", subject_token: named.token, subject_text: named.text)
    answer_report(result, brother_custom_set_path(params[:token], named.token), t("reports.create.custom_set_sent"))
  end

  def message
    authorize :report, :create?

    subject = Game::Conversations::MessageForReport.call(current_player, params[:token])
    raise ActiveRecord::RecordNotFound if subject.failure?

    written = subject.value!
    result = Accounts::ReportPlayer.new.call(reporter: current_player, reported: written.player, reason: params[:reason],
      subject_kind: "trade_message", subject_token: written.token, subject_text: written.text)
    answer_report(result, trade_path(token: written.trade_token), t("reports.create.message_sent", name: helpers.friend_name(written.player)))
  end

  private
    def answer_report(result, back, notice)
      if result.success?
        redirect_to back, notice:, status: :see_other
      else
        redirect_refused Accounts::ReportPlayer, result, back
      end
    end

    def report_origin(reported)
      case params[:from]
      when "friends" then friends_path
      when "squad" then squad_return_path
      else brother_path(token: reported.token)
      end
    end

    def squad_return_path
      squad = Game::SquadMembership.squad_of(current_player)
      squad ? squad_path(token: squad.token) : squads_path
    end

    def reportable?(reported)
      Game::ProfileAccess.visible?(current_player, reported) || Game::Connections.connected?(current_player, reported)
    end
end
