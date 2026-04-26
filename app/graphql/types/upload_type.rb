# frozen_string_literal: true

module Types
  class UploadType < Types::Bases::BaseScalar
    description "File upload via multipart/form-data (Apollo Upload spec)"

    def self.coerce_input(value, _ctx)
      value
    end

    def self.coerce_result(_value, _ctx)
      raise GraphQL::CoercionError, "Upload scalars cannot be returned"
    end
  end
end
