# frozen_string_literal: true
require "rails_helper"

RSpec.describe "Action items", type: :request do
  let!(:post) { Post.create!(title: "Hello World") }

  it "hides an action item with an unless clause that returns true" do
    register_resources do
      ActiveAdmin.register Post do
        action_item :embiggen, only: :show, unless: proc { true } do
          link_to "Embiggen", "/"
        end
      end
    end

    get admin_post_path(post)

    expect(response_html).to have_css("[data-test-action-items] a", exact_text: "Edit Post")
    expect(response_html).to have_no_css("[data-test-action-items] a", text: "Embiggen")
  end

  it "shows an action item with an unless clause that returns false" do
    register_resources do
      ActiveAdmin.register Post do
        action_item :embiggen, only: :show, unless: proc { false } do
          link_to "Embiggen", "/"
        end
      end
    end

    get admin_post_path(post)

    expect(response_html).to have_css("[data-test-action-items] a", exact_text: "Embiggen")
  end
end
