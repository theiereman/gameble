module BackOffice
  class ReportsController < BaseController
    include Pagy::Method

    PAGE_SIZE = 50
    MAX_PAGE = 100_000

    rate_limit to: 30, within: 1.minute, only: :dismiss

    def index
      authorize [ :back_office, :reports ], :index?
      @pagy, subjects = pagy(:offset, Accounts::PendingReports.subjects, limit: PAGE_SIZE, page: params[:page].to_s.to_i.clamp(1, MAX_PAGE))
      @rows = Accounts::PendingReports.rows(subjects)
    end

    def dismiss
      authorize [ :back_office, :reports ], :dismiss?

      player = Accounts::PlayerByToken.call(params[:token])
      result = Accounts::DismissReports.new.call(staff: current_player, player:, subject_kind: params[:subject_kind].to_s.presence || "profile", subject_token: params[:subject_token].to_s.presence)
      if result.success?
        redirect_to back_office_reports_path, notice: t(".dismissed", name: helpers.public_profile_title(player)), status: :see_other
      else
        redirect_refused Accounts::DismissReports, result, back_office_reports_path
      end
    end
  end
end
