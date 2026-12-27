class ReferralCapsulesController < ApplicationController
  throttle_player to: 5, only: :create, path: -> { friends_path }, alert: "referral_capsules.create.throttled"

  def create
    authorize :referral_capsule, :create?

    result = Game::CollectReferralCapsules.new.call(player: current_player)
    alert = Game::CollectReferralCapsules.failure_message(result.failure) if result.failure?

    respond_to do |format|
      format.turbo_stream do
        @referral = Game::ReferralProgress.call(current_player)
        @bank = Game::BankSummary.call(current_player)
        @alert = alert
      end
      format.html { redirect_to friends_path, alert:, status: :see_other }
    end
  end
end
