require "erb"

module DeployConfig
  PREVIEW_ENV = { "PREVIEW_NUMBER" => "1", "PREVIEW_DOMAIN" => "preview.example.com" }.freeze

  def self.load(path)
    original = PREVIEW_ENV.keys.index_with { ENV[it] }
    ENV.update(PREVIEW_ENV)
    YAML.safe_load(ERB.new(File.read(path)).result, aliases: true)
  ensure
    ENV.update(original)
  end
end
