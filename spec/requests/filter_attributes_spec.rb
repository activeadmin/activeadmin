# frozen_string_literal: true
require "rails_helper"

RSpec.describe "Filter attributes", type: :request do
  before do
    register_resources do
      ActiveAdmin.register User
    end
    User.create!(first_name: "John", last_name: "Doe", username: "johndoe", encrypted_password: "top-secret")
    get admin_users_path
  end

  it "default index page" do
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to match(/encrypted|top-secret/i)
    expect(response_html).to have_text("Age")
  end

  it "default new form" do
    get response_html.find_link("New User", exact: true)[:href]

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to match(/encrypted|top-secret/i)
    expect(response_html).to have_field("Age")
  end

  it "default edit form" do
    get response_html.find_link("Edit", exact: true)[:href]

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to match(/encrypted|top-secret/i)
    expect(response_html).to have_field("Age")
  end

  it "default show page" do
    get response_html.find_link("View", exact: true)[:href]

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to match(/encrypted|top-secret/i)
    expect(response_html).to have_text("Age")
  end

  it "default CSV export" do
    get response_html.find_link("CSV", exact: true)[:href]

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/csv")
    expect(response.body).not_to match(/encrypted|top-secret/i)
    expect(response.body).to include("Age")
  end

  # TODO: JSON isn't filtered. /admin/users.json includes encrypted_password.
  # it "default JSON" do
  #   get response_html.find_link("JSON", exact: true)[:href]

  #   expect(response).to have_http_status(:ok)
  #   expect(response.media_type).to eq("application/json")
  #   expect(response.parsed_body.first).to include("age")

  #   pending "JSON exports ignore filter_attributes"
  #   expect(response.body).not_to match(/encrypted|top-secret/i)
  # end

  # Rails has no XML serializer for models, so the export has no attributes at all.
  it "default XML" do
    get response_html.find_link("XML", exact: true)[:href]

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/xml")
    expect(response.body).not_to match(/encrypted|top-secret/i)
    expect(response.body).to include("<users type=\"array\">")
  end
end
