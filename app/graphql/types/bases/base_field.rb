# frozen_string_literal: true

module Types
  module Bases
    class BaseField < GraphQL::Schema::Field
      argument_class Types::Bases::BaseArgument
    end
  end
end
