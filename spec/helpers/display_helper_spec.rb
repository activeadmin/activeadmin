# frozen_string_literal: true
require "rails_helper"

RSpec.describe ActiveAdmin::DisplayHelper, type: :helper do
  let(:active_admin_namespace) { helper.active_admin_application.namespaces[:admin] }
  let(:displayed_name) { helper.display_name(resource) }

  before do
    helper.class.send(:include, ActiveAdmin::LayoutHelper)
    helper.class.send(:include, ActiveAdmin::AutoLinkHelper)
    helper.class.send(:include, MethodOrProcHelper)
    allow(helper).to receive(:authorized?).and_return(true)
    allow(helper).to receive(:active_admin_namespace).and_return(active_admin_namespace)
    allow(helper).to receive(:url_options).and_return(locale: nil)

    register_resources do
      ActiveAdmin.register(User)
      ActiveAdmin.register(Post) { belongs_to :user, optional: true }
    end
  end

  describe "display name fallback constant" do
    let(:fallback_proc) { described_class::DISPLAY_NAME_FALLBACK }

    it "sets the proc to be inspectable" do
      expect(fallback_proc.inspect).to eq "DISPLAY_NAME_FALLBACK"
    end

    it "returns a primary key only if class has no model name" do
      resource_class = Class.new do
        def self.primary_key
          :id
        end

        def id
          123
        end
      end

      expect(helper.render_in_context(resource_class.new, fallback_proc)).to eq " #123"
    end
  end

  describe "#display_name" do
    let(:resource) { klass.new }

    ActiveAdmin::Application.new.display_name_methods.map(&:to_s).each do |m|
      context "when it is the identity" do
        let(:klass) do
          Class.new do
            define_method(m) { m }
          end
        end

        it "should return #{m}" do
          expect(displayed_name).to eq m
        end
      end

      context "when it includes js" do
        let(:klass) do
          Class.new do
            define_method(m) { "<script>alert(1)</script>" }
          end
        end

        it "should sanitize the result of #{m}" do
          expect(displayed_name).to eq "&lt;script&gt;alert(1)&lt;/script&gt;"
        end
      end
    end

    describe "memoization" do
      let(:klass) { Class.new }

      it "should memoize the result for the class" do
        expect(resource).to receive(:name).and_return "My Name"
        expect(displayed_name).to eq "My Name"

        expect(ActiveAdmin.application).to_not receive(:display_name_methods)
        expect(displayed_name).to eq "My Name"
      end

      it "should not call a method if it's an association" do
        allow(klass).to receive(:reflect_on_all_associations).and_return [ double(name: :login) ]
        allow(resource).to receive :login
        expect(resource).to_not receive :login
        allow(resource).to receive(:email).and_return "foo@bar.baz"

        expect(displayed_name).to eq "foo@bar.baz"
      end
    end

    context "when the passed object is `nil`" do
      let(:resource) { nil }

      it "should return `nil` when the passed object is `nil`" do
        expect(displayed_name).to eq nil
      end
    end

    context "when the passed object is `false`" do
      let(:resource) { false }

      it "should return 'false' when the passed object is `false`" do
        expect(displayed_name).to eq "false"
      end
    end

    describe "default implementation" do
      let(:klass) { Class.new }

      it "should default to `to_s`" do
        result = resource.to_s

        expect(displayed_name).to eq ERB::Util.html_escape(result)
      end
    end

    context "when no display name method is defined" do
      context "when no ID" do
        let(:resource) do
          Class.new do
            extend ActiveModel::Naming

            def self.name
              "ThisModel"
            end
          end.new
        end

        it "should show the model name" do
          expect(displayed_name).to eq "This model"
        end
      end

      context "when ID" do
        let(:resource) { Tagging.create! }

        it "should show the model name, plus the ID if in use" do
          expect(displayed_name).to eq "Tagging #1"
        end

        it "should translate the model name" do
          with_translation %i[activerecord models tagging one], "Different" do
            expect(displayed_name).to eq "Different #1"
          end
        end
      end
    end

    context "with a model that customizes its display name" do
      let(:resource) { CustomTagging.create! }

      before { stub_const("CustomTagging", model_class) }

      context "when `to_s` returns nil" do
        let(:model_class) do
          Class.new(Tagging) do
            def to_s
              nil
            end
          end
        end

        it "should show the model name and ID" do
          expect(displayed_name).to eq "Custom tagging ##{resource.id}"
        end
      end

      context "when `name` returns an object without its own `to_s`" do
        let(:model_class) do
          Class.new(Tagging) do
            def name
              Object.new
            end
          end
        end

        it "should show the model name and ID" do
          expect(displayed_name).to eq "Custom tagging ##{resource.id}"
        end
      end

      ["#<Tagging>", "#<Tagging:123>", "See #<Tagging:0x01>", "#<Tagging:0x01> copy"].each do |name|
        context "when `name` only resembles the default `to_s`, such as #{name.inspect}" do
          let(:model_class) do
            Class.new(Tagging) do
              define_method(:name) do
                name
              end
            end
          end

          it "should show the name" do
            expect(displayed_name).to eq ERB::Util.html_escape(name)
          end
        end
      end
    end

    context "with a Draper decorator" do
      let(:record) { Tagging.create! }
      let(:resource) { decorator_class.new(record) }
      let(:decorator_class) do
        Class.new(Draper::Decorator) do
          decorates :tagging
          delegate_all
        end
      end

      it "should show the model name and ID" do
        expect(displayed_name).to eq "Tagging ##{record.id}"
      end

      it "should translate the model name" do
        with_translation %i[activerecord models tagging one], "Different" do
          expect(displayed_name).to eq "Different ##{record.id}"
        end
      end

      context "when the model name has multiple words" do
        let(:record) { BlogTagging.create! }
        let(:decorator_class) do
          Class.new(Draper::Decorator) do
            decorates :blog_tagging
            delegate_all
          end
        end

        before { stub_const("BlogTagging", Class.new(Tagging)) }

        it "should show the same as the undecorated record" do
          expect(displayed_name).to eq "Blog tagging ##{record.id}"
          expect(displayed_name).to eq helper.display_name(record)
        end
      end

      context "when decorated more than once" do
        let(:resource) { outer_decorator_class.new(decorator_class.new(record)) }
        let(:outer_decorator_class) do
          Class.new(Draper::Decorator) do
            decorates :tagging
            delegate_all
          end
        end

        it "should show the model name and ID" do
          expect(displayed_name).to eq "Tagging ##{record.id}"
        end
      end

      context "when the model defines `title`" do
        let(:record) { Post.create!(title: title) }
        let(:decorator_class) { PostDecorator }

        context "with a value" do
          let(:title) { "Hello" }

          it "should show the title" do
            expect(displayed_name).to eq "Hello"
          end
        end

        context "with a blank value" do
          let(:title) { "" }

          it "should show the model name and ID" do
            expect(displayed_name).to eq "Post ##{record.id}"
          end
        end
      end

      context "when the model defines `to_s`" do
        let(:record) { model_class.create! }
        let(:model_class) do
          Class.new(Tagging) do
            def to_s
              "Custom"
            end
          end
        end

        it "should show the result of `to_s`" do
          expect(displayed_name).to eq "Custom"
        end

        context "when the decorator is also used for a model that doesn't" do
          let(:other_record) { Tagging.create! }

          it "should check each record" do
            names = [other_record, record, other_record].map do |object|
              helper.display_name(decorator_class.new(object))
            end

            expect(names).to eq ["Tagging ##{other_record.id}", "Custom", "Tagging ##{other_record.id}"]
          end
        end
      end

      context "when the decorator defines `to_s`" do
        before do
          decorator_class.class_eval do
            def to_s
              "Decorated"
            end
          end
        end

        it "should show the result of `to_s`" do
          expect(displayed_name).to eq "Decorated"
        end
      end

      context "when the decorator defines `display_name`" do
        before do
          decorator_class.class_eval do
            def display_name
              "Decorated"
            end
          end
        end

        it "should show the display name" do
          expect(displayed_name).to eq "Decorated"
        end
      end

      context "when the decorator defines `model_name` and `id`" do
        before do
          decorator_class.class_eval do
            def self.model_name
              ActiveModel::Name.new(self, nil, "Article")
            end

            def id
              "T-#{object.id}"
            end
          end
        end

        it "should show the model name and ID from the decorator" do
          expect(displayed_name).to eq "Article #T-#{record.id}"
        end

        context "with a blank display name" do
          before do
            decorator_class.class_eval do
              def display_name
                ""
              end
            end
          end

          it "should show the model name and ID from the decorator" do
            expect(displayed_name).to eq "Article #T-#{record.id}"
          end
        end
      end

      context "when the model name and ID aren't available" do
        let(:default_to_s) { ERB::Util.html_escape(record.to_s) }

        context "because the model class can't be inferred" do
          let(:decorator_class) do
            Class.new(Draper::Decorator) do
              delegate_all
            end
          end

          before { stub_const("AdminTaggingDecorator", decorator_class) }

          it "should show the result of `to_s`" do
            expect(displayed_name).to eq default_to_s
          end
        end

        context "because class methods are not delegated" do
          let(:decorator_class) do
            Class.new(Draper::Decorator) do
              decorates :tagging
            end
          end

          it "should show the result of `to_s`" do
            expect(displayed_name).to eq default_to_s
          end
        end

        context "because the model has a composite primary key" do
          let(:record) { CompositeTagging.create!(id: [1, 2]) }
          let(:model_class) do
            Class.new(Tagging) do
              self.primary_key = [:id, :position]
            end
          end
          let(:decorator_class) do
            Class.new(Draper::Decorator) do
              decorates :composite_tagging
              delegate_all
            end
          end

          before { stub_const("CompositeTagging", model_class) }

          it "should show the result of `to_s`" do
            expect(displayed_name).to eq default_to_s
          end
        end
      end
    end
  end

  describe "#format_attribute" do
    it "calls the provided block to format the value" do
      value = helper.format_attribute double(foo: 2), ->r { r.foo + 1 }

      expect(value).to eq "3"
    end

    it "finds values as methods" do
      value = helper.format_attribute double(name: "Joe"), :name

      expect(value).to eq "Joe"
    end

    it "finds values from hashes" do
      value = helper.format_attribute({ id: 100 }, :id)

      expect(value).to eq "100"
    end

    it "returns nil when the object has no way to look up the attribute" do
      expect(helper.format_attribute(Object.new, :title)).to be_nil
    end

    [1, 1.2, :a_symbol].each do |val|
      it "calls to_s to format the value of type #{val.class}" do
        value = helper.format_attribute double(foo: val), :foo

        expect(value).to eq val.to_s
      end
    end

    it "localizes dates" do
      date = Date.parse "2016/02/28"

      value = helper.format_attribute double(date: date), :date

      expect(value).to eq "February 28, 2016"
    end

    it "localizes times" do
      time = Time.parse "2016/02/28 9:34 PM"

      value = helper.format_attribute double(time: time), :time

      expect(value).to eq "February 28, 2016 21:34"
    end

    it "uses a display_name method for arbitrary objects" do
      object = double to_s: :wrong, display_name: :right

      value = helper.format_attribute double(object: object), :object

      expect(value).to eq "right"
    end

    it "auto-links ActiveRecord records by association with display name fallback" do
      post = Post.create! author: User.new(first_name: "", last_name: "")

      value = helper.format_attribute post, :author

      expect(value).to match(/<a href="\/admin\/users\/\d+">User \#\d+<\/a>/)
    end

    it "auto-links ActiveRecord records & uses a display_name method" do
      post = Post.create! author: User.new(first_name: "A", last_name: "B")

      value = helper.format_attribute post, :author

      expect(value).to match(/<a href="\/admin\/users\/\d+">A B<\/a>/)
    end

    it "calls status_tag for boolean values" do
      post = Post.new starred: true

      value = helper.format_attribute post, :starred

      expect(value.to_s).to eq "<span class=\"status-tag\" data-status=\"yes\">Yes</span>\n"
    end

    context "with non-database boolean attribute" do
      let(:model_class) do
        Class.new(Post) do
          attribute :a_virtual_attribute, :boolean
        end
      end

      it "calls status_tag even when attribute is nil" do
        post = model_class.new a_virtual_attribute: nil

        value = helper.format_attribute post, :a_virtual_attribute

        expect(value.to_s).to eq "<span class=\"status-tag\" data-status=\"unset\">Unknown</span>\n"
      end
    end

    it "calls status_tag for boolean non-database values" do
      post = Post.new
      post.define_singleton_method(:true_method) do
        true
      end
      post.define_singleton_method(:false_method) do
        false
      end
      true_value = helper.format_attribute post, :true_method
      expect(true_value.to_s).to eq "<span class=\"status-tag\" data-status=\"yes\">Yes</span>\n"
      false_value = helper.format_attribute post, :false_method
      expect(false_value.to_s).to eq "<span class=\"status-tag\" data-status=\"no\">No</span>\n"
    end

    it "renders ActiveRecord relations as a list" do
      tags = (1..3).map do |i|
        Tag.create!(name: "abc#{i}")
      end
      post = Post.create!(tags: tags)

      value = helper.format_attribute post, :tags

      expect(value.to_s).to eq "abc1, abc2, abc3"
    end

    it "renders arrays as a list" do
      items = (1..3).map { |i| "abc#{i}" }
      post = Post.create!
      allow(post).to receive(:items).and_return(items)

      value = helper.format_attribute post, :items

      expect(value.to_s).to eq "abc1, abc2, abc3"
    end
  end

  describe "#pretty_format" do
    let(:formatted_obj) { helper.pretty_format(obj) }

    shared_examples_for "an object convertible to string" do
      it "should call `to_s` on the given object" do
        expect(formatted_obj).to eq obj.to_s
      end
    end

    context "when given a string" do
      let(:obj) { "hello" }

      it_behaves_like "an object convertible to string"
    end

    context "when given an integer" do
      let(:obj) { 23 }

      it_behaves_like "an object convertible to string"
    end

    context "when given a float" do
      let(:obj) { 5.67 }

      it_behaves_like "an object convertible to string"
    end

    context "when given an exponential" do
      let(:obj) { 10**30 }

      it_behaves_like "an object convertible to string"
    end

    context "when given a symbol" do
      let(:obj) { :foo }

      it_behaves_like "an object convertible to string"
    end

    context "when given an arbre element" do
      let(:obj) { Arbre::Element.new.br }

      it_behaves_like "an object convertible to string"
    end

    shared_examples_for "a time-ish object" do
      it "formats it with the default long format" do
        expect(formatted_obj).to eq "February 28, 1985 20:15"
      end

      it "formats it with a customized long format" do
        with_translation %i[time formats long], "%B %d, %Y, %l:%M%P" do
          expect(formatted_obj).to eq "February 28, 1985,  8:15pm"
        end
      end

      context "with a custom localize format" do
        around do |example|
          previous_localize_format = ActiveAdmin.application.localize_format
          ActiveAdmin.application.localize_format = :short
          example.call
          ActiveAdmin.application.localize_format = previous_localize_format
        end

        it "formats it with the default custom format" do
          expect(formatted_obj).to eq "28 Feb 20:15"
        end

        it "formats it with i18n custom format" do
          with_translation %i[time formats short], "%-m %d %Y" do
            expect(formatted_obj).to eq "2 28 1985"
          end
        end
      end

      context "with non-English locale" do
        around do |example|
          I18n.with_locale(:es, &example)
        end

        it "formats it with the default long format" do
          expect(formatted_obj).to eq "28 de febrero de 1985 20:15"
        end

        it "formats it with a customized long format" do
          with_translation %i[time formats long], "El %d de %B de %Y a las %H horas y %M minutos" do
            expect(formatted_obj).to eq "El 28 de febrero de 1985 a las 20 horas y 15 minutos"
          end
        end
      end
    end

    context "when given a Time in utc" do
      let(:obj) { Time.utc(1985, "feb", 28, 20, 15, 1) }

      it_behaves_like "a time-ish object"
    end

    context "when given a DateTime" do
      let(:obj) { DateTime.new(1985, 2, 28, 20, 15, 1) }

      it_behaves_like "a time-ish object"
    end

    context "given an ActiveRecord object" do
      let(:obj) { Post.new }

      it "should delegate to auto_link" do
        expect(view).to receive(:auto_link).with(obj).and_return("model name")
        expect(formatted_obj).to eq "model name"
      end
    end

    context "given an arbitrary object" do
      let(:obj) { Class.new.new }

      it "should delegate to `display_name`" do
        expect(view).to receive(:display_name).with(obj) { "I'm not famous" }
        expect(formatted_obj).to eq "I'm not famous"
      end
    end
  end
end
