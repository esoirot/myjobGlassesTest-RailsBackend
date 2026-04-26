# frozen_string_literal: true

module Types
  class SortDirectionType < Types::Bases::BaseEnum
    description "Sort order direction"

    value "ASC",  value: "ASC",  description: "Ascending order"
    value "DESC", value: "DESC", description: "Descending order"
  end
end
