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

**1. Seed pipeline** (`lib/graphql_poke_api/`) — fetches Pokémon from the external [GraphQL PokeAPI](https://graphql-pokeapi.graphcdn.app/) and writes `db/seeds/pokemons.json`. Then `rails db:seed` reads that file and bulk-inserts into the DB. These are two distinct steps.

Pipeline classes and their responsibilities:
- `Client` — Net::HTTP wrapper. Raises `GraphqlPokeApi::RetriableError` (a custom `StandardError` subclass) for HTTP 429/5xx non-JSON responses so callers can distinguish transient failures from permanent ones.
- `FetchList` — sequential pagination of the `/pokemons` query (100/page default). Returns `{ count:, results: [] }` where `count` is the total declared by the API.
- `FetchDetails` — takes the list and fires `batch_size` (default 50) concurrent HTTP requests at once using `Parallel.map(batch, in_threads:)`. Retries up to 3 times with exponential backoff (2s → 4s → 8s) on `RetriableError`. Returns `{ records:, failed_names: }`.
- `RunLog` — value object that holds totals and prints the summary.
- `SeedGenerator` — orchestrator. Entry point: `GraphqlPokeApi::SeedGenerator.generate!`.

**2. GraphQL API** (`app/graphql/`) — graphql-ruby with Relay-style node identification and `GraphQL::Dataloader` enabled. Schema is `MyJobGlassesTestRailsBackendSchema`. `QueryType` and `MutationType` currently have only placeholder fields — the real Pokémon query/mutation types are not yet implemented.

### lib autoloading

`config/application.rb` sets `config.autoload_lib(ignore: %w[assets tasks])`, so all classes under `lib/graphql_poke_api/` are available in Rails without explicit requires. The `require_relative` calls inside `seed_generator.rb` are there so the file can also be loaded standalone (e.g. via `rails runner`).

### Legacy code

`lib/graphql_poke_api_deprecated/` and `lib/graphql_poke_api_old/` are kept for reference but are not loaded or used. Specs under `spec/lib/graphql_poke_api_old/` cover the old version only.

### Database

SQLite3. No traditional migrations — the three schema files (`db/queue_schema.rb`, `db/cache_schema.rb`, `db/cable_schema.rb`) define solid_queue, solid_cache, and solid_cable tables respectively. App models are not yet defined; `db/seeds.rb` references `PokemonBase` which will need a migration and model before `rails db:seed` works.
