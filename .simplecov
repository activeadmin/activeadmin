# frozen_string_literal: true

require "simplecov-cobertura"

SimpleCov.configure do
  enable_coverage :branch
  skip "tmp/development_apps/"
  skip "tmp/test_apps/"
  skip "tasks/test_application.rb"
  formatter SimpleCov::Formatter::CoberturaFormatter
  finalize_merge false if SimpleCov::ParallelAdapters.current
end
