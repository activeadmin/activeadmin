# frozen_string_literal: true
require "rails_helper"
require "support/action_policy_policies"

# The access denied round trip through a browser (with the Referer it
# sends) is in spec/system/authorization_spec.rb.
RSpec.describe "Authorization", type: :request do
  let!(:post_record) { Post.create!(title: "Hello World") }
  let(:denied_message) { I18n.t("active_admin.access_denied.message") }

  before do
    enable_authentication
    login_as_admin
  end

  # The flash markup has no class or data attribute to select it by, so
  # this checks the flash itself and then that the page shows its message.
  def expect_access_denied
    expect(response).to redirect_to(admin_posts_path)
    expect(flash[:error]).to eq denied_message

    follow_redirect!

    expect(response_html).to have_text(denied_message)
  end

  AuthorizationAdapterHelpers::ADAPTERS.each do |adapter|
    context "with the #{adapter} adapter" do
      before { use_authorization_adapter(adapter) }

      it "denies a resource action and sends the user back" do
        get edit_admin_post_path(post_record), headers: { "HTTP_REFERER" => admin_posts_path }

        expect_access_denied
      end

      it "hides action items for denied actions" do
        get admin_post_path(post_record)

        expect(response_html).to have_page_title("Hello World")
        expect(response_html).to have_no_css("[data-test-action-items] a", text: "Edit")
      end

      it "denies a page" do
        get admin_no_access_path, headers: { "HTTP_REFERER" => admin_posts_path }

        expect_access_denied
      end

      it "allows a permitted page" do
        get admin_dashboard_path

        expect(response).to have_http_status(:ok)
        expect(response_html).to have_page_title("Dashboard")
      end
    end
  end

  it "enforces permissions when the adapter is configured by class name" do
    use_authorization_adapter(:cancan)
    set_namespace_setting(:admin, :authorization_adapter, "ActiveAdmin::CanCanAdapter")

    get edit_admin_post_path(post_record), headers: { "HTTP_REFERER" => admin_posts_path }

    expect_access_denied
  end

  context "when the current user can read but cannot write" do
    before do
      adapter = Class.new(ActiveAdmin::AuthorizationAdapter) do
        def authorized?(action, subject = nil)
          action == ActiveAdmin::Auth::READ
        end
      end
      set_namespace_setting(:admin, :authorization_adapter, adapter)
      register_resources { ActiveAdmin.register(Post) { permit_params :title } }
    end

    it "allows reading the record" do
      get admin_post_path(post_record)

      expect(response).to have_http_status(:ok)
      expect(response_html).to have_page_title(post_record.title)
    end

    it "rejects a direct create request without saving a record" do
      expect do
        post admin_posts_path, params: { post: { title: "Not allowed" } },
                               headers: { "HTTP_REFERER" => admin_posts_path }
      end.not_to change(Post, :count)

      expect_access_denied
    end

    it "rejects a direct update request without changing the record" do
      patch admin_post_path(post_record), params: { post: { title: "Not allowed" } },
                                          headers: { "HTTP_REFERER" => admin_posts_path }

      expect_access_denied
      expect(post_record.reload.title).to eq("Hello World")
    end

    it "rejects a direct delete request without deleting the record" do
      expect do
        delete admin_post_path(post_record), headers: { "HTTP_REFERER" => admin_posts_path }
      end.not_to change(Post, :count)

      expect_access_denied
      expect(Post.exists?(post_record.id)).to be(true)
    end

    it "rejects a forged batch delete request without deleting selected records" do
      expect do
        post batch_action_admin_posts_path,
             params: { batch_action: "destroy", collection_selection: [post_record.id] },
             headers: { "HTTP_REFERER" => admin_posts_path }
      end.not_to change(Post, :count)

      expect_access_denied
      expect(Post.exists?(post_record.id)).to be(true)
    end
  end

  context "with the pundit adapter" do
    before { use_authorization_adapter(:pundit) }

    it "shows only the current user's comments" do
      commenter = AdminUser.create!(email: "commenter@example.com", password: "password", password_confirmation: "password")
      admin = AdminUser.find_by!(email: "admin@example.com")
      { commenter => 5, admin => 3 }.each do |author, count|
        count.times do |i|
          ActiveAdmin::Comment.create!(namespace: "admin", body: "Comment #{i}", resource: post_record, author: author)
        end
      end

      get admin_dashboard_path

      expect(response_html).to have_css("#main-menu li a", exact_text: "Comments")

      get admin_comments_path

      expect(response_html).to have_table_rows(3)

      get admin_post_path(post_record)

      expect(response_html).to have_css("[data-test-comment-container]", count: 3)
      expect(response_html).to have_css("[data-test-comment-container]", text: "admin@example.com", count: 3)
      expect(response_html).to have_no_css("[data-test-comment-container]", text: "commenter@example.com")
      expect(response_html).to have_button("Add Comment")
    end
  end

  context "with the Action Policy adapter" do
    let(:referer_headers) { { "HTTP_REFERER" => admin_posts_path } }

    before do
      set_namespace_setting(:admin, :authorization_adapter, ActiveAdmin::ActionPolicyAdapter)
      set_namespace_setting(:admin, :action_policy_namespace, :action_policy_policies)
      set_namespace_setting(:admin, :action_policy_default_policy, ActionPolicyPolicies::DefaultPolicy)

      register_resources do
        ActiveAdmin.register(Post) { permit_params :title }
        ActiveAdmin.register_page "No Access"
        ActiveAdmin.register_page "Reports" do
          page_action(:refresh, method: :post) { head :no_content }
          page_action(:reset, method: :post) { head :no_content }
        end
      end
    end

    it "scopes the index using the policy's default relation scope" do
      hidden_post = Post.create!(title: "Hidden post", starred: true)

      get admin_posts_path

      expect(response).to have_http_status(:ok)
      expect(response_html).to have_table_rows(1)
      expect(response_html).to have_text(post_record.title)
      expect(response_html).to have_no_text(hidden_post.title)
    end

    it "uses a scope type configured on the namespace" do
      policy = Class.new(ActionPolicyPolicies::PostPolicy) do
        scope_for(:active_admin) { |relation| relation.none }
      end
      stub_const("ActionPolicyPolicies::PostPolicy", policy)
      set_namespace_setting(:admin, :action_policy_scope_type, :active_admin)

      get admin_posts_path

      expect(response).to have_http_status(:ok)
      expect(response_html).to have_no_text(post_record.title)
    end

    it "uses the admin policy namespace when the application configures a different one" do
      stub_const("ApplicationPolicies", Module.new)
      policy = Class.new(ActionPolicy::Base) do
        def show? = false
      end
      stub_const("ApplicationPolicies::PostPolicy", policy)
      set_application_setting(:action_policy_namespace, ApplicationPolicies)

      get admin_post_path(post_record)

      expect(response).to have_http_status(:ok)
      expect(response_html).to have_page_title(post_record.title)
      expect(response_html).to have_no_css("[data-test-action-items] a", text: "Edit")
    end

    it "lets Action Policy find a policy in the parent of the configured namespace" do
      stub_const("ActionPolicyPolicies::Nested", Module.new)
      set_namespace_setting(:admin, :action_policy_namespace, ActionPolicyPolicies::Nested)

      get admin_post_path(post_record)

      expect(response).to have_http_status(:ok)
    end

    it "uses the configured default policy for an index without a matching policy" do
      policy = Class.new(ActionPolicyPolicies::DefaultPolicy) do
        def index? = record == Blog::Post
      end
      stub_const("FallbackPolicy", policy)
      set_namespace_setting(:admin, :action_policy_default_policy, "FallbackPolicy")
      register_resources { ActiveAdmin.register(Blog::Post, as: "Blog Post") }

      get admin_blog_posts_path

      expect(response).to have_http_status(:ok)
      expect(response_html).to have_page_title("Blog Posts")
    end

    [PostDecorator, PostPoroDecorator].each do |decorator|
      it "looks up the model's policy while passing #{decorator} to its rule" do
        policy = Class.new(ActionPolicyPolicies::PostPolicy) do
          def show? = record.decorator_method.present?
        end
        stub_const("ActionPolicyPolicies::PostPolicy", policy)
        register_resources do
          ActiveAdmin.register(Post) do
            decorate_with decorator
            config.comments = false
          end
        end

        get admin_post_path(post_record)

        expect(response).to have_http_status(:ok)
        expect(response_html).to have_page_title(post_record.title)
      end
    end

    it "denies showing a restricted post by direct URL" do
      post_record.update!(starred: true)

      get admin_post_path(post_record), headers: referer_headers

      expect_access_denied
    end

    it "allows creating a post with permitted attributes" do
      expect do
        post admin_posts_path, params: { post: { title: "New post" } }
      end.to change(Post, :count).by(1)

      expect(response).to redirect_to(admin_post_path(Post.find_by!(title: "New post")))
    end

    it "checks the assigned attributes before creating a post" do
      expect do
        post admin_posts_path, params: { post: { title: "Restricted post" } }, headers: referer_headers
      end.not_to change(Post, :count)

      expect_access_denied
    end

    it "allows updating an unrestricted post" do
      patch admin_post_path(post_record), params: { post: { title: "Updated post" } }

      expect(response).to redirect_to(admin_post_path(post_record))
      expect(post_record.reload.title).to eq("Updated post")
    end

    it "denies an update when a pre-check rejects it and the rule returns true" do
      post_record.update!(starred: true)

      patch admin_post_path(post_record), params: { post: { title: "Updated post" } }, headers: referer_headers

      expect_access_denied
      expect(post_record.reload.title).to eq("Hello World")
    end

    it "allows deleting an unrestricted post" do
      expect do
        delete admin_post_path(post_record)
      end.to change(Post, :count).by(-1)

      expect(response).to redirect_to(admin_posts_path)
    end

    it "denies deleting a protected post" do
      post_record.update!(title: "Protected post")

      expect do
        delete admin_post_path(post_record), headers: referer_headers
      end.not_to change(Post, :count)

      expect_access_denied
    end

    it "shows the batch delete action and deletes an authorized selection" do
      get admin_posts_path

      expect(response_html).to have_css("[data-batch-action-item][data-action=destroy]")

      expect do
        post batch_action_admin_posts_path, params: { batch_action: "destroy", collection_selection: [post_record.id] }
      end.to change(Post, :count).by(-1)

      expect(response).to redirect_to(admin_posts_path)
    end

    it "denies batch deletion of a protected post" do
      post_record.update!(title: "Protected post")

      expect do
        post batch_action_admin_posts_path,
             params: { batch_action: "destroy", collection_selection: [post_record.id] }, headers: referer_headers
      end.not_to change(Post, :count)

      expect_access_denied
    end

    it "allows a permitted page" do
      get admin_dashboard_path

      expect(response).to have_http_status(:ok)
      expect(response_html).to have_page_title("Dashboard")
    end

    it "denies a restricted page" do
      get admin_no_access_path, headers: referer_headers

      expect_access_denied
    end

    it "runs the named rule for a custom page action" do
      post admin_reports_refresh_path

      expect(response).to have_http_status(:no_content)
    end

    it "denies a custom page action without a rule" do
      post admin_reports_reset_path, headers: referer_headers

      expect_access_denied
    end

    it "shows only the current user's comments on both the comments index and the resource" do
      admin = AdminUser.find_by!(email: "admin@example.com")
      commenter = AdminUser.create!(email: "commenter@example.com", password: "password")
      ActiveAdmin::Comment.create!(namespace: "admin", body: "My comment", resource: post_record, author: admin)
      ActiveAdmin::Comment.create!(namespace: "admin", body: "Another comment", resource: post_record, author: commenter)

      get admin_comments_path

      expect(response_html).to have_table_rows(1)
      expect(response_html).to have_text("My comment")

      get admin_post_path(post_record)

      expect(response_html).to have_css("[data-test-comment-container]", text: "My comment", count: 1)
      expect(response_html).to have_no_css("[data-test-comment-container]", text: "Another comment")
      expect(response_html).to have_button("Add Comment")
    end
  end
end
