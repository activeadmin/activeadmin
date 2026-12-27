# frozen_string_literal: true
require "rails_helper"

RSpec.describe "Disabling comments", type: :request do
  before do
    set_application_setting(:comments, false)
  end

  it "returns 404 for the comments page" do
    register_resources { ActiveAdmin.register Post }

    get "/admin/comments"

    expect(response).to have_http_status(:not_found)
  end

  it "keeps comments for a resource that enables them" do
    register_resources do
      ActiveAdmin.register(Post) { config.comments = true }
    end

    get admin_post_path(Post.create!(title: "Hello World"))

    expect(response).to have_http_status(:ok)
    expect(response_html).to have_css("form[action='/admin/comments']")

    get "/admin/comments"

    expect(response).to have_http_status(:ok)
  end
end
