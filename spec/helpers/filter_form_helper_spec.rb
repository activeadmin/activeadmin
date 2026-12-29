# frozen_string_literal: true
require "rails_helper"

RSpec.describe ActiveAdmin::FormHelper, type: :helper do
  def render_filter(search, filters)
    allow(helper).to receive(:collection_path).and_return("/posts")
    allow(helper).to receive(:a_helper_method).and_return("A Helper Method")
    render_arbre_component({ filter_args: [search, filters] }, helper) do
      args = assigns[:filter_args]
      kwargs = args.pop if args.last.is_a?(Hash)
      text_node active_admin_filters_form_for(*args, **kwargs)
    end.to_s
  end

  def filter(name, options = {})
    Capybara.string(render_filter(scope, name => options))
  end

  let(:scope) { Post.ransack }

  before do
    helper.class.send(:include, MethodOrProcHelper)
  end

  describe "the form in general" do
    let(:body) { filter :title }

    it "should generate a form which submits via get" do
      expect(body).to have_css("form.filters-form[method=get]")
    end

    it "should generate a filter button" do
      expect(body).to have_button('Filter')
    end

    it "should only generate the form once" do
      expect(body).to have_css("form", count: 1)
    end

    it "should generate a clear filters link" do
      expect(body).to have_link("Clear Filters", class: "filters-form-clear")
    end

    describe "label as proc" do
      let(:body) { filter :title, label: proc { "Title from proc" } }

      it "should render proper label" do
        expect(body).to have_css("label", text: "Title from proc")
      end
    end

    describe "input html as proc" do
      let(:body) { filter :title, as: :select, input_html: proc { { 'data-ajax-url': "/" } } }

      it "should render proper label" do
        expect(body).to have_css('select[data-ajax-url="/"]')
      end
    end
  end

  describe "string attribute" do
    let(:body) { filter :title }

    it "should generate a select option for starts with" do
      expect(body).to have_css("option[value=title_start]", text: "Starts with")
    end

    it "should generate a select option for ends with" do
      expect(body).to have_css("option[value=title_end]", text: "Ends with")
    end

    it "should generate a select option for contains" do
      expect(body).to have_css("option[value=title_cont]", text: "Contains")
    end

    it "should generate a text field for input" do
      expect(body).to have_field("q[title_cont]")
    end

    it "should have a proper label" do
      expect(body).to have_css("label", text: "Title")
    end

    it "should translate the label for text field" do
      with_translation %i[activerecord attributes post title], "Name" do
        expect(body).to have_css("label", text: "Name")
      end
    end

    it "should select the option which is currently being filtered" do
      scope = Post.ransack title_start: "foo"
      body = Capybara.string(render_filter scope, title: {})
      expect(body).to have_css("option[value=title_start][selected=selected]", text: "Starts with")
    end

    context "with filters options" do
      let(:body) { filter :title, filters: [:cont, :start] }

      it "should generate provided options for filter select" do
        expect(body).to have_css("option[value=title_cont]", text: "Contains")
        expect(body).to have_css("option[value=title_start]", text: "Starts with")
      end

      it "should not generate a select option for ends with" do
        expect(body).to have_no_css("option[value=title_end]")
      end
    end

    context "with predicate" do
      %w[eq cont start end].each do |predicate|
        describe "'#{predicate}'" do
          let(:body) { filter :"title_#{predicate}" }

          it "shouldn't include a select field" do
            expect(body).to have_no_select
          end

          it "should build correctly" do
            expect(body).to have_field("q[title_#{predicate}]")
          end
        end
      end
    end

    context "with namespace-level string_input_filters" do
      let(:body) do
        admin = ActiveAdmin.application.namespace(:admin)
        admin.string_input_filters = [:eq, :cont]
        allow(helper).to receive(:active_admin_config)
          .and_return(double(string_input_filters: nil, namespace: admin))
        filter :title
      ensure
        admin.string_input_filters = nil
      end

      it "uses the namespace operators (subset and order) instead of the global default" do
        expect(body).to have_css("option[value=title_eq]", text: "Equals")
        expect(body).to have_css("option[value=title_cont]", text: "Contains")
        expect(body).to have_no_css("option[value=title_start]")
        expect(body).to have_no_css("option[value=title_end]")
        expect(helper).to have_received(:active_admin_config).at_least(:once)
      end
    end

    context "with resource-level string_input_filters" do
      let(:body) do
        allow(helper).to receive(:active_admin_config)
          .and_return(double(string_input_filters: [:eq, :cont], namespace: nil))
        filter :title
      end

      it "uses the resource operators (subset and order) instead of the global default" do
        expect(body).to have_css("option[value=title_eq]", text: "Equals")
        expect(body).to have_css("option[value=title_cont]", text: "Contains")
        expect(body).to have_no_css("option[value=title_start]")
        expect(body).to have_no_css("option[value=title_end]")
        expect(helper).to have_received(:active_admin_config).at_least(:once)
      end
    end

    context "when active_admin_config is nil" do
      let(:body) do
        allow(helper).to receive(:active_admin_config).and_return(nil)
        filter :title
      end

      it "falls back to the global default" do
        expect(body).to have_css("option[value=title_cont]", text: "Contains")
        expect(body).to have_css("option[value=title_eq]", text: "Equals")
        expect(body).to have_css("option[value=title_start]", text: "Starts with")
        expect(body).to have_css("option[value=title_end]", text: "Ends with")
        expect(helper).to have_received(:active_admin_config).at_least(:once)
      end
    end

    context "when active_admin_config is a Page (no string_input_filters accessor)" do
      let(:body) do
        admin = ActiveAdmin.application.namespace(:admin)
        page_config = ActiveAdmin::Page.new(admin, "Report", {})
        allow(helper).to receive(:active_admin_config).and_return(page_config)
        filter :title
      end

      it "falls back to the global default" do
        expect(body).to have_css("option[value=title_cont]", text: "Contains")
        expect(body).to have_css("option[value=title_eq]", text: "Equals")
        expect(body).to have_css("option[value=title_start]", text: "Starts with")
        expect(body).to have_css("option[value=title_end]", text: "Ends with")
        expect(helper).to have_received(:active_admin_config).at_least(:once)
      end
    end

    context "with both resource-level and namespace-level string_input_filters" do
      let(:body) do
        admin = ActiveAdmin.application.namespace(:admin)
        admin.string_input_filters = [:cont, :start, :end]
        allow(helper).to receive(:active_admin_config)
          .and_return(double(string_input_filters: [:eq, :cont], namespace: admin))
        filter :title
      ensure
        admin.string_input_filters = nil
      end

      it "lets the resource setting take priority over the namespace setting" do
        expect(body).to have_css("option[value=title_eq]", text: "Equals")
        expect(body).to have_css("option[value=title_cont]", text: "Contains")
        expect(body).to have_no_css("option[value=title_start]")
        expect(body).to have_no_css("option[value=title_end]")
        expect(helper).to have_received(:active_admin_config).at_least(:once)
      end
    end
  end

  describe "string attribute ended with ransack predicate" do
    let(:scope) { User.ransack }
    let(:body) { filter :reason_of_sign_in }

    it "should generate a select options" do
      expect(body).to have_css("option[value=reason_of_sign_in_start]")
      expect(body).to have_css("option[value=reason_of_sign_in_end]")
      expect(body).to have_css("option[value=reason_of_sign_in_cont]")
    end
  end

  describe "text attribute" do
    let(:body) { filter :body }

    it "should generate a search field for a text attribute" do
      expect(body).to have_field("q[body_cont]")
    end

    it "should have a proper label" do
      expect(body).to have_css("label", text: "Body")
    end
  end

  describe "string attribute, as a select" do
    let(:body) { filter :title, as: :select }

    context "when loading collection from DB" do
      it "should use pluck for efficiency" do
        expect { body }.to perform_database_query('SELECT DISTINCT "posts"."title" FROM "posts"')
      end

      it "should remove original ordering to prevent PostgreSQL error" do
        expect(scope.object.klass).to receive(:reorder).with("title asc") {
          m = double distinct: double(pluck: ["A Title"])
          expect(m.distinct).to receive(:pluck).with :title
          m
        }
        body
      end

      context "and a statement timeout error occurs" do
        let(:body) do
          exception = db_timeout_exception
          filter :title, as: :select, collection: proc { raise exception }
        end

        let(:db_timeout_exception) { ActiveRecord::QueryCanceled.new("ERROR: canceling statement due to statement timeout") }
        let(:expected_exception_message) { "ERROR: canceling statement due to statement timeout while querying the values for the ActiveAdmin :title filter" }

        it "should raise a database timeout error with a message indicating which filter was the cause" do
          expect { body }.to raise_error(ActiveRecord::QueryCanceled, expected_exception_message)
        end
      end
    end
  end

  describe "enum attribute, as check boxes" do
    let(:resource_klass) do
      stub_const(
        "EnumPost",
        Class.new(Post) do
          enum :position, { draft: 0, published: 1, archived: 2 }
        end
      )
    end

    let(:selected_values) { ["1"] }
    let(:scope) { resource_klass.ransack(position_in: selected_values) }
    let(:body) { filter :position, as: :check_boxes, collection: proc { EnumPost.positions } }

    it "preserves the selected checkbox from submitted string parameters" do
      expect(body).to have_checked_field("q[position_in][]", with: "1")
      expect(body).to have_unchecked_field("q[position_in][]", with: "0")
      expect(body).to have_unchecked_field("q[position_in][]", with: "2")
    end

    it "omits the hidden field for the checkbox collection" do
      expect(body).to have_no_css('input[type="hidden"][name="q[position_in][]"]', visible: :all)
    end

    it "reads the selected values only once when rendering the checkbox collection" do
      expect(scope).to receive(:position_in).once.and_call_original

      expect(body).to have_checked_field("q[position_in][]", with: "1")
    end

    it "preserves the filtered results when the rendered form is submitted again" do
      resource_klass.create!(position: :draft)
      published_post = resource_klass.create!(position: :published)
      resource_klass.create!(position: :archived)
      expect(scope.result).to contain_exactly(published_post)

      values = body.all('input[type="checkbox"][checked]').map { |checkbox| checkbox[:value] }
      resubmitted_scope = resource_klass.ransack(position_in: values)

      expect(resubmitted_scope.result).to contain_exactly(published_post)
    end

    context "with string-valued collection options" do
      let(:body) { filter :position, as: :check_boxes, collection: proc { EnumPost.positions.transform_values(&:to_s) } }

      it "preserves the selected checkbox" do
        expect(body).to have_checked_field("q[position_in][]", with: "1")
        expect(body).to have_unchecked_field("q[position_in][]", with: "0")
        expect(body).to have_unchecked_field("q[position_in][]", with: "2")
      end
    end

    context "with multiple selected values" do
      let(:selected_values) { ["0", "2"] }

      it "preserves every selected checkbox, including zero" do
        expect(body).to have_checked_field("q[position_in][]", with: "0")
        expect(body).to have_unchecked_field("q[position_in][]", with: "1")
        expect(body).to have_checked_field("q[position_in][]", with: "2")
      end
    end

    context "without selected values" do
      let(:selected_values) { [] }

      it "leaves every checkbox unchecked" do
        expect(scope).to receive(:position_in).once.and_call_original

        expect(body).to have_unchecked_field("q[position_in][]", with: "0")
        expect(body).to have_unchecked_field("q[position_in][]", with: "1")
        expect(body).to have_unchecked_field("q[position_in][]", with: "2")
      end
    end
  end

  describe "date attribute" do
    let(:body) { filter :published_date }

    it "should generate a date greater than" do
      expect(body).to have_field("q[published_date_gteq]", class: "datepicker")
    end

    it "should generate a date less than" do
      expect(body).to have_field("q[published_date_lteq]", class: "datepicker")
    end

    it "should generate two inputs with different ids" do
      ids = body.find_css("input.datepicker").to_a.map { |n| n[:id] }
      expect(ids).to contain_exactly("q_published_date_lteq", "q_published_date_gteq")
    end

    it "should generate one label without for attribute" do
      label = body.find_css("label")
      expect(label.length).to be(1)
      expect(label.attr("for")).to be_nil
    end

    context "with input_html" do
      let(:body) { filter :published_date, input_html: { 'autocomplete': "off" } }

      it "should generate provided input html for both ends of date range" do
        expect(body).to have_css("input.datepicker[name='q[published_date_gteq]'][autocomplete=off]")
        expect(body).to have_css("input.datepicker[name='q[published_date_lteq]'][autocomplete=off]")
      end
    end

    context "with input_html overriding the defaults" do
      let(:body) { filter :published_date, input_html: { 'class': "custom_class" } }

      it "should override the default attribute values for both ends of date range" do
        expect(body).to have_field("q[published_date_gteq]", class: "custom_class")
        expect(body).to have_field("q[published_date_lteq]", class: "custom_class")
      end
    end
  end

  describe "datetime attribute" do
    let(:body) { filter :created_at }

    it "should generate a date greater than" do
      expect(body).to have_field("q[created_at_gteq]", class: "datepicker")
    end

    it "should generate a date less than" do
      expect(body).to have_field("q[created_at_lteq]", class: "datepicker")
    end

    context "with input_html" do
      let(:body) { filter :created_at, input_html: { 'autocomplete': "off" } }

      it "should generate provided input html for both ends of date range" do
        expect(body).to have_css("input.datepicker[name='q[created_at_gteq]'][autocomplete=off]")
        expect(body).to have_css("input.datepicker[name='q[created_at_lteq]'][autocomplete=off]")
      end
    end

    context "with input_html overriding the defaults" do
      let(:body) { filter :created_at, input_html: { 'class': "custom_class" } }

      it "should override the default attribute values for both ends of date range" do
        expect(body).to have_field("q[created_at_gteq]", class: "custom_class")
        expect(body).to have_field("q[created_at_lteq]", class: "custom_class")
      end
    end
  end

  describe "integer attribute" do
    context "without options" do
      let(:body) { filter :id }

      it "should generate a select option for equal to" do
        expect(body).to have_css("option[value=id_eq]", text: "Equals")
      end

      it "should generate a select option for greater than" do
        expect(body).to have_css("option[value=id_gt]", text: "Greater than")
      end

      it "should generate a select option for less than" do
        expect(body).to have_css("option[value=id_lt]", text: "Less than")
      end

      it "should generate a text field for input" do
        expect(body).to have_field("q[id_eq]")
      end

      it "should select the option which is currently being filtered" do
        scope = Post.ransack id_gt: 1
        body = Capybara.string(render_filter scope, id: {})
        expect(body).to have_css("option[value=id_gt][selected=selected]", text: "Greater than")
      end
    end

    context "with filters options" do
      let(:body) { filter :id, filters: [:eq, :gt] }

      it "should generate provided options for filter select" do
        expect(body).to have_css("option[value=id_eq]", text: "Equals")
        expect(body).to have_css("option[value=id_gt]", text: "Greater than")
      end

      it "should not generate a select option for less than" do
        expect(body).to have_no_css("option[value=id_lt]")
      end
    end

    context "with string_input_filters set" do
      let(:body) do
        admin = ActiveAdmin.application.namespace(:admin)
        admin.string_input_filters = [:eq, :cont]
        filter :id
      ensure
        admin.string_input_filters = nil
      end

      it "keeps the numeric operators unaffected" do
        expect(body).to have_select(options: ["Equals", "Greater than", "Less than"])
      end
    end
  end

  describe "boolean attribute" do
    context "boolean datatypes" do
      let(:body) { filter :starred }

      it "should generate a select" do
        expect(body).to have_select("q[starred_eq]")
      end

      it "should set the default text to 'Any'" do
        expect(body).to have_css("option[value='']", text: "Any")
      end

      it "should create an option for true and false" do
        expect(body).to have_css("option[value=true]", text: "Yes")
        expect(body).to have_css("option[value=false]", text: "No")
      end

      it "offers only Yes and No when the blank option is disabled" do
        body = filter :starred, include_blank: false

        expect(body).to have_select("q[starred_eq]", options: %w[Yes No])
      end

      it "should translate the label for boolean field" do
        with_translation %i[activerecord attributes post starred], "Faved" do
          expect(body).to have_css("label", text: "Faved")
        end
      end
    end

    context "non-boolean data types" do
      let(:body) { filter :title_present, as: :boolean }

      it "should generate a select" do
        expect(body).to have_select("q[title_present]")
      end

      it "should set the default text to 'Any'" do
        expect(body).to have_css("option[value='']", text: "Any")
      end

      it "should create an option for true and false" do
        expect(body).to have_css("option[value=true]", text: "Yes")
        expect(body).to have_css("option[value=false]", text: "No")
      end
    end
  end

  describe "belongs_to" do
    before do
      @john = User.create first_name: "John", last_name: "Doe", username: "john_doe"
      @jane = User.create first_name: "Jane", last_name: "Doe", username: "jane_doe"
    end

    context "when given as the _id attribute name" do
      let(:body) { filter :author_id }

      it "should generate a numeric filter" do
        expect(body).to have_css("label", text: "Author") # really this should be Author ID :/)
        expect(body).to have_css("option[value=author_id_lt]")
        expect(body).to have_field("q[author_id_eq]", id: "q_author_id")
      end
    end

    context "when given as the name of the relationship" do
      let(:body) { filter :author }

      it "should generate a select" do
        expect(body).to have_select("q[author_id_eq]")
      end

      it "should set the default text to 'Any'" do
        expect(body).to have_css("option[value='']", text: "Any")
      end

      it "should create an option for each related object" do
        expect(body).to have_css("option[value='#{@john.id}']", text: "John Doe")
        expect(body).to have_css("option[value='#{@jane.id}']", text: "Jane Doe")
      end

      context "with a proc" do
        let :body do
          filter :title, as: :select, collection: proc { ["Title One", "Title Two"] }
        end

        it "should use call the proc as the collection" do
          expect(body).to have_css("option", text: "Title One")
          expect(body).to have_css("option", text: "Title Two")
        end

        it "should render the collection in the context of the view" do
          body = filter :title, as: :select, collection: proc { [a_helper_method] }
          expect(body).to have_css("option", text: "A Helper Method")
        end
      end
    end

    context "when given the name of relationship with a primary key other than id" do
      let(:resource_klass) do
        Class.new(Post) do
          belongs_to :kategory, class_name: "Category", primary_key: :name, foreign_key: :title

          def self.name
            "SuperPost"
          end
        end
      end

      let(:scope) do
        resource_klass.ransack
      end

      let(:body) { filter :kategory }

      it "should use the association primary key" do
        expect(body).to have_select("q[kategory_name_eq]")
      end
    end

    context "as check boxes" do
      let(:body) { filter :author, as: :check_boxes }

      it "should create a check box for each related object" do
        expect(body).to have_field("q[author_id_in][]", type: :checkbox, with: @jane.id)
        expect(body).to have_field("q[author_id_in][]", type: :checkbox, with: @jane.id)
      end

      context "with a selected association" do
        let(:scope) { Post.ransack(author_id_in: [@jane.id.to_s]) }

        it "preserves the selected checkbox" do
          expect(body).to have_checked_field("q[author_id_in][]", with: @jane.id.to_s)
          expect(body).to have_unchecked_field("q[author_id_in][]", with: @john.id.to_s)
        end
      end
    end

    context "when polymorphic relationship" do
      let(:scope) { ActiveAdmin::Comment.ransack }
      it "should raise an error if a collection isn't provided" do
        expect { filter :resource }.to raise_error \
          Formtastic::PolymorphicInputWithoutCollectionError
      end
    end

    context "when using a custom foreign key" do
      let(:scope) { Post.ransack }
      let(:body) { filter :category }
      it "should ignore that foreign key and let Ransack handle it" do
        expect(Post.reflect_on_association(:category).foreign_key.to_sym).to eq :custom_category_id
        expect(body).to have_select("q[category_id_eq]")
      end
    end
  end # belongs to

  describe "has_and_belongs_to_many" do
    # skip "add HABTM models so this can be tested"
  end

  describe "has_many :through" do
    let(:scope) { Category.ransack }

    let!(:john) { User.create first_name: "John", last_name: "Doe", username: "john_doe" }
    let!(:jane) { User.create first_name: "Jane", last_name: "Doe", username: "jane_doe" }

    context "when given as the name of the relationship" do
      let(:body) { filter :authors }

      it "should generate a select" do
        expect(body).to have_select("q[posts_author_id_eq]")
      end

      it "should set the default text to 'Any'" do
        expect(body).to have_css("option[value='']", text: "Any")
      end

      it "should create an option for each related object" do
        expect(body).to have_css("option[value='#{john.id}']", text: "John Doe")
        expect(body).to have_css("option[value='#{jane.id}']", text: "Jane Doe")
      end
    end

    context "as check boxes" do
      let(:body) { filter :authors, as: :check_boxes }

      it "should create a check box for each related object" do
        expect(body).to have_field("q[posts_author_id_in][]", type: "checkbox", with: john.id)
        expect(body).to have_field("q[posts_author_id_in][]", type: "checkbox", with: jane.id)
      end
    end
  end

  describe "conditional display" do
    [:if, :unless].each do |verb|
      should = verb == :if ? "should" : "shouldn't"
      context "with #{verb.inspect} proc" do
        it "#{should} be displayed if true" do
          body = filter :body, verb => proc { true }
          if verb == :if
            expect(body).to have_field("q[body_cont]")
          else
            expect(body).to have_no_field("q[body_cont]")
          end
        end

        it "#{should} be displayed if false" do
          body = filter :body, verb => proc { false }
          if verb == :if
            expect(body).to have_no_field("q[body_cont]")
          else
            expect(body).to have_field("q[body_cont]")
          end
        end

        it "should still be hidden on the second render" do
          filters = { body: { verb => proc { verb == :unless } } }
          2.times do
            body = Capybara.string(render_filter scope, filters)
            expect(body).to have_no_field("q[body_cont]")
          end
        end

        it "should successfully keep rendering other filters after one is hidden" do
          filters = { body: { verb => proc { verb == :unless } }, author: {} }
          body = Capybara.string(render_filter scope, filters)
          expect(body).to have_no_field("q[body_cont]")
          expect(body).to have_select("q[author_id_eq]")
        end
      end
    end
  end

  describe "custom search methods" do
    it "should use the default type of the ransacker" do
      body = filter :custom_searcher_numeric
      expect(body).to have_css("option[value=custom_searcher_numeric_eq]")
      expect(body).to have_css("option[value=custom_searcher_numeric_gt]")
      expect(body).to have_css("option[value=custom_searcher_numeric_lt]")
    end

    it "should work as select" do
      body = filter :custom_title_searcher, as: :select, collection: ["foo"]
      expect(body).to have_select("q[custom_title_searcher_eq]")
    end

    it "should work as string" do
      body = filter :custom_title_searcher, as: :string
      expect(body).to have_css("option[value=custom_title_searcher_cont]")
      expect(body).to have_css("option[value=custom_title_searcher_start]")
    end

    describe "custom date range search" do
      let(:gteq) { "2010-10-01" }
      let(:lteq) { "2010-10-02" }
      let(:scope) { Post.ransack custom_created_at_searcher_gteq: gteq, custom_created_at_searcher_lteq: lteq }
      let(:body) { filter :custom_created_at_searcher, as: :date_range }

      it "should work as date_range" do
        expect(body).to have_field("q[custom_created_at_searcher_gteq]", with: "2010-10-01")
        expect(body).to have_field("q[custom_created_at_searcher_lteq]", with: "2010-10-02")
      end

      context "filter value can't be casted to date" do
        let(:gteq) { "Ooops" }
        let(:lteq) { "Ooops" }

        it "should work display empty filter values" do
          expect(body).to have_field("q[custom_created_at_searcher_gteq]", with: "")
          expect(body).to have_field("q[custom_created_at_searcher_lteq]", with: "")
        end
      end
    end
  end

  describe "decimal attribute" do
    let(:body) { Capybara.string(render_filter(Store.ransack, revenue: {})) }

    it "should default to a numeric filter" do
      expect(body).to have_css("option[value=revenue_eq]")
      expect(body).to have_css("option[value=revenue_gt]")
      expect(body).to have_css("option[value=revenue_lt]")
      expect(body).to have_field("q[revenue_eq]")
    end
  end

  describe "numeric range attribute" do
    let(:scope) { Post.ransack position_gteq: 1, position_lteq: 10 }
    let(:body) { filter :position, as: :numeric_range }

    it "should generate two number fields" do
      expect(body).to have_field("q[position_gteq]", type: "number", with: "1")
      expect(body).to have_field("q[position_lteq]", type: "number", with: "10")
    end

    it "should generate two inputs with different ids" do
      ids = body.find_css("input[type=number]").to_a.map { |n| n[:id] }
      expect(ids).to contain_exactly("q_position_gteq", "q_position_lteq")
    end

    it "should label the lower bound" do
      expect(body).to have_css("label[for=q_position_gteq]", text: "Position")
    end

    it "should give both bounds an accessible name" do
      expect(body).to have_field("q[position_gteq]", with: "1")
      expect(body).to have_css("input[name='q[position_gteq]'][aria-label='Position From']")
      expect(body).to have_css("input[name='q[position_lteq]'][aria-label='Position To']")
    end

    it "should not double-escape a label in the accessible name" do
      body = Capybara.string(render_filter(scope, position: { as: :numeric_range, label: "Bob's profit & loss" }))
      expect(body).to have_css("label", text: "Bob's profit & loss")
      %w[From To].each do |bound|
        expect(body).to have_css(%([aria-label="Bob's profit & loss #{bound}"]))
      end
    end

    it "should keep the wrapper id derived from the attribute" do
      expect(body).to have_css("#q_position_input")
    end

    it "should keep the unfilled bound editable" do
      body = Capybara.string(render_filter(Post.ransack(position_gteq: 3), position: { as: :numeric_range }))
      expect(body).to have_field("q[position_gteq]", with: "3")
      expect(body).to have_field("q[position_lteq]", with: "")
    end

    it "should step by whole numbers on an integer column" do
      expect(body).to have_css("input[name='q[position_gteq]'][step='1']")
      expect(body).to have_css("input[name='q[position_lteq]'][step='1']")
    end

    it "should accept decimal values on a decimal column" do
      body = Capybara.string(render_filter(Store.ransack(revenue_gteq: 12.5), revenue: { as: :numeric_range }))
      expect(body).to have_field("q[revenue_gteq]", type: "number", with: "12.5")
      expect(body).to have_css("input[name='q[revenue_gteq]'][step='0.01']")
      expect(body).to have_css("input[name='q[revenue_lteq]'][step='0.01']")
    end

    it "should accept decimal values when the attribute has no column" do
      body = Capybara.string(render_filter(Post.ransack, custom_searcher_numeric: { as: :numeric_range }))
      expect(body).to have_css("input[name='q[custom_searcher_numeric_gteq]'][step=any]")
    end

    it "should pass min and max through to both fields" do
      body = Capybara.string(render_filter(scope, position: { as: :numeric_range, min: 0, max: 100 }))
      expect(body).to have_css("input[name='q[position_gteq]'][min='0'][max='100']")
      expect(body).to have_css("input[name='q[position_lteq]'][min='0'][max='100']")
    end

    context "with input_html" do
      let(:body) { filter :position, as: :numeric_range, input_html: { step: 5, id: "shared" } }

      it "should override the default step" do
        expect(body).to have_css("input[name='q[position_gteq]'][step='5']")
      end

      it "should not let a shared id collide across the two fields" do
        expect(body).to have_no_field(id: "shared")
        expect(body).to have_field(id: "q_position_gteq")
        expect(body).to have_field(id: "q_position_lteq")
      end
    end

    context "with predicates that are not a valid pair" do
      [[:gteq], :gteq, [:eq, :gt, :lt]].each do |invalid|
        it "should reject #{invalid.inspect}" do
          expect do
            render_filter(scope, position: { as: :numeric_range, filters: invalid })
          end.to raise_error(ArgumentError, /lower bound/)
        end
      end

      it "should reject a predicate Ransack does not know" do
        expect do
          render_filter(scope, position: { as: :numeric_range, filters: [:gte, :lte] })
        end.to raise_error(ArgumentError, /gte/)
      end

      it "should reject the same predicate twice" do
        expect do
          render_filter(scope, position: { as: :numeric_range, filters: [:gteq, :gteq] })
        end.to raise_error(ArgumentError)
      end

      it "should reject an upper bound given as the lower one" do
        expect do
          render_filter(scope, position: { as: :numeric_range, filters: [:lteq, :gteq] })
        end.to raise_error(ArgumentError)
      end
    end

    it "should not leak a named HTML entity into the accessible name" do
      body = Capybara.string(render_filter(scope, position: { as: :numeric_range, label: "Smith&rsquo;s score" }))
      expect(body).to have_css(%([aria-label="Smith\u2019s score From"]))
    end

    it "should let input_html override the placeholder and value" do
      body = Capybara.string(render_filter(scope, position: { as: :numeric_range, input_html: { placeholder: "Min" } }))
      expect(body).to have_field("q[position_gteq]", placeholder: "Min")
    end

    it "should step by the column scale on a decimal column" do
      body = Capybara.string(render_filter(Store.ransack, revenue: { as: :numeric_range }))
      expect(body).to have_css("input[name='q[revenue_gteq]'][step='0.01']")
    end

    context "with exclusive bounds" do
      let(:scope) { Post.ransack position_gt: 1, position_lt: 10 }
      let(:body) { filter :position, as: :numeric_range, filters: [:gt, :lt] }

      it "should use the given predicates" do
        expect(body).to have_field("q[position_gt]", type: "number", with: "1")
        expect(body).to have_field("q[position_lt]", type: "number", with: "10")
        expect(body).to have_no_field("q[position_gteq]")
        expect(body).to have_css("label[for=q_position_gt]")
        expect(body).to have_no_field("q[position_lteq]")
      end
    end
  end

  describe "does not support some filter inputs" do
    it "should fallback to use formtastic inputs" do
      body = filter :custom_title_searcher, as: :text
      expect(body).to have_css("textarea[name='q[custom_title_searcher]']")
    end
  end

  describe "blank option" do
    context "for a select filter" do
      it "should be there by default" do
        body = filter :author
        expect(body).to have_css("option", text: "Any")
      end

      it "should be able to be disabled" do
        body = filter :author, include_blank: false
        expect(body).to have_no_css("option", text: "Any")
      end
    end

    context "for a multi-select filter" do
      it "should not be there by default" do
        body = filter :author, multiple: true
        expect(body).to have_no_css("option", text: "Any")
      end

      it "should be able to be enabled" do
        body = filter :author, multiple: true, include_blank: true
        expect(body).to have_css("option", text: "Any")
      end
    end
  end

  describe "filters with a non-Ransack search object" do
    let(:scope) do
      search_class = stub_const(
        "NonActiveRecordFilterSearch",
        Data.define(:status_eq, :status_in)
      )
      search_class.new(status_eq: "inactive", status_in: ["inactive"])
    end

    it "renders checkboxes and preserves the selected values" do
      body = filter :status, as: :check_boxes, collection: %w[active inactive]

      expect(body).to have_checked_field("q[status_in][]", with: "inactive")
    end

    it "renders a select without an explicit predicate" do
      body = filter :status, as: :select, collection: %w[active inactive]

      expect(body).to have_select("q[status_eq]", selected: "inactive")
    end

    it "renders a multi-select without an explicit predicate" do
      body = filter :status, as: :select, multiple: true, collection: %w[active inactive]

      expect(body).to have_select("q[status_in][]", multiple: true, selected: ["inactive"])
    end

    it "renders a select with an explicit predicate" do
      body = filter :status_eq, as: :select, collection: %w[active inactive]

      expect(body).to have_select("q[status_eq]", selected: "inactive")
    end
  end
end
