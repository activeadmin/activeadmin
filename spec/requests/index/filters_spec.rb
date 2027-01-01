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

  describe "current filter values" do
    before do
      stub_const(
        "EnumPost",
        Class.new(Post) do
          enum :position, { draft: 0, in_review: 1, published: 2 }
        end
      )
    end

    it "shows collection labels exactly as given" do
      register_resources do
        ActiveAdmin.register Post do
          filter :title, as: :select, collection: [["USA", "us", { class: "country" }], ["iPhone", "ip", { class: "device" }]]
        end
      end

      get admin_posts_path, params: { q: { title_in: ["us", "ip"] } }

      expect(response_html).to have_css("[data-filter='title_in'] strong", exact_text: "USA and iPhone")
    end

    it "shows the same text as the dropdown when the collection is an enum mapping" do
      register_resources do
        ActiveAdmin.register(EnumPost) { filter :position, as: :select, collection: EnumPost.positions }
      end

      get admin_enum_posts_path, params: { q: { position_eq: "1" } }

      expect(response_html).to have_select("Position", selected: "in_review")
      expect(response_html).to have_css("[data-filter='position_eq'] strong", exact_text: "in_review")
    end

    it "shows the same text as the dropdown when the collection is a list of enum keys" do
      register_resources do
        ActiveAdmin.register(EnumPost) { filter :position, as: :select, collection: EnumPost.positions.keys }
      end

      get admin_enum_posts_path, params: { q: { position_eq: "in_review" } }

      expect(response_html).to have_select("Position", selected: "in_review")
      expect(response_html).to have_css("[data-filter='position_eq'] strong", exact_text: "in_review")
    end

    it "shows the same text as the dropdown when the collection has custom labels for an enum" do
      register_resources do
        ActiveAdmin.register(EnumPost) { filter :position, as: :select, collection: [["Needs QA", 1], ["Live", 2]] }
      end

      get admin_enum_posts_path, params: { q: { position_eq: "1" } }

      expect(response_html).to have_select("Position", selected: "Needs QA")
      expect(response_html).to have_css("[data-filter='position_eq'] strong", exact_text: "Needs QA")
    end

    it "shows the record, not the collection label, for an association filter" do
      author = User.create!(first_name: "Jane", last_name: "Doe")
      register_resources do
        ActiveAdmin.register(Post) { filter :author_id, as: :select, collection: -> { [["Custom label", author.id]] } }
      end

      get admin_posts_path, params: { q: { author_id_eq: author.id } }

      expect(response_html).to have_select("Author", selected: "Custom label")
      expect(response_html).to have_css("[data-filter='author_id_eq'] strong", exact_text: "Jane Doe")
    end

    it "shows the labels of a filter that includes its predicate" do
      register_resources do
        ActiveAdmin.register Post do
          filter :published_date_present, as: :select, collection: { "Scheduled" => true, "Unscheduled" => false }
        end
      end

      get admin_posts_path, params: { q: { published_date_present: "true" } }

      expect(response_html).to have_css("[data-filter='published_date_present'] strong", exact_text: "Scheduled")
    end

    it "shows a submitted value that has no label as is" do
      register_resources do
        ActiveAdmin.register(Post) { filter :title, as: :select, collection: [["USA", "us"]] }
      end

      get admin_posts_path, params: { q: { title_eq: "foo_BAR" } }

      expect(response_html).to have_css("[data-filter='title_eq'] strong", exact_text: "foo_BAR")
    end

    it "evaluates a collection proc in the view, like the filter form" do
      register_resources do
        ActiveAdmin.register EnumPost do
          filter :position, as: :check_boxes, collection: -> { EnumPost.positions.map { |key, value| ["#{resource_class.name} #{key}", value] } }
        end
      end

      get admin_enum_posts_path, params: { q: { position_in: ["0", "2"] } }

      expect(response_html).to have_checked_field("EnumPost draft")
      expect(response_html).to have_css("[data-filter='position_in'] strong", exact_text: "EnumPost draft and EnumPost published")
    end

    [false, true].each do |current_filters_first|
      it "evaluates a collection proc once when the #{current_filters_first ? "current filters render" : "form renders"} first" do
        evaluated = []
        register_resources do
          ActiveAdmin.register Post do
            filter :title, as: :select, collection: -> { evaluated << :collection; [["USA", "us"]] }
            config.sidebar_sections.reverse! if current_filters_first
          end
        end

        get admin_posts_path, params: { q: { title_eq: "us", title_not_eq: "ca" } }

        expect(response_html).to have_select("Title", selected: "USA")
        expect(response_html).to have_css("[data-filter='title_eq'] strong", exact_text: "USA")
        expect(evaluated).to eq [:collection]
      end
    end

    it "does not evaluate the collection proc of a hidden filter" do
      register_resources do
        ActiveAdmin.register Post do
          filter :title, as: :select, if: proc { false }, collection: -> { raise "evaluated" }
          filter :body, as: :select, unless: proc { true }, collection: -> { raise "evaluated" }
        end
      end

      get admin_posts_path, params: { q: { title_eq: "Hello", body_eq: "World" } }

      expect(response_html).to have_css("[data-filter='title_eq'] strong", exact_text: "Hello")
      expect(response_html).to have_css("[data-filter='body_eq'] strong", exact_text: "World")
    end

    it "does not show the collection labels of a hidden filter" do
      register_resources do
        ActiveAdmin.register Post do
          filter :title, as: :select, if: proc { false }, collection: [["Internal title", "x"]]
          filter :body, as: :select, unless: proc { true }, collection: [["Internal body", "y"]]
        end
      end

      get admin_posts_path, params: { q: { title_eq: "x", body_eq: "y" } }

      expect(response_html).to have_css("[data-filter='title_eq'] strong", exact_text: "x")
      expect(response_html).to have_css("[data-filter='body_eq'] strong", exact_text: "y")
    end

    it "does not show the collection labels of a hidden filter that shares its collection proc with a visible one" do
      countries = -> { [["USA", "us"]] }
      register_resources do
        ActiveAdmin.register Post do
          filter :title, as: :select, collection: countries
          filter :body, as: :select, if: proc { false }, collection: countries
        end
      end

      get admin_posts_path, params: { q: { title_eq: "us", body_eq: "us" } }

      expect(response_html).to have_css("[data-filter='title_eq'] strong", exact_text: "USA")
      expect(response_html).to have_css("[data-filter='body_eq'] strong", exact_text: "us")
    end

    it "does not show the collection labels of a filter that only shares the attribute's name" do
      register_resources do
        ActiveAdmin.register Post do
          filter :position, as: :select, collection: { "Needs QA" => 1 }
          filter :title, as: :select, collection: [["USA", "us"]]
        end
      end

      get admin_posts_path, params: { q: { taggings_position_eq: "1", title_or_body_eq: "us" } }

      expect(response_html).to have_css("[data-filter='taggings_position_eq'] strong", exact_text: "1")
      expect(response_html).to have_css("[data-filter='title_or_body_eq'] strong", exact_text: "us")
    end

    it "shows the humanized enum key when the filter has no collection" do
      register_resources do
        ActiveAdmin.register(EnumPost) { filter :position }
      end

      get admin_enum_posts_path, params: { q: { position_eq: "1" } }

      expect(response_html).to have_css("[data-filter='position_eq'] strong", exact_text: "In review")
    end

    it "does not mistake a predicate's flag for an enum value" do
      register_resources do
        ActiveAdmin.register(EnumPost) { filter :position, as: :select, collection: EnumPost.positions }
      end

      get admin_enum_posts_path, params: { q: { position_not_null: "1" } }

      expect(response_html).to have_css("[data-filter='position_not_null'] strong", exact_text: "1")
    end
  end
end
