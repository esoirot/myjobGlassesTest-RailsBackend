# frozen_string_literal: true

module Types
  class TypeInputType < Types::BaseInputObject
    argument :type_name, String, required: true, description: "Type name (e.g. fire, water, grass)"
  end
end
