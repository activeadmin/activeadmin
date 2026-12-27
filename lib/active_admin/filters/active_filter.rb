# frozen_string_literal: true
module ActiveAdmin
  module Filters

    class ActiveFilter
      # Predicates whose values are values of the attribute. Others can take a
      # flag instead, e.g. the "1" in `status_null=1` is not a status.
      VALUE_PREDICATES = %w[eq not_eq in not_in].freeze

      attr_reader :resource, :condition, :related_class

      # Instantiate a `ActiveFilter`
      #
      # @param resource [ActiveAdmin::Resource] current resource
      # @param condition [Ransack::Nodes::Condition] applied ransack condition
      # @param view_context [ActionView::Base] where to evaluate a filter's collection proc.
      #   Without it, collection procs are ignored.
      def initialize(resource, condition, view_context: nil)
        @resource = resource
        @condition = condition
        @view_context = view_context
        @related_class = find_class if find_class?
      end

      def values
        condition_values = condition.values.map(&:value)
        if related_class
          related_class.where(related_primary_key => condition_values)
        else
          condition_values.map { |value| value_labels.fetch(value.to_s, value) }
        end
      end

      def label
        translated_predicate = predicate_name.downcase
        if filter_label && filter_label.is_a?(Proc)
          "#{filter_label.call} #{translated_predicate}"
        elsif filter_label
          "#{filter_label} #{translated_predicate}"
        elsif related_class
          "#{related_class_name} #{translated_predicate}"
        else
          "#{attribute_name} #{translated_predicate}"
        end.strip
      end

      def predicate_name
        Ransack::Translate.predicate(condition.predicate.name)
      end

      def html_options
        { "data-filter": condition.key }
      end

      private

      attr_reader :view_context

      def resource_class
        resource.resource_class
      end

      def attribute_name
        resource_class.human_attribute_name(name)
      end

      def related_class_name
        return unless related_class

        related_class.model_name.human
      end

      def filter_label
        return unless filter

        filter[:label] || I18n.t(name, scope: ["formtastic", "labels"], default: nil)
      end

      #@return Ransack::Nodes::Attribute
      def condition_attribute
        condition.attributes[0]
      end

      def name
        condition_attribute.attr_name
      end

      def find_class?
        ["eq", "in"].include? condition.predicate.arel_predicate
      end

      # detect related class for Ransack::Nodes::Attribute
      def find_class
        if condition_attribute.klass != resource_class && condition_attribute.klass.primary_key == name.to_s
          condition_attribute.klass
        elsif predicate_association
          predicate_association.klass
        end
      end

      def filter
        submitted_filter || filters[name.to_sym]
      end

      # The filter whose input submits this condition. A filter that only shares
      # the attribute's name may be for another model or a different set of fields.
      def submitted_filter
        filters[condition.key.to_sym] ||
          filters[condition.key.delete_suffix("_#{condition.predicate.name}").to_sym]
      end

      # Building the default filters can query the database, so only do it once.
      def filters
        @filters ||= resource.filters
      end

      # Labels to display in place of the submitted values, keyed by value.
      def value_labels
        @value_labels ||= enum_labels.merge(collection_labels)
      end

      def enum_labels
        # With multiple fields, the value is not only a value of the enum.
        return {} unless value_predicate? && condition.attributes.one?

        klass = condition_attribute.klass
        return {} unless klass.respond_to?(:defined_enums)

        # Rails accepts either the enum's key or its database value.
        enum = klass.defined_enums.fetch(name.to_s, {})
        enum.to_h { |key, value| [value.to_s, key.humanize] }.merge(enum.to_h { |key, _| [key, key.humanize] })
      end

      def collection_labels
        return {} unless filters.key?(condition.key.to_sym) || value_predicate?

        collection = filter_collection
        return {} unless collection.is_a?(Array) || collection.is_a?(Hash)

        collection.to_a.to_h do |option|
          # An option is a value, or a label and value with optional HTML attributes.
          label, value = Array(option).grep_v(Hash).values_at(0, -1)
          [value.to_s, label]
        end
      end

      def filter_collection
        return unless submitted_filter

        view_context ? view_context.evaluate_filter_collection(submitted_filter) : submitted_filter[:collection]
      end

      def value_predicate?
        VALUE_PREDICATES.include?(condition.predicate.name)
      end

      def related_primary_key
        if predicate_association
          predicate_association.association_primary_key
        elsif related_class
          related_class.primary_key
        end
      end

      def predicate_association
        @predicate_association = find_predicate_association unless defined?(@predicate_association)
        @predicate_association
      end

      def find_predicate_association
        condition_attribute.klass.reflect_on_all_associations.
          reject { |r| r.options[:polymorphic] }. #skip polymorphic
          detect { |r| r.foreign_key.to_s == name.to_s }
      end
    end
  end
end
