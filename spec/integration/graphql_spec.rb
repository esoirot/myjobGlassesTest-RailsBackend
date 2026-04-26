require "swagger_helper"

# NOTE: rswag does not support multiple `post` blocks for the same path — the last one wins.
# This spec consolidates into ONE post block (JSON body) for swagger generation.
# The multipart upload operations are documented in swagger/v1/swagger.yaml directly.
# Behavioral tests for file uploads remain here via run_test! but do not produce separate
# swagger operations.

RSpec.describe "GraphQL API", type: :request do
  path "/graphql" do
    post "Execute a GraphQL query or mutation" do
      tags        "GraphQL"
      consumes    "application/json"
      produces    "application/json"
      description "Single endpoint for all Pokémon queries and mutations. " \
                  "Select an example from the dropdown to see each operation. " \
                  "File uploads (uploadTrainerImage, uploadPokemonInstanceArtwork) use " \
                  "multipart/form-data with the Apollo Upload spec — see the swagger.yaml " \
                  "requestBody multipart/form-data examples for the exact format."

      parameter name: :body, in: :body, schema: {
        type: :object,
        required: [ :query ],
        properties: {
          query:     { type: :string, description: "GraphQL query or mutation string" },
          variables: { type: :object, nullable: true, description: "GraphQL variables" }
        }
      }

      response "200", "GraphQL response envelope — data or errors" do
        schema type: :object,
               properties: {
                 data: {
                   type: :object,
                   nullable: true,
                   description: "Query result — shape varies per operation (see examples in swagger.yaml)"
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

  # ---------------------------------------------------------------------------
  # Upload behavioral tests — not separate swagger operations (same path/method).
  # These verify the multipart upload mutations work end-to-end.
  # ---------------------------------------------------------------------------

  describe "POST /graphql — uploadTrainerImage (multipart)", type: :request do
    it "uploads a trainer profile image and returns updated imageUrl" do
      trainer = Trainer.create!(name: "Upload Tester")
      gid = trainer.to_gid_param
      operations = %({"query":"mutation($id:ID!,$image:Upload!){uploadTrainerImage(input:{id:$id,image:$image}){trainer{id name imageUrl}}}","variables":{"id":"#{gid}","image":null}})
      post "/graphql",
        params: {
          operations: operations,
          map: '{"0":["variables.image"]}',
          "0" => fixture_file_upload(Rails.root.join("spec/fixtures/files/test.png"), "image/png")
        }
      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body).dig("data", "uploadTrainerImage", "trainer")
      expect(data["name"]).to eq("Upload Tester")
      expect(data["imageUrl"]).to be_present
    end
  end

  describe "POST /graphql — uploadPokemonInstanceArtwork (multipart)", type: :request do
    it "uploads artwork and returns updated artworkUrl" do
      base = PokemonBase.create!(poke_id: 1, name: "bulbasaur", slug: "bulbasaur", weight: 69,
                                  height: 7, image_url: "https://example.com/b.png",
                                  stats: [], types: [], type_names: "grass")
      inst = PokemonInstance.create!(pokemon_base: base, level: 1)
      gid  = inst.to_gid_param
      operations = %({"query":"mutation($id:ID!,$image:Upload!){uploadPokemonInstanceArtwork(input:{id:$id,image:$image}){pokemonInstance{artworkUrl nickname}}}","variables":{"id":"#{gid}","image":null}})
      post "/graphql",
        params: {
          operations: operations,
          map: '{"0":["variables.image"]}',
          "0" => fixture_file_upload(Rails.root.join("spec/fixtures/files/test.png"), "image/png")
        }
      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body).dig("data", "uploadPokemonInstanceArtwork", "pokemonInstance")
      expect(data["artworkUrl"]).to be_present
    end
  end
end
