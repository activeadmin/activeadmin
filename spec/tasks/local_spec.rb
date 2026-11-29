# frozen_string_literal: true
require "open3"

RSpec.describe "local task" do
  it "runs a Rails command against the seeded development app" do
    env = { "DATABASE_URL" => nil, "PRIMARY_DATABASE_URL" => nil }
    code = 'puts AdminUser.find_by!(email: "admin@example.com").email'
    output, status = Open3.capture2e(env, "bin/rake", "local", "runner", code)

    expect(status).to be_success, output
    expect(output.lines.map(&:chomp)).to include("admin@example.com")
  end
end
