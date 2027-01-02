# frozen_string_literal: true

module ActionPolicyPolicies
  class DefaultPolicy < ActionPolicy::Base
    relation_scope(&:none)
  end

  AdminUserPolicy = DefaultPolicy
  CompanyPolicy = DefaultPolicy
  ProfilePolicy = DefaultPolicy
  StorePolicy = DefaultPolicy

  class PostPolicy < ActionPolicy::Base
    relation_scope do |relation|
      relation.where(starred: [false, nil])
    end

    pre_check :deny_updates_to_starred_posts, only: :update?

    def index? = record == Post
    def show? = !record.starred?
    def create? = record.title != "Restricted post"
    def update? = true
    def destroy? = record.title != "Protected post"
    def destroy_all? = record == Post

    private

    def deny_updates_to_starred_posts
      deny! if record.starred?
    end
  end

  module ActiveAdmin
    class PagePolicy < ActionPolicy::Base
      def show? = record.name != "No Access"
      def refresh? = record.name == "Reports"
    end

    class CommentPolicy < ActionPolicy::Base
      relation_scope do |relation|
        relation.where(author: user)
      end

      def index? = true
      def show? = record.author == user
      def create? = true
      def destroy? = record.author == user
    end
  end
end
