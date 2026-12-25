require "test_helper"
require "open3"

class DockerEntrypointTest < ActiveSupport::TestCase
  ENTRYPOINT = Rails.root.join("bin/docker-entrypoint").to_s

  def web_command = JSON.parse(Rails.root.join("Dockerfile").read[/^CMD (.+)$/, 1])

  def import_command(destination)
    YAML.safe_load(Rails.root.join("config/deploy.#{destination}.yml").read).dig("servers", "import", "cmd").split
  end

  def boot(command, rails_exit: 0)
    Dir.mktmpdir do |dir|
      log = File.join(dir, "boot.log")
      FileUtils.mkdir_p(File.join(dir, "bin"))
      { "rails" => "exit #{rails_exit}", "thrust" => "", "jobs" => "" }.each do |name, outcome|
        path = File.join(dir, "bin", name)
        File.write(path, "#!/bin/sh\necho \"#{name} $*\" >> \"#{log}\"\n#{outcome}\n")
        FileUtils.chmod(0o755, path)
      end
      _output, status = Open3.capture2e(ENTRYPOINT, *command, chdir: dir)
      [ status, File.exist?(log) ? File.readlines(log, chomp: true) : [] ]
    end
  end

  test "the web server boot prepares the database, then names the pioneers of the past weeks, grants achievements from history, records the missions already finished, gives the market its first settings, grades the members a first time and snapshots their standings, before the server starts" do
    status, steps = boot(web_command)

    assert status.success?
    assert_equal [ "rails db:prepare game:backfill_weekly_pioneers game:backfill_achievements game:record_finished_missions_first_run game:create_first_market_settings game:grade_members_first_run game:rebalance_services_once game:award_seats_first_run game:snapshot_standings_first_run", "thrust #{web_command.drop(1).join(" ")}" ], steps
  end

  test "a failed database preparation, backfill, missions recording, first settings, pioneers, first grading or first snapshot keeps the server from starting" do
    status, steps = boot(web_command, rails_exit: 1)

    assert_not status.success?
    assert_equal [ "rails db:prepare game:backfill_weekly_pioneers game:backfill_achievements game:record_finished_missions_first_run game:create_first_market_settings game:grade_members_first_run game:rebalance_services_once game:award_seats_first_run game:snapshot_standings_first_run" ], steps
  end

  test "the import worker starts without preparing the database or granting achievements" do
    %w[staging production].each do |destination|
      command = import_command(destination)
      status, steps = boot(command)

      assert status.success?, destination
      assert_equal [ "jobs #{command.drop(1).join(" ")}" ], steps, destination
    end
  end
end
