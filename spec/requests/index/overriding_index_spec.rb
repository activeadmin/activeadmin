# frozen_string_literal: true
require "rails_helper"
require "csv"

RSpec.describe "Overriding the index action", type: :request do
  before do
    Post.create!(title: "Apple")
    Post.create!(title: "Banana")
  end

  def register_post_controller(&block)
    register_resources do
      ActiveAdmin.register(Post) { controller(&block) }
    end
  end

  def html_titles
    response_html.all("td[data-column=title]").map(&:text)
  end

  def csv_titles
    expect(response.headers["Content-Type"]).to eq "text/csv; charset=utf-8"

    body = response.body.b.delete_prefix("\xEF\xBB\xBF".b).force_encoding(response.body.encoding)
    CSV.parse(body, headers: true).map { |row| row["Title"] }
  end

  # An index action that changes the params before rendering, then renders
  # with super or index!. Sorting by title shows that the change took effect.
  # Without it the posts would be newest first.
  {
    "super" => proc {
      params[:order] = "title_asc"
      super()
    },
    "index!" => proc {
      params[:order] = "title_asc"
      index!
    }
  }.each do |method_name, index_action|
    context "when the index action calls #{method_name}" do
      before { register_post_controller { define_method(:index, &index_action) } }

      it "renders HTML" do
        get admin_posts_path

        expect(response).to have_http_status(:ok)
        expect(html_titles).to eq %w[Apple Banana]
      end

      it "renders CSV" do
        get admin_posts_path(format: :csv)

        expect(response).to have_http_status(:ok)
        expect(csv_titles).to eq %w[Apple Banana]
      end
    end
  end

  context "when the index action calls index! with a block" do
    before do
      register_post_controller do
        def index
          index! do |format|
            format.html { render plain: "Rendered from the block" }
          end
        end
      end
    end

    it "renders HTML from the block" do
      get admin_posts_path

      expect(response.body).to eq "Rendered from the block"
    end

    it "renders CSV" do
      get admin_posts_path(format: :csv)

      expect(csv_titles).to contain_exactly("Apple", "Banana")
    end
  end

  # super registers ActiveAdmin's streamed CSV before the caller's formats,
  # so it takes precedence over any CSV format the caller declares.
  {
    "a CSV response" => proc {
      super() { |format| format.csv { render plain: "Custom CSV" } }
    },
    "the CSV format without a response" => proc {
      super() do |format|
        format.html
        format.csv
      end
    },
    "the CSV format with format.any" => proc {
      super() { |format| format.any(:html, :csv) }
    }
  }.each do |description, index_action|
    it "streams CSV when the index action passes #{description} to super" do
      register_post_controller { define_method(:index, &index_action) }

      get admin_posts_path(format: :csv)

      expect(csv_titles).to contain_exactly("Apple", "Banana")
    end
  end

  it "renders the CSV response supplied to index!" do
    register_post_controller do
      def index
        index! do |format|
          format.csv { render plain: "Custom CSV" }
        end
      end
    end

    get admin_posts_path(format: :csv)

    expect(response.body).to eq "Custom CSV"
  end

  {
    "super" => proc { super({}) },
    "index!" => proc { index!({}) }
  }.each do |method_name, index_action|
    context "when the index action calls #{method_name} with options" do
      before { register_post_controller { define_method(:index, &index_action) } }

      it "renders HTML" do
        get admin_posts_path

        expect(html_titles).to contain_exactly("Apple", "Banana")
      end

      it "renders CSV" do
        get admin_posts_path(format: :csv)

        expect(csv_titles).to contain_exactly("Apple", "Banana")
      end
    end
  end

  # CSV is only allowed for the index action, which is the only one whose
  # download formats are checked.
  it "doesn't render CSV for another action that calls index!" do
    register_resources do
      ActiveAdmin.register(Post) do
        collection_action(:all, method: :get) { index! }
      end
    end

    get "/admin/posts/all.csv"

    expect(response).to have_http_status(:not_acceptable)
  end

  it "keeps index! protected so it isn't an action" do
    register_resources { ActiveAdmin.register(Post) }

    expect(Admin::PostsController.protected_method_defined?(:index!)).to be true
    expect(Admin::PostsController.action_methods).not_to include("index!")
  end
end
