require "test_helper"
require "kamal"

class KamalEnvTest < ActiveSupport::TestCase
  test "reads a secret back exactly as it was before Kamal escaped it into the container's env file" do
    service_account = JSON.pretty_generate(private_key: "-----BEGIN PRIVATE KEY-----\nMIIE\n-----END PRIVATE KEY-----\n", note: %(a "quoted" \\ #{"#"}{x} thé))

    [ service_account, JSON.generate(JSON.parse(service_account)) ].each do |secret|
      with_env_file_value(secret) { assert_equal secret, KamalEnv.fetch("KAMAL_ENV_TEST") }
    end
  end

  test "reads nothing when the variable is unset" do
    assert_nil KamalEnv.fetch("KAMAL_ENV_TEST_UNSET")
  end

  private

  def with_env_file_value(secret)
    ENV["KAMAL_ENV_TEST"] = Kamal::EnvFile.new("KAMAL_ENV_TEST" => secret).to_s.chomp.delete_prefix("KAMAL_ENV_TEST=")
    yield
  ensure
    ENV.delete("KAMAL_ENV_TEST")
  end
end
