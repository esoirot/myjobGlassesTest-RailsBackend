require "swagger_helper"

RSpec.describe "GraphQL API", type: :request do
  path "/graphql" do
    post "Execute a GraphQL query or mutation" do
      tags        "GraphQL"
      consumes    "application/json"
      produces    "application/json"
      description "Single endpoint for all Pokémon queries and mutations. " \
                  "Select an example from the dropdown to see each operation."

      parameter name: :body, in: :body, schema: {
        type: :object,
        required: [ :query ],
        properties: {
          query: {
            type: :string,
            description: "GraphQL query or mutation string"
          },
          variables: {
            type: :object,
            description: "GraphQL variables (optional)",
            nullable: true
          }
        },
        examples: {
          list_pokemons: {
            summary: "List base Pokémon (paginated)",
            value: { query: "{ pokemons(first: 10) { nodes { name typeNames } pageInfo { hasNextPage endCursor } } }" }
          },
          list_instances: {
            summary: "List PokémonInstances with filters",
            value: {
              query: "{ pokemonInstances(first: 10, levelGt: 5, pokemonType: \"grass\", sortBy: LEVEL, sortDirection: DESC) { nodes { id nickname level exp artworkUrl name } pageInfo { hasNextPage endCursor } } }"
            }
          },
          get_instance: {
            summary: "Fetch a single PokémonInstance by ID",
            value: {
              query: "{ pokemonInstance(id: \"<relay-gid>\") { id isCustom nickname level exp artworkUrl name slug typeNames permalink stats { name baseStat } } }"
            }
          },
          create_real_instance: {
            summary: "Create a real PokémonInstance (linked to PokemonBase)",
            value: {
              query: "mutation CreateInstance($pokemonBaseId: ID, $nickname: String, $level: Int, $exp: Int) { createPokemonInstance(input: { pokemonBaseId: $pokemonBaseId, nickname: $nickname, level: $level, exp: $exp }) { pokemonInstance { id isCustom nickname level exp artworkUrl name typeNames stats { name baseStat } } } }",
              variables: { pokemonBaseId: "<relay-gid-of-pokemon-base>", nickname: "Fluffy", level: 25, exp: 3500 }
            }
          },
          create_custom_instance: {
            summary: "Create a fully custom PokémonInstance (no PokemonBase, own fields)",
            value: {
              query: "mutation CreateCustom($nickname: String, $level: Int, $name: String, $pokeId: Int, $height: Int, $weight: Int, $imageUrl: String, $typeNames: String, $stats: [StatInput!], $types: [TypeInput!]) { createPokemonInstance(input: { nickname: $nickname, level: $level, name: $name, pokeId: $pokeId, height: $height, weight: $weight, imageUrl: $imageUrl, typeNames: $typeNames, stats: $stats, types: $types }) { pokemonInstance { id isCustom nickname name pokeId height weight artworkUrl typeNames stats { name baseStat } } } }",
              variables: {
                nickname: "Dragonite Jr", level: 1,
                name: "Dragonite Jr", pokeId: 999,
                height: 21, weight: 2100,
                imageUrl: "https://example.com/custom.png",
                typeNames: "dragon,flying",
                stats: [ { statName: "hp", baseStat: 91 }, { statName: "attack", baseStat: 134 } ],
                types: [ { typeName: "dragon" }, { typeName: "flying" } ]
              }
            }
          },
          update_instance: {
            summary: "Update a PokémonInstance — level/nickname or own base fields",
            value: {
              query: "mutation UpdateInstance($id: ID!, $nickname: String, $level: Int, $exp: Int, $name: String, $imageUrl: String, $typeNames: String, $stats: [StatInput!]) { updatePokemonInstance(input: { id: $id, nickname: $nickname, level: $level, exp: $exp, name: $name, imageUrl: $imageUrl, typeNames: $typeNames, stats: $stats }) { pokemonInstance { id nickname level exp name artworkUrl typeNames stats { name baseStat } } } }",
              variables: { id: "<relay-gid>", level: 50, nickname: "Renamed" }
            }
          },
          delete_instance: {
            summary: "Delete a PokémonInstance",
            value: {
              query: "mutation DeleteInstance($id: ID!) { deletePokemonInstance(input: { id: $id }) { success } }",
              variables: { id: "<relay-gid>" }
            }
          },
          list_trainers: {
            summary: "List Trainers (paginated, with optional search/sort)",
            value: {
              query: "{ trainers(first: 10, search: \"Ash\", sortBy: NAME, sortDirection: ASC) { nodes { id name imageUrl roster { id memberCount pokemonInstances { id nickname } } } pageInfo { hasNextPage endCursor } } }"
            }
          },
          get_trainer: {
            summary: "Fetch a single Trainer by Relay global ID",
            value: {
              query: "{ trainer(id: \"<relay-gid>\") { id name imageUrl roster { id memberCount pokemonInstances { id nickname level artworkUrl } } } }"
            }
          },
          create_trainer: {
            summary: "Create a Trainer (Roster is auto-created)",
            value: {
              query: "mutation CreateTrainer($name: String!) { createTrainer(input: { name: $name }) { trainer { id name imageUrl roster { id memberCount } } } }",
              variables: { name: "Ash Ketchum" }
            }
          },
          update_trainer: {
            summary: "Update a Trainer's name",
            value: {
              query: "mutation UpdateTrainer($id: ID!, $name: String) { updateTrainer(input: { id: $id, name: $name }) { trainer { id name } } }",
              variables: { id: "<relay-gid>", name: "Gary Oak" }
            }
          },
          delete_trainer: {
            summary: "Delete a Trainer (cascade-deletes Roster; nullifies PokemonInstance roster memberships)",
            value: {
              query: "mutation DeleteTrainer($id: ID!) { deleteTrainer(input: { id: $id }) { success } }",
              variables: { id: "<relay-gid>" }
            }
          },
          add_pokemon_to_roster: {
            summary: "Add a PokémonInstance to a Trainer's Roster (max 6 members)",
            value: {
              query: "mutation AddPokemon($rosterId: ID!, $pokemonInstanceId: ID!) { addPokemonToRoster(input: { rosterId: $rosterId, pokemonInstanceId: $pokemonInstanceId }) { roster { id memberCount pokemonInstances { id nickname } } } }",
              variables: { rosterId: "<relay-gid-of-roster>", pokemonInstanceId: "<relay-gid-of-instance>" }
            }
          },
          remove_pokemon_from_roster: {
            summary: "Remove a PokémonInstance from a Trainer's Roster",
            value: {
              query: "mutation RemovePokemon($rosterId: ID!, $pokemonInstanceId: ID!) { removePokemonFromRoster(input: { rosterId: $rosterId, pokemonInstanceId: $pokemonInstanceId }) { roster { id memberCount } } }",
              variables: { rosterId: "<relay-gid-of-roster>", pokemonInstanceId: "<relay-gid-of-instance>" }
            }
          }
        }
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

    post "Upload profile image for a Trainer (multipart)" do
      tags        "GraphQL"
      consumes    "multipart/form-data"
      produces    "application/json"
      description "Use the Apollo Upload multipart spec to attach a profile image to a Trainer. " \
                  "Send `operations`, `map`, and the file as separate form fields."

      parameter name: :operations, in: :formData, type: :string, required: true,
                description: 'JSON string: {"query":"...","variables":{"id":"<gid>","image":null}}'
      parameter name: :map, in: :formData, type: :string, required: true,
                description: 'JSON string: {"0":["variables.image"]}'
      parameter name: :"0", in: :formData, type: :file, required: true,
                description: "The image file"

      response "200", "Image uploaded — returns trainer with updated imageUrl" do
        schema type: :object,
               properties: {
                 data: { type: :object, nullable: true },
                 errors: { type: :array, nullable: true, items: { type: :object } }
               }

        let(:operations) do
          '{"query":"mutation($id:ID!,$image:Upload!){uploadTrainerImage(input:{id:$id,image:$image}){trainer{id name imageUrl}}}","variables":{"id":"<gid>","image":null}}'
        end
        let(:map) { '{"0":["variables.image"]}' }
        let(:"0") { fixture_file_upload(Rails.root.join("spec/fixtures/files/test.png"), "image/png") }

        run_test!
      end
    end

    post "Upload custom artwork for a PokémonInstance (multipart)" do
      tags        "GraphQL"
      consumes    "multipart/form-data"
      produces    "application/json"
      description "Use the Apollo Upload multipart spec to attach a custom image to a PokémonInstance. " \
                  "Send `operations`, `map`, and the file as separate form fields."

      parameter name: :operations, in: :formData, type: :string, required: true,
                description: 'JSON string: {"query":"...","variables":{"id":"<gid>","image":null}}'
      parameter name: :map, in: :formData, type: :string, required: true,
                description: 'JSON string: {"0":["variables.image"]}'
      parameter name: :"0", in: :formData, type: :file, required: true,
                description: "The image file"

      response "200", "Artwork uploaded — returns pokemonInstance with updated artworkUrl" do
        schema type: :object,
               properties: {
                 data: { type: :object, nullable: true },
                 errors: { type: :array, nullable: true, items: { type: :object } }
               }

        let(:operations) do
          '{"query":"mutation($id:ID!,$image:Upload!){uploadPokemonInstanceArtwork(input:{id:$id,image:$image}){pokemonInstance{artworkUrl nickname}}}","variables":{"id":"<gid>","image":null}}'
        end
        let(:map) { '{"0":["variables.image"]}' }
        let(:"0") { fixture_file_upload(Rails.root.join("spec/fixtures/files/test.png"), "image/png") }

        run_test!
      end
    end
  end
end
