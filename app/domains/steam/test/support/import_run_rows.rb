# What the Steam import tables hold, arranged and read for the tests of the web layer.
module ImportRunRows
  def create_import_run!(**attributes) = Steam::ImportRun.create!(**attributes)
  def import_run_count = Steam::ImportRun.count
  def sole_import_run = Steam::ImportRun.sole

  def assert_import_step_enqueued(**expected, &) = assert_enqueued_with(job: Steam::ImportStepJob, **expected, &)

  def kept_appids(run) = Steam::App.kept_by(run).order(:appid).pluck(:appid)
  def app_exclusions(column) = Steam::App.where.not(column => nil).order(:appid).pluck(:appid, column).to_h
  def sole_ready_app(run) = Steam::App.ready_by(run).sole

  def insert_steam_tags!(rows) = Steam::Tag.insert_all(rows)
  def steam_tag_name(tagid) = Steam::Tag.find_by!(tagid:).name

  def broken_key_error = Steam::WebApi::BrokenKey.name
end
