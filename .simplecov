# frozen_string_literal: true

# TODO: remove the add_filter branch when 3-0-stable drops support for simplecov < 1 (Ruby 3.0/3.1 builds)
if SimpleCov.respond_to?(:skip)
  SimpleCov.skip %r{^/spec/}
  SimpleCov.skip "tmp/development_apps/"
  SimpleCov.skip "tmp/test_apps/"
else
  SimpleCov.add_filter %r{^/spec/}
  SimpleCov.add_filter "tmp/development_apps/"
  SimpleCov.add_filter "tmp/test_apps/"
end

if ENV["COVERAGE"] == "true"
  require "simplecov-cobertura"
  SimpleCov.formatter = SimpleCov::Formatter::CoberturaFormatter
end
