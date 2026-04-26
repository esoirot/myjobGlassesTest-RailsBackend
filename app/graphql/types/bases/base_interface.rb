# frozen_string_literal: true

module Types
  module Bases
    module BaseInterface
      include GraphQL::Schema::Interface
      edge_type_class(Types::Bases::BaseEdge)
      connection_type_class(Types::Bases::BaseConnection)

      field_class Types::Bases::BaseField
    end
  end
end
