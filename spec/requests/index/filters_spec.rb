# frozen_string_literal: true
require "rails_helper"

RSpec.describe "Index filters", type: :request do
  it "removes a default filter through the resource DSL" do
    register_resources do
      ActiveAdmin.register(Post) { remove_filter :title }
    end

    get admin_posts_path

    expect(response_html).to have_css("#filters_sidebar_section")
    expect(response_html).to have_field("Body")
    expect(response_html).to have_no_field("Title")
  end

  it "keeps default filters when adding a custom filter" do
    register_resources do
      ActiveAdmin.register Post do
        preserve_default_filters!
        filter :title, label: "Post title"
      end
    end

    get admin_posts_path

    expect(response_html).to have_field("Post title")
    expect(response_html).to have_field("Body")
  end

  it "omits the filter sidebar when filters are disabled" do
    register_resources do
      ActiveAdmin.register(Post) { config.filters = false }
    end

    get admin_posts_path

    expect(response).to have_http_status(:ok)
    expect(response_html).to have_page_title("Posts")
    expect(response_html).to have_no_css("#filters_sidebar_section")
    expect(response_html).to have_no_text("Filters")
  end

  describe "current filter labels" do
    it "uses the exact multi-field filter before the field and dropdown filters" do
      register_resources do
        ActiveAdmin.register Post do
          filter :title_or_body_cont, as: :string, label: "Title or body"
          filter :title_or_body, as: :string, filters: [:eq], label: "Exact match"
          filter :title
        end
      end

      get admin_posts_path, params: { q: { title_or_body_cont: "Hello" } }

      expect(response_html).to have_css("[data-filter='title_or_body_cont']", text: "Title or body contains")
    end

    it "uses the multi-field label when the predicate comes from a dropdown" do
      register_resources do
        ActiveAdmin.register Post do
          filter :title_or_body, as: :string, filters: [:cont, :eq], label: "Title or body"
          filter :title
        end
      end

      get admin_posts_path, params: { q: { title_or_body_eq: "Hello" } }

      expect(response_html).to have_css("[data-filter='title_or_body_eq']", text: "Title or body equals")
    end

    it "uses the association label when both filters use the same column name" do
      register_resources do
        ActiveAdmin.register Category do
          filter :id, label: "Category ID"
          filter :posts_id, as: :numeric, label: "Post ID"
        end
      end

      get admin_categories_path, params: { q: { posts_id_eq: Post.create!.id } }

      expect(response_html).to have_css("[data-filter='posts_id_eq']", text: "Post ID equals")
    end

    it "keeps the custom label for a single field" do
      register_resources do
        ActiveAdmin.register(Post) { filter :title, label: "Post title" }
      end

      get admin_posts_path, params: { q: { title_cont: "Hello" } }

      expect(response_html).to have_css("[data-filter='title_cont']", text: "Post title contains")
    end
  end
end
