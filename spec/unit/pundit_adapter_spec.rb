# frozen_string_literal: true
require "rails_helper"

RSpec.describe ActiveAdmin::PunditAdapter do
  describe "full integration" do
    let(:application) { ActiveAdmin::Application.new }
    let(:namespace) { ActiveAdmin::Namespace.new(application, "Admin") }
    let(:resource) { namespace.register(Post) }
    let(:user) { User.new }
    let(:auth) { namespace.authorization_adapter.new(resource, user) }
    let(:default_policy_scope) do
      Class.new do
        attr_reader :user, :scope

        def initialize(user, scope)
          @user = user
          @scope = scope
        end

        def resolve
          scope
        end
      end
    end
    let(:default_policy_klass) do
      policy = Class.new(ApplicationPolicy) do
        def respond_to_missing?(method, include_private = false)
          method.to_s[0...3] == "foo" || super
        end

        def method_missing(method, *args, &block)
          method.to_s[4...7] == "yes" if method.to_s[0...3] == "foo"
        end
      end
      stub_const("DefaultPolicy", policy)
      stub_const("DefaultPolicy::Scope", default_policy_scope)
      policy
    end
    let(:default_policy_klass_name) { "DefaultPolicy" }

    before do
      default_policy_klass
      namespace.authorization_adapter = ActiveAdmin::PunditAdapter
    end

    it "should initialize the ability stored in the namespace configuration" do
      expect(auth.authorized?(:read, Post)).to eq true
      expect(auth.authorized?(:update, Post)).to eq false
    end

    it "should allow differentiating between new and create" do
      expect(auth.authorized?(:new, Post)).to eq true
      expect(auth.authorized?(ActiveAdmin::Auth::NEW, Post)).to eq true

      announcement_category = Category.new(name: "Announcements")
      announcement_post = Post.new(title: "Big announcement", category: announcement_category)
      expect(auth.authorized?(:create, announcement_post)).to eq false
      expect(auth.authorized?(ActiveAdmin::Auth::CREATE, announcement_post)).to eq false
    end

    it "should scope the collection" do
      stub_const("RSpec::Mocks::DoublePolicy", Class.new(ApplicationPolicy))
      scope = Class.new(Struct.new(:user, :scope)) do
        def resolve
          scope
        end
      end
      stub_const("RSpec::Mocks::DoublePolicy::Scope", scope)

      collection = double
      expect(auth.scope_collection(collection, :read)).to eq collection
    end

    it "works well with method_missing" do
      allow(auth).to receive(:retrieve_policy).and_return(default_policy_klass.new(double, double))
      expect(auth.authorized?(:foo_no)).to eq false
      expect(auth.authorized?(:foo_yes)).to eq true
      expect(auth.authorized?(:bar_yes)).to eq false
    end

    context "when Pundit namespace provided" do
      before do
        allow(ActiveAdmin.application).to receive(:pundit_policy_namespace).and_return :foobar
      end

      it "looks for a namespaced policy" do
        expect(Pundit).to receive(:policy).with(anything, [:foobar, Post]).and_return(default_policy_klass.new(double, double))
        auth.authorized?(:read, Post)
      end

      it "looks for a namespaced policy scope" do
        collection = double
        expect(Pundit).to receive(:policy_scope!).with(anything, [:foobar, collection]).and_return(default_policy_scope.new(double, double))
        auth.scope_collection(collection, :read)
      end

      it "uses the resource when no subject given" do
        expect(Pundit).to receive(:policy).with(anything, [:foobar, resource]).and_return(default_policy_scope.new(double, double))
        auth.authorized?(:index)
      end
    end

    it "uses the resource when no subject given" do
      expect(Pundit).to receive(:policy).with(anything, resource).and_return(default_policy_scope.new(double, double))
      auth.authorized?(:index)
    end

    context "when model name contains policy namespace name" do
      include_context "capture stderr"

      before do
        allow(ActiveAdmin.application).to receive(:pundit_policy_namespace).and_return :pub
        namespace.register(Publisher)
        ActiveAdmin.deprecator.behavior = :stderr
      end

      after do
        ActiveAdmin.deprecator.behavior = :raise
      end

      it "looks for a namespaced policy" do
        expect(Pundit).to receive(:policy).with(anything, [:pub, Publisher]).and_return(default_policy_klass.new(double, double))
        auth.authorized?(:read, Publisher)
      end

      it "fallbacks to the policy without namespace" do
        expect(Pundit).to receive(:policy).with(anything, [:pub, Publisher]).and_return(nil)
        expect(Pundit).to receive(:policy).with(anything, Publisher).and_return(default_policy_klass.new(double, double))

        auth.authorized?(:read, Publisher)

        expect($stderr.string).to include("ActiveAdmin was unable to find policy Pub::DefaultPolicy. DefaultPolicy will be used instead.")
      end
    end

    describe "with a decorated subject" do
      let(:decorated) { decorator_class.new(Post.new) }
      let(:namespaced_draper_decorator) do
        stub_const("Foobar::PostDecorator", Class.new(Draper::Decorator) { decorates :post })
      end
      let(:namespaced_poro_decorator) do
        decorator = Class.new do
          attr_reader :model
          delegate_missing_to :model

          def initialize(model)
            @model = model
          end

          def decorated?
            true
          end
        end
        stub_const("Foobar::PostPoroDecorator", decorator)
      end
      let(:top_level_draper_decorator) do
        stub_const("TopLevelPostDecorator", Class.new(Draper::Decorator) { decorates :post })
      end

      subject(:policy) { auth.retrieve_policy(decorated) }

      shared_examples "a policy for the decorated subject" do |policy_name|
        it "uses #{policy_name}" do
          expect(policy).to be_instance_of(policy_name.constantize)
        end

        it "passes the decorator to the policy as its record" do
          expect(policy.record).to equal(decorated)
        end
      end

      context "when no Pundit namespace is configured" do
        context "and the decorator class is in a module" do
          let(:decorator_class) { namespaced_draper_decorator }

          it_behaves_like "a policy for the decorated subject", "PostPolicy"
        end

        context "and the decorator class is top level" do
          let(:decorator_class) { top_level_draper_decorator }

          it_behaves_like "a policy for the decorated subject", "PostPolicy"
        end
      end

      context "when the Pundit namespace has a policy for the model" do
        let(:policy_class) do
          Class.new(ApplicationPolicy) do
            def show?
              true
            end
          end
        end

        before do
          allow(ActiveAdmin.application).to receive(:pundit_policy_namespace).and_return :foobar
          stub_const("Foobar::PostPolicy", policy_class)
        end

        context "and a Draper decorator class is in the policy namespace" do
          let(:decorator_class) { namespaced_draper_decorator }

          it_behaves_like "a policy for the decorated subject", "Foobar::PostPolicy"

          it "authorizes with the namespaced policy" do
            expect(auth.authorized?(:read, decorated)).to eq true
          end
        end

        context "and a PORO decorator class is in the policy namespace" do
          let(:decorator_class) { namespaced_poro_decorator }

          it_behaves_like "a policy for the decorated subject", "Foobar::PostPolicy"
        end

        # A decorator only needs to delegate to its record, without decorated?
        # or model, as shown in the decorators docs.
        context "and a namespaced decorator only delegates to its record" do
          let(:decorator_class) { stub_const("Foobar::PostPoroDecorator", Class.new(PostPoroDecorator)) }

          it_behaves_like "a policy for the decorated subject", "Foobar::PostPolicy"
        end

        context "and the decorator class is top level" do
          let(:decorator_class) { top_level_draper_decorator }

          it_behaves_like "a policy for the decorated subject", "Foobar::PostPolicy"
        end

        # Without a model name, Pundit finds the policy by the decorator's own
        # class, which is already in the namespace.
        context "and a decorator in the policy namespace has no model name" do
          let(:decorator_class) do
            decorator = Class.new do
              attr_reader :model

              def initialize(model)
                @model = model
              end

              def decorated?
                true
              end
            end
            stub_const("Foobar::PostDecorator", decorator)
          end

          before { stub_const("Foobar::PostDecoratorPolicy", Class.new(ApplicationPolicy)) }

          it_behaves_like "a policy for the decorated subject", "Foobar::PostDecoratorPolicy"
        end

        it "uses the namespaced policy for an undecorated record" do
          expect(auth.retrieve_policy(Post.new)).to be_instance_of(Foobar::PostPolicy)
        end

        context "and there is no top level policy for the model" do
          before { hide_const("PostPolicy") }

          context "and the decorator class is in the policy namespace" do
            let(:decorator_class) { namespaced_draper_decorator }

            it_behaves_like "a policy for the decorated subject", "Foobar::PostPolicy"
          end

          context "and the decorator class is top level" do
            let(:decorator_class) { top_level_draper_decorator }

            it_behaves_like "a policy for the decorated subject", "Foobar::PostPolicy"
          end
        end
      end

      context "when a top level decorator wraps a model in the policy namespace" do
        let(:model) { stub_const("Foobar::Thing", Class.new(Post)) }
        let(:decorator_class) do
          model
          stub_const("ThingDecorator", Class.new(Draper::Decorator) { decorates "Foobar::Thing" })
        end
        let(:decorated) { decorator_class.new(model.new) }

        before do
          allow(ActiveAdmin.application).to receive(:pundit_policy_namespace).and_return :foobar
          stub_const("Foobar::ThingPolicy", Class.new(ApplicationPolicy))
        end

        it_behaves_like "a policy for the decorated subject", "Foobar::ThingPolicy"

        it "uses the same policy as the undecorated record" do
          expect(auth.retrieve_policy(model.new)).to be_instance_of(Foobar::ThingPolicy)
        end
      end

      context "when the Pundit namespace has no policy for the model" do
        include_context "capture stderr"

        let(:decorator_class) { namespaced_draper_decorator }

        before do
          allow(ActiveAdmin.application).to receive(:pundit_policy_namespace).and_return :foobar
          ActiveAdmin.deprecator.behavior = :stderr
        end

        after do
          ActiveAdmin.deprecator.behavior = :raise
        end

        it_behaves_like "a policy for the decorated subject", "PostPolicy"

        it "warns that the top level policy is used" do
          policy

          expect($stderr.string).to include("ActiveAdmin was unable to find policy Foobar::PostPolicy. PostPolicy will be used instead.")
        end
      end
    end

    describe "with an explicit policy_class" do
      before do
        allow(ActiveAdmin.application).to receive(:pundit_policy_namespace).and_return :foobar
        stub_const("SharedPostPolicy", Class.new(ApplicationPolicy))
        stub_const("Foobar::SharedPostPolicy", Class.new(ApplicationPolicy))
      end

      context "on a model in the policy namespace" do
        let(:model) do
          klass = Class.new(Post) do
            def self.policy_class
              SharedPostPolicy
            end
          end
          stub_const("Foobar::Report", klass)
        end

        it "keeps the explicit policy" do
          expect(auth.retrieve_policy(model.new)).to be_instance_of(SharedPostPolicy)
        end

        it "keeps the explicit scope for a relation" do
          shared_scope = Class.new(ApplicationPolicy::Scope) do
            def resolve
              scope.where(title: "Visible")
            end
          end
          stub_const("SharedPostPolicy::Scope", shared_scope)
          visible = model.create!(title: "Visible")
          model.create!(title: "Hidden")

          expect(auth.scope_collection(model.all)).to contain_exactly(visible)
        end
      end

      context "on a model outside the policy namespace" do
        let(:model) do
          klass = Class.new(Post) do
            def self.policy_class
              SharedPostPolicy
            end
          end
          stub_const("TopPost", klass)
        end

        it "adds the namespace" do
          expect(auth.retrieve_policy(model.new)).to be_instance_of(Foobar::SharedPostPolicy)
        end

        it "uses the same policy for a record decorated in the namespace" do
          record = model.new
          decorator = Class.new(Draper::Decorator) do
            decorates "TopPost"
            delegate_all
          end
          stub_const("Foobar::TopPostDecorator", decorator)
          decorated = decorator.new(record)

          policy = auth.retrieve_policy(decorated)

          expect(policy).to be_instance_of(Foobar::SharedPostPolicy)
          expect(policy.record).to equal(decorated)
        end
      end
    end

    context "when a model in the policy namespace overrides its model name" do
      before do
        allow(ActiveAdmin.application).to receive(:pundit_policy_namespace).and_return :foobar
        stub_const("SharedPostPolicy", Class.new(ApplicationPolicy))
        stub_const("Foobar::SharedPostPolicy", Class.new(ApplicationPolicy))
      end

      let(:model) do
        named_post = Class.new(Post) do
          def self.model_name
            ActiveModel::Name.new(self, nil, "SharedPost")
          end
        end
        stub_const("Foobar::NamedPost", named_post)
      end

      it "uses the policy for the model name" do
        expect(auth.retrieve_policy(model.new)).to be_instance_of(SharedPostPolicy)
      end

      it "uses the same policy for a Draper decorator in the namespace" do
        record = model.new
        decorator = Class.new(Draper::Decorator) do
          decorates "Foobar::NamedPost"
          delegate_all
        end
        stub_const("Foobar::NamedPostDecorator", decorator)
        decorated = decorator.new(record)

        policy = auth.retrieve_policy(decorated)

        expect(policy).to be_instance_of(SharedPostPolicy)
        expect(policy.record).to equal(decorated)
      end

      it "uses the same policy for a plain Ruby decorator in the namespace" do
        decorator = stub_const("Foobar::NamedPostDecorator", Class.new(PostPoroDecorator))

        expect(auth.retrieve_policy(decorator.new(model.new))).to be_instance_of(SharedPostPolicy)
      end
    end

    context "when Pundit is unable to find policy scope" do
      let(:collection) { double("collection", to_sym: :collection) }
      subject(:scope) { auth.scope_collection(collection, :read) }

      before do
        allow(ActiveAdmin.application).to receive(:pundit_default_policy).and_return default_policy_klass_name
        allow(Pundit).to receive(:policy_scope!) { raise Pundit::NotDefinedError.new }
      end

      it("should return default policy's scope if defined") { is_expected.to eq(collection) }

      context "and default policy doesn't exist" do
        let(:default_policy_klass_name) { nil }

        it "raises the error" do
          expect { subject }.to raise_error Pundit::NotDefinedError
        end
      end
    end

    context "when Pundit is unable to find policy" do
      let(:record) { double }

      subject(:policy) { auth.retrieve_policy(record) }

      before do
        allow(ActiveAdmin.application).to receive(:pundit_default_policy).and_return default_policy_klass_name
        allow(Pundit).to receive(:policy) { nil }
      end

      it("should return default policy instance") { is_expected.to be_instance_of(default_policy_klass) }

      context "and default policy doesn't exist" do
        let(:default_policy_klass_name) { nil }

        it "raises the error" do
          expect { subject }.to raise_error Pundit::NotDefinedError
        end
      end
    end

    context "when retrieve_policy is given a page and namespace is :active_admin" do
      # Any page name works. "Dashboard" would share the test app's
      # Admin::DashboardController, since this namespace is also :admin.
      let(:page) { namespace.register_page "Reports" }

      subject(:policy) { auth.retrieve_policy(page) }

      before do
        allow(ActiveAdmin.application).to receive(:pundit_policy_namespace).and_return :active_admin
      end

      it("should return page policy instance") { is_expected.to be_instance_of(ActiveAdmin::PagePolicy) }
    end
  end
end
