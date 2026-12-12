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

        it "passes the subject to Pundit without undecorating it" do
          decorated = namespaced_draper_decorator.new(Post.new)

          expect(ActiveAdmin::ResourceController::Decorators).not_to receive(:undecorate)
          expect(Pundit).to receive(:policy).with(anything, decorated).and_call_original

          auth.retrieve_policy(decorated)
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

        context "and a namespaced decorator delegates model_name to its record" do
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

    # Pundit uses an explicit policy_class before the model name. Deprecations
    # raise in specs, so these also show the policy isn't found by falling
    # back from a namespace added twice, such as Foobar::Foobar::AliasedPostPolicy.
    describe "with an explicit policy_class" do
      before do
        allow(ActiveAdmin.application).to receive(:pundit_policy_namespace).and_return :foobar
        stub_const("Foobar::AliasedPostPolicy", Class.new(ApplicationPolicy))
      end

      it "uses a namespaced policy_class of a model in the namespace" do
        model = Class.new(Post) do
          def self.model_name
            ActiveModel::Name.new(self, nil, "NamedPost")
          end

          def self.policy_class
            Foobar::AliasedPostPolicy
          end
        end
        stub_const("Foobar::NamedPost", model)

        expect(auth.retrieve_policy(model.new)).to be_instance_of(Foobar::AliasedPostPolicy)
      end

      it "uses a namespaced policy_class set on the record" do
        model = Class.new(Post) do
          def policy_class
            Foobar::AliasedPostPolicy
          end
        end
        stub_const("AliasedPost", model)

        expect(auth.retrieve_policy(model.new)).to be_instance_of(Foobar::AliasedPostPolicy)
      end

      it "uses a namespaced policy_class for a record decorated in the namespace" do
        model = Class.new(Post) do
          def self.policy_class
            Foobar::AliasedPostPolicy
          end
        end
        stub_const("AliasedPost", model)
        decorator = Class.new(Draper::Decorator) do
          decorates "AliasedPost"
          delegate_all
        end
        stub_const("Foobar::AliasedPostDecorator", decorator)
        decorated = decorator.new(model.new)

        policy = auth.retrieve_policy(decorated)

        expect(policy).to be_instance_of(Foobar::AliasedPostPolicy)
        expect(policy.record).to equal(decorated)
      end

      it "adds the namespace to a top level policy_class" do
        stub_const("AliasedPostPolicy", Class.new(ApplicationPolicy))
        model = Class.new(Post) do
          def self.policy_class
            AliasedPostPolicy
          end
        end
        stub_const("AliasedPost", model)

        expect(auth.retrieve_policy(model.new)).to be_instance_of(Foobar::AliasedPostPolicy)
      end

      it "scopes the collection of a model with a namespaced policy_class" do
        scope = Class.new(Struct.new(:user, :scope)) do
          def resolve
            scope
          end
        end
        stub_const("Foobar::AliasedPostPolicy::Scope", scope)
        model = Class.new(Post) do
          def self.policy_class
            Foobar::AliasedPostPolicy
          end
        end
        stub_const("AliasedPost", model)
        collection = model.all

        expect(auth.scope_collection(collection, :read)).to equal(collection)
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
