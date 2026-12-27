# frozen_string_literal: true
require "rails_helper"

RSpec.describe ActiveAdmin::Filters::ActiveFilter do
  let(:namespace) do
    ActiveAdmin::Namespace.new(ActiveAdmin::Application.new, :admin)
  end

  let(:resource) do
    namespace.register(Post)
  end

  let(:user) { User.create! first_name: "John", last_name: "Doe" }
  let(:category) { Category.create! name: "Category" }
  let(:post) { Post.create! title: "Hello World", category: category, author: user }

  let(:search) do
    Post.ransack(title_eq: post.title)
  end

  let(:condition) do
    search.conditions[0]
  end

  subject do
    ActiveAdmin::Filters::ActiveFilter.new(resource, condition)
  end

  it "should have valid values" do
    expect(subject.values).to eq([post.title])
  end

  describe "label" do
    context "by default" do
      it "should have valid label" do
        expect(subject.label).to eq("Title equals")
      end
    end

    context "with formtastic translations" do
      it "should pick up formtastic label" do
        with_translation %i[formtastic labels title], "Supertitle" do
          expect(subject.label).to eq("Supertitle equals")
        end
      end
    end
  end

  describe "values of an enum attribute" do
    let(:resource_klass) do
      stub_const(
        "EnumPost",
        Class.new(Post) do
          enum :position, { draft: 0, in_review: 1, published: 2 }
        end
      )
    end
    let(:resource) { namespace.register(resource_klass) }

    def values_for(query)
      described_class.new(resource, resource_klass.ransack(query).conditions.first).values
    end

    it "should be humanized keys, whether searched by database value or key" do
      expect(values_for(position_eq: "1")).to eq ["In review"]
      expect(values_for(position_not_eq: 1)).to eq ["In review"]
      expect(values_for(position_in: ["draft", "2"])).to eq ["Draft", "Published"]
    end

    it "should be unchanged when the enum does not define them" do
      expect(values_for(position_eq: "99")).to eq ["99"]
    end

    it "should be unchanged when the predicate does not compare for equality" do
      expect(values_for(position_gt: "1")).to eq ["1"]
      expect(values_for(position_null: "1")).to eq ["1"]
    end

    it "should be unchanged when the condition has multiple fields" do
      expect(values_for(position_or_title_eq: "1")).to eq ["1"]
      expect(values_for(title_or_position_eq: "1")).to eq ["1"]
    end

    it "should prefer labels from the filter's collection" do
      resource.add_filter(:position, as: :select, collection: { "Needs QA" => 1 })

      expect(values_for(position_eq: "1")).to eq ["Needs QA"]
      expect(values_for(position_eq: "2")).to eq ["Published"]
    end

    it "should be keys as given when the filter's collection is the enum mapping" do
      resource.add_filter(:position, as: :select, collection: resource_klass.positions)

      expect(values_for(position_eq: "1")).to eq ["in_review"]
    end

    it "should be unchanged when the filter's collection lists them without labels" do
      resource.add_filter(:position, as: :select, collection: resource_klass.positions.keys)

      expect(values_for(position_eq: "in_review")).to eq ["in_review"]
    end

    it "should ignore a collection proc without a view context" do
      resource.add_filter(:position, as: :select, collection: -> { raise "evaluated" })

      expect(values_for(position_eq: "1")).to eq ["In review"]
    end

    it "should not use an enum of the resource for an association's attribute" do
      expect(values_for(taggings_position_eq: "1")).to eq ["1"]
    end
  end

  it "should pick predicate name translation" do
    expect(subject.predicate_name).to eq(I18n.t("ransack.predicates.eq"))
  end

  context "search by belongs_to association" do
    let(:search) do
      Post.ransack(custom_category_id_eq: category.id)
    end

    it "should have valid values" do
      expect(subject.values[0]).to be_a(Category)
    end

    it "should have valid label" do
      expect(subject.label).to eq("Category equals")
    end

    it "should pick predicate name translation" do
      expect(subject.predicate_name).to eq(Ransack::Translate.predicate("eq"))
    end
  end

  context "search by polymorphic association" do
    let(:resource) do
      namespace.register(ActiveAdmin::Comment)
    end

    let(:search) do
      ActiveAdmin::Comment.ransack(resource_id_eq: post.id, resource_type_eq: post.class.to_s)
    end

    context "id filter" do
      let(:condition) do
        search.conditions[0]
      end
      it "should have valid values" do
        expect(subject.values[0]).to eq(post.id)
      end

      it "should have valid label" do
        expect(subject.label).to eq("Resource equals")
      end
    end

    context "type filter" do
      let(:condition) do
        search.conditions[1]
      end

      it "should have valid values" do
        expect(subject.values[0]).to eq(post.class.to_s)
      end

      it "should have valid label" do
        expect(subject.label).to eq("Resource type equals")
      end
    end
  end

  context "search by has many association" do
    let(:resource) do
      namespace.register(Category)
    end

    let(:search) do
      Category.ransack(posts_id_eq: post.id)
    end

    it "should have valid values" do
      expect(subject.values[0]).to be_a(Post)
    end

    it "should have valid label" do
      expect(subject.label).to eq("Post equals")
    end

    context "search by has many through association" do
      let(:resource) do
        namespace.register(User)
      end

      let(:search) do
        User.ransack(posts_category_id_eq: category.id)
      end

      it "should have valid values" do
        expect(subject.values[0]).to be_a(Category)
      end

      it "should have valid label" do
        expect(subject.label).to eq("Category equals")
      end
    end
  end

  context "search has no matching records" do
    let(:search) { Post.ransack(author_id_eq: "foo") }

    it "should not produce and error" do
      expect { subject.values }.not_to raise_error
    end

    it "should return an enumerable" do
      expect(subject.values).to respond_to(:map)
    end
  end

  context "a label is set on the filter" do
    it "should use the filter label as the label prefix" do
      label = "#{user.first_name}'s Post Title"
      resource.add_filter(:title, label: label)

      expect(subject.label).to eq("#{label} equals")
    end

    it "should use the filter label as the label prefix" do
      label = proc { "#{user.first_name}'s Post Title" }
      resource.add_filter(:title, label: label)

      expect(subject.label).to eq("#{label.call} equals")
    end

    context "when filter condition has a predicate" do
      let(:search) do
        Post.ransack(title_cont: "Hello")
      end

      it "should use the filter label as the label prefix" do
        label = "#{user.first_name}'s Post"
        resource.add_filter(:title_cont, label: label)
        expect(subject.label).to eq("#{label} contains")
      end
    end

    context "when filter condition has multiple fields" do
      let(:search) do
        Post.ransack(title_or_body_cont: "Hello World")
      end

      it "should use the filter label as the label prefix" do
        label = "#{user.first_name}'s Post"
        resource.add_filter(:title_or_body_cont, label: label)
        expect(subject.label).to eq("#{label} contains")
      end
    end

    it "preserves the predicate text inside the filter name" do
      resource.add_filter(:author_age_in_five_years, label: "Future age")
      condition = Post.ransack(author_age_in_five_years_in: [30]).conditions.first

      expect(described_class.new(resource, condition).label).to eq("Future age in")
    end
  end

  context "the association uses a different primary_key than the related class' primary_key" do
    let(:resource_klass) do
      Class.new(Post) do
        belongs_to :kategory, class_name: "Category", primary_key: :name, foreign_key: :title

        def self.name
          "SuperPost"
        end
      end
    end

    let(:resource) do
      namespace.register(resource_klass)
    end

    let(:user) { User.create! first_name: "John", last_name: "Doe" }
    let!(:category) { Category.create! name: "Category" }

    let(:post) { resource_klass.create! title: "Category", author: user }

    let(:search) do
      resource_klass.ransack(title_eq: post.title)
    end

    it "should use the association's primary key to find the associated record" do
      stub_const("::SuperPost", resource_klass)

      resource.add_filter(:kategory)

      expect(subject.values.first).to eq category
    end
  end

  context "when the resource has a custom primary key" do
    let(:resource_klass) do
      Class.new(Store) do
        self.primary_key = "name"
        belongs_to :user

        def self.name
          "SubStore"
        end
      end
    end

    let(:resource) do
      namespace.register(resource_klass)
    end

    let(:user) { User.create! first_name: "John", last_name: "Doe" }

    let(:search) do
      resource_klass.ransack(user_id_eq: user.id)
    end

    it "should use the association's primary key to find the associated record" do
      stub_const("::#{resource_klass.name}", resource_klass)

      expect(subject.values.first).to eq user
    end
  end
end
