# frozen_string_literal: true

module Mutations
  class BaseMutation < GraphQL::Schema::RelayClassicMutation
    argument_class Types::Bases::BaseArgument
    field_class Types::Bases::BaseField
    input_object_class Types::Bases::BaseInputObject
    object_class Types::Bases::BaseObject
  end
end
