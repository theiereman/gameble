require "test_helper"
require_relative "../../support/singleton_stub"
require_relative "../../support/push_device_registrations"
require_relative "../../../app/domains/accounts/test/support/presence_records"

class Accounts::PushDevicesDeliveryTest < ActiveSupport::TestCase
  include SingletonStub
  include PushDeviceRegistrations
  include PresenceRecords

  test "a token the push service rejects is forgotten" do
    device = register.value!
    rejecting = Object.new.tap { |service| service.define_singleton_method(:push) { |_notification| raise ActionPushNative::TokenError } }

    stub_singleton(ActionPushNative, :service_for, ->(*) { rejecting }) { device.push(ApplicationPushNotification.new(title: "Hi")) }

    assert_equal 0, push_device_count
  end
end
