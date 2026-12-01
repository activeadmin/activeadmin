# frozen_string_literal: true
module ActiveAdmin

  # Shareable module to give a #display_on?(action) method
  # which returns true or false depending on an options hash.
  #
  # The options hash accepts:
  #
  # only: :index
  # only: [:index, :show]
  # except: :index
  # except: [:index, :show]
  # if: :method_name
  # if: proc { ... }
  # unless: :method_name
  # unless: proc { ... }
  #
  # call #normalize_display_options! after @options has been set
  # to ensure that the display options are setup correctly

  module OptionalDisplay
    def display_on?(action, render_context = self)
      return false if @options[:only] && !@options[:only].include?(action.to_sym)
      return false if @options[:except] && @options[:except].include?(action.to_sym)
      return false if @options.key?(:unless) && evaluate_condition(@options[:unless], render_context)

      case condition = @options[:if]
      when Symbol, String, Proc
        evaluate_condition(condition, render_context)
      else
        true
      end
    end

    private

    def evaluate_condition(condition, render_context)
      case condition
      when Symbol, String
        render_context.public_send condition
      when Proc
        render_context.instance_exec(&condition)
      else
        condition
      end
    end

    def normalize_display_options!
      @options[:only] = Array(@options[:only]) if @options[:only]
      @options[:except] = Array(@options[:except]) if @options[:except]
    end
  end
end
