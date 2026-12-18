# frozen_string_literal: true

ActiveAdmin::Dependency.action_policy!

require "action_policy"

ActiveAdmin::Application.inheritable_setting :action_policy_default_policy, nil
ActiveAdmin::Application.inheritable_setting :action_policy_namespace, nil
ActiveAdmin::Application.inheritable_setting :action_policy_scope_type, nil

module ActiveAdmin
  class ActionPolicyAdapter < AuthorizationAdapter
    def authorized?(action, subject = nil)
      action = action.to_sym
      target = policy_target(subject)
      query = format_action(action, target)
      target = target.new if target.is_a?(Class) && [Auth::NEW, Auth::CREATE].include?(action)
      policy = retrieve_policy(target)

      return false unless policy.respond_to?(query) || policy.class.lookup_alias(query)

      policy.apply(query)
    end

    def scope_collection(collection, _action = Auth::READ)
      collection = collection.all if collection.is_a?(Class) && collection < ActiveRecord::Base
      policy = retrieve_policy(collection)
      type = resource.namespace.action_policy_scope_type&.to_sym || policy.resolve_scope_type(collection)
      policy.apply_scope(collection, type: type)
    end

    def retrieve_policy(subject)
      target = policy_target(subject)

      policies[target] ||= begin
        lookup_target = policy_lookup_target(target)
        policy_class = ActionPolicy.lookup(lookup_target, namespace: policy_namespace, allow_nil: true) || default_policy_class
        raise ActionPolicy::NotFound, lookup_target unless policy_class

        policy_class.new(target, user: user)
      end
    end

    def format_action(action, subject)
      case action
      when Auth::READ then subject.is_a?(Class) ? :index? : :show?
      when Auth::DESTROY then subject.is_a?(Class) ? :destroy_all? : :destroy?
      else :"#{action}?"
      end
    end

    private

    def policies
      @policies ||= {}.compare_by_identity
    end

    def policy_namespace
      namespace = resource.namespace.action_policy_namespace
      namespace.is_a?(Module) ? namespace : namespace&.to_s&.camelize&.constantize
    end

    def default_policy_class
      policy = resource.namespace.action_policy_default_policy
      policy.is_a?(String) ? policy.constantize : policy
    end

    def policy_lookup_target(target)
      model = ResourceController::Decorators.undecorate(target)
      if model.equal?(target) && resource.is_a?(Resource) && resource.decorator_class === target
        resource.resource_class
      else
        model
      end
    end

    def policy_target(subject)
      case subject
      when nil then resource.is_a?(Page) ? resource : resource.resource_class
      when ActiveRecord::Relation then subject.klass
      else subject
      end
    end
  end
end
