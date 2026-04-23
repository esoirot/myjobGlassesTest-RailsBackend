# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
# Tests
bundle exec rspec                                      # full suite
bundle exec rspec spec/lib/graphql_poke_api/           # seed pipeline specs only
bundle exec rspec spec/path/to/file_spec.rb            # single file
bundle exec rspec spec/path/to/file_spec.rb:42         # single example by line

# Linting
bundle exec rubocop                                    # check (rubocop-rails-omakase style)
bundle exec rubocop -a                                 # auto-fix safe offenses

# Database
rails db:create db:migrate                             # initial setup
rails db:seed                                          # load db/seeds/pokemons.json into DB

# Seed generation (fetch from external API, writes db/seeds/pokemons.json)
rails runner 'GraphqlPokeApi::SeedGenerator.generate!'
rails runner 'GraphqlPokeApi::SeedGenerator.generate!(list_limit: 50, detail_batch_size: 25)'

# Server
rails server                                           # http://localhost:3000
```

## Architecture

Rails 8.1 API-only app. Single GraphQL endpoint at `POST /graphql`. No REST routes. Swagger UI at `/api-docs`.

### Two separate concerns

**1. Seed pipeline** (`lib/graphql_poke_api/`) — fetches Pokémon from the external [GraphQL PokeAPI](https://graphql-pokeapi.graphcdn.app/) and writes `db/seeds/pokemons.json`. Then `rails db:seed` reads that file and inserts records into the DB via individual `PokemonBase.create!` calls in a transaction. These are two distinct steps.

Pipeline classes and their responsibilities:
- `Client` — Net::HTTP wrapper. Raises `GraphqlPokeApi::RetriableError` (a custom `StandardError` subclass) for HTTP 429/5xx non-JSON responses so callers can distinguish transient failures from permanent ones.
- `FetchList` — sequential pagination of the `/pokemons` query (100/page default). Returns `{ count:, results: [] }` where `count` is the total declared by the API.
- `FetchDetails` — takes the list and fires `batch_size` (default 50) concurrent HTTP requests at once using `Parallel.map(batch, in_threads:)`. Retries up to 3 times with exponential backoff (2s → 4s → 8s) on `RetriableError`. Returns `{ records:, failed_names: }`.
- `RunLog` — value object that holds totals and prints the summary.
- `SeedGenerator` — orchestrator. Entry point: `GraphqlPokeApi::SeedGenerator.generate!`.

**2. GraphQL API** (`app/graphql/`) — graphql-ruby with Relay-style node identification and `GraphQL::Dataloader` enabled. Schema is `MyJobGlassesTestRailsBackendSchema`.

Query entry points on `QueryType`:
- `pokemon(slug: String!)` — fetch a single Pokémon by slug; returns null if not found
- `pokemons(first:, after:, last:, before:, search:, pokemonType:, pokeIdGt:, pokeIdLt:, pokeIdEq:, sortBy:, sortDirection:)` — Relay cursor-paginated list with optional name search, type filter, poke_id range filters, and sorting

Types:
- `PokemonBaseType` — implements `NodeType`; fields: `pokeId`, `name`, `slug`, `weight`, `height`, `imageUrl`, `stats`, `typeNames`, `permalink` (virtual: `"/pokemon/#{slug}"`)
- `PokemonStatType` — `name` (from `stat.name` nested key), `baseStat`
- `PokemonSortFieldType` (enum) — `POKE_ID`, `NAME`, `WEIGHT`, `HEIGHT`, `STAT_HP`, `STAT_ATTACK`, `STAT_DEFENSE`, `STAT_SPECIAL_ATTACK`, `STAT_SPECIAL_DEFENSE`, `STAT_SPEED`
- `SortDirectionType` (enum) — `ASC`, `DESC`

### lib autoloading

`config/application.rb` sets `config.autoload_lib(ignore: %w[assets tasks])`, so all classes under `lib/graphql_poke_api/` are available in Rails without explicit requires. The `require_relative` calls inside `seed_generator.rb` are there so the file can also be loaded standalone (e.g. via `rails runner`).

### Legacy code

`lib/graphql_poke_api_deprecated/` and `lib/graphql_poke_api_old/` are kept for reference but are not loaded or used. Specs under `spec/lib/graphql_poke_api_old/` cover the old version only.

### Database

SQLite3. The three schema files (`db/queue_schema.rb`, `db/cache_schema.rb`, `db/cable_schema.rb`) define solid_queue, solid_cache, and solid_cable tables respectively.

App table: `pokemon_bases` (migrations `20260422185428`, `20260423130653`). Model: `PokemonBase`. Uses `serialize :stats, coder: JSON` and `serialize :types, coder: JSON` — note that `attribute :stats, :json` does **not** auto-parse SQLite text columns in this environment; `serialize` is required. The `type_names` column (comma-separated, e.g. `"grass,poison"`) is denormalized from `types` at seed time for simple LIKE-based type filtering.

Model scopes: `search_by_name`, `filter_by_type`, `filter_poke_id_gt`, `filter_poke_id_lt`, `filter_poke_id_eq`. Class method `apply_sort(field, direction)` — column sorts use `quote_column_name`; stat sorts use a SQLite `json_each()` correlated subquery against the `stats` JSON array. Both the stat name and direction are whitelisted via `SORTABLE_COLUMNS` and `SORTABLE_STATS` constants before reaching SQL.

**Seeding caveat**: Rails 8.1's `insert_all` applies `type.serialize(type.cast(value))` to every attribute, which double-encodes a pre-serialized JSON string through the `serialize` coder (stores a JSON string of a JSON string). Reading it back yields a String instead of an Array. `db/seeds.rb` avoids this by passing raw Ruby Arrays to `PokemonBase.create!`, which calls `type.serialize(Array)` → `JSON.dump(Array)` correctly.
