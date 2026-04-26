# frozen_string_literal: true

module Types
  module Bases
    class BaseUnion < GraphQL::Schema::Union
      edge_type_class(Types::Bases::BaseEdge)
      connection_type_class(Types::Bases::BaseConnection)
    end
  end
end
