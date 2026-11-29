# Kamal writes each secret into the container's env file through String#dump, leaving non-ASCII runs raw and unescaping only \" and \#.
module KamalEnv
  def self.fetch(name)
    ENV[name]&.scan(/[\x00-\x7F]+|[^\x00-\x7F]+/)&.map { it.ascii_only? ? %("#{it.gsub('"', '\"')}").undump : it }&.join
  end
end
