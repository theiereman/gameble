# The Claude API key the back office condenses and translates release notes and the roadmap with, and squad names
# are screened with. It comes from ANTHROPIC_API_KEY; outside production it falls back to the git-ignored config/anthropic_api.key.
# Accounts::ClaudeWriter, Accounts::NameScreener and Accounts::AnnouncementDrafter send it; the drafter's model is
# ANTHROPIC_ANNOUNCEMENT_MODEL and ANTHROPIC_ANNOUNCEMENT_DAILY_LIMIT caps the drafts it writes per UTC day (0 or off turns it off).
Rails.application.configure do
  key_file = Rails.root.join("config/anthropic_api.key")
  config.x.anthropic.api_key = ENV["ANTHROPIC_API_KEY"].presence ||
    (key_file.read.strip.presence if !Rails.env.production? && key_file.exist?)
  config.x.anthropic.announcement_model = ENV["ANTHROPIC_ANNOUNCEMENT_MODEL"].presence || "claude-haiku-5-5"
  config.x.anthropic.announcement_daily_limit = ENV["ANTHROPIC_ANNOUNCEMENT_DAILY_LIMIT"]
end
