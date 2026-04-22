require "swagger_helper"

RSpec.describe "GraphQL API", type: :request do
  path "/graphql" do
    post "Execute a GraphQL query" do
      tags        "GraphQL"
      consumes    "application/json"
      produces    "application/json"
      description "Single endpoint for all Pokémon queries. " \
                  "Select an example from the dropdown to see each operation."

      parameter name: :body, in: :body, schema: {
        type: :object,
        required: [ :query ],
        properties: {
          query: {
            type: :string,
            description: "GraphQL query string"
          }
        },
        example: { query: "{ pokemons(first: 10) { nodes { name } } }" }
      }

      response "200", "GraphQL response — data or errors envelope" do
        schema type: :object,
               properties: {
                 data: {
                   type: :object,
                   nullable: true,
                   description: "Query result — shape varies per query (see request examples)"
                 },
                 errors: {
                   type: :array,
                   nullable: true,
                   items: {
                     type: :object,
                     properties: {
                       message:   { type: :string },
                       locations: { type: :array, items: { type: :object } },
                       path:      { type: :array, items: { type: :string } }
                     }
                   }
                 }
               }

        let(:body) { { query: "{ pokemons(first: 1) { nodes { name } } }" } }
        run_test!
      end
    end
  end
end
