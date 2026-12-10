class PushDevicesController < ApplicationController
  def create
    authorize :push_device, :create?
    result = Accounts::RegisterPushDevice.new.call(player: current_player, platform: params[:platform], token: params[:token], locale: I18n.locale.to_s)
    return head :unprocessable_entity if result.failure?

    remember_push_device(result.value!.token)
    head :no_content
  end
end
