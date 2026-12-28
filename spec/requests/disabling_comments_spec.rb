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

  it "renders nothing for an explicit comments helper" do
    register_resources do
      ActiveAdmin.register Post do
        show { active_admin_comments_for(resource) }
      end
    end

    get admin_post_path(Post.create!(title: "Hello World"))

    expect(response).to have_http_status(:ok)
    expect(response_html).to have_no_css("#active-admin-comments-form")
  end

  it "renders nothing for an explicit comments helper when comments are registered under another name" do
    register_resources do
      ActiveAdmin.register ActiveAdmin::Comment, as: "Remark"
      ActiveAdmin.register Post do
        show { active_admin_comments_for(resource) }
      end
    end

    get admin_post_path(Post.create!(title: "Hello World"))

    expect(response).to have_http_status(:ok)
    expect(response_html).to have_no_css("#active-admin-comments-form")
  end

  it "keeps comments only for a namespace that enables them" do
    register_resources do
      set_namespace_setting(:public, :comments, true)
      ActiveAdmin.register Post
      ActiveAdmin.register Post, namespace: :public
    end

    get "/public/comments"

    expect(response).to have_http_status(:ok)

    get "/admin/comments"

    expect(response).to have_http_status(:not_found)
  end
end
