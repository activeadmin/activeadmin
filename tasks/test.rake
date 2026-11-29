# frozen_string_literal: true
desc "Run the full suite using turbo_tests2"
task test: [:setup, :spec]

desc "Prepare the Rails app for the specs"
task setup: :"setup:create"

namespace :setup do
  desc "Rebuild the Rails app for the specs"
  task :force, [:rails_env, :template] do |_task, opts|
    require_relative "test_application"
    ActiveAdmin::TestApplication.new(opts).soft_generate(force: true)
  end

  desc "Prepare the Rails app for the specs"
  task :create, [:rails_env, :template] do |_task, opts|
    require_relative "test_application"
    ActiveAdmin::TestApplication.new(opts).soft_generate
  end
end

desc "Run all specs in parallel"
task :spec do
  sh("bundle", "exec", "turbo_tests2")
end

namespace :turbo_tests2 do
  task :setup do
    FileUtils.rm_rf("coverage") if ENV.fetch("COVERAGE", false)
  end

  task :cleanup do
    if ENV.fetch("COVERAGE", false)
      require "simplecov"
      # File discovery can load spec_helper in the TurboTests parent.
      SimpleCov.external_at_exit = true
      SimpleCov.collate(["coverage/.resultset.json"])
    end
  end
end
