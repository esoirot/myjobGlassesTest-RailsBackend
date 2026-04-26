# frozen_string_literal: true

module Types
  module Bases
    class BaseInputObject < GraphQL::Schema::InputObject
      argument_class Types::Bases::BaseArgument
    end
  end
end
