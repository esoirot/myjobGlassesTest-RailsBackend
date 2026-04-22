require "swagger_helper"

RSpec.describe "GraphQL API", type: :request do
  path "/graphql" do
    post "Query Pokémon list" do
      tags "GraphQL"
      consumes "application/json"

      parameter name: :query, in: :body, schema: {
        type: :object,
        properties: {
          query: { type: :string }
        }
      }

      response "200", "success" do
        let(:query) do
          {
            query: <<~GQL
              query {
                pokemons {
                  name
                  poke_id
                }
              }
            GQL
          }
        end

        run_test!
      end
    end
  end
end
