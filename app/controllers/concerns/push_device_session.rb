module PushDeviceSession
  extend ActiveSupport::Concern

  DEVICE = :push_device
  CONFIRMED_AT = :push_device_confirmed_at
  CONFIRM_EVERY = 1.day

  included do
    helper_method :push_device_confirmation_due?
  end

  private
    def remember_push_device(token)
      session[DEVICE] = token
      session[CONFIRMED_AT] = Time.current.to_i
    end

    def forget_push_device
      token = session[DEVICE]
      Accounts::ForgetPushDevice.new.call(token:) if token
    end

    def push_device_confirmation_due?
      session[DEVICE].blank? || session[CONFIRMED_AT].to_i <= CONFIRM_EVERY.ago.to_i
    end
end
