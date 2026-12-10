# What tests outside Steam need to know of its card mapping, API errors and jobs.
module SteamReferences
  def steam_source_key(appid) = Steam::CardMapping.source_key(appid)
  def assert_broken_steam_key(&) = assert_raises(Steam::WebApi::BrokenKey, &)
  def stalled_imports_queue = Steam::RecoverStalledImportsJob.new.queue_name
end
