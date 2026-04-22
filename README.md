# README
## MyJobGlasses Test

This project is a Rails API-only application that imports Pokémon data from a public GraphQL API and exposes it through its own GraphQL endpoint.

It includes:

External GraphQL data ingestion (PokeAPI) with retry/backoff
Concurrent seed pipeline (parallel HTTP fetching)
GraphQL API (graphql-ruby)
SQLite database
Test suite (RSpec)
API documentation (Swagger / rswag)

## Tech Stack
Ruby: 4.0.2
Rails: 8.1.3
Database: SQLite3
API: GraphQL (graphql-ruby)
Testing: RSpec
Documentation: Swagger (rswag)
Jobs: Rails ActiveJob (async adapter)

## Setup Instructions
1. Clone the repository
git clone <repo-url>
cd pokemon_importer

2. Install dependencies
bundle install

3. Setup database
rails db:create
rails db:migrate

4. Generate Pokémon seed data (fetch from external API)
This fetches all Pokémon from the public GraphQL PokeAPI and writes them to `db/seeds/pokemons.json`.

```bash
# Default: 100 per list page, 50 concurrent detail requests
rails runner 'GraphqlPokeApi::SeedGenerator.generate!'

# Custom batch sizes
rails runner 'GraphqlPokeApi::SeedGenerator.generate!(list_limit: 50, detail_batch_size: 25)'
```

The runner logs progress and prints a summary:
```
[FetchList] Page 1 | offset=0 limit=100 | fetched=100/1302
...
[FetchDetails] Batch 1/27 | 50 concurrent requests...
[FetchDetails] Batch 1/27 done | ok=50 failed=0
[FetchDetails] retrying "torterra" (attempt 1/3, wait 2s) — Non-JSON response (HTTP 504): An error occurred...
[FetchDetails] Batch 2/27 done | ok=49 failed=0
...
[PokeAPI] === Seed Summary ===
[PokeAPI]   Total declared by API : 1302
[PokeAPI]   Successfully fetched  : 1298
[PokeAPI]   Failed                : 4
[PokeAPI]   Failed names          : ["missingno", ...]
```

5. Load seed data into the database
Once `db/seeds/pokemons.json` is generated, load it:

rails db:seed

5. Run the server
rails server

API will be available at:
http://localhost:3000

## API Overview
### GraphQL Endpoint
`POST /graphql`

#### Fetch a single Pokémon by slug (permalink)
```graphql
{
  pokemon(slug: "bulbasaur") {
    pokeId name slug weight imageUrl permalink
    typeNames
    stats { name baseStat }
  }
}
```

#### Paginated list
```graphql
{
  pokemons(first: 10) {
    nodes { name slug typeNames permalink }
    pageInfo { hasNextPage endCursor }
  }
}
```

#### Search by name
```graphql
{ pokemons(search: "char") { nodes { name } } }
```

#### Filter by type
```graphql
{ pokemons(pokemonType: "fire", first: 5) { nodes { name typeNames } } }
```

#### Cursor-based next page
```graphql
{ pokemons(first: 10, after: "<endCursor>") { nodes { name } pageInfo { hasNextPage endCursor } } }
```

Each Pokémon exposes a `slug` (e.g. `"bulbasaur"`) and a virtual `permalink` field (e.g. `"/pokemon/bulbasaur"`) for stable URL addressing. Pagination uses Relay-style cursors via the `first`/`after`/`last`/`before` arguments.

### Architecture
Data flow:
PokeAPI GraphQL
        ↓
GraphqlPokeApi::SeedGenerator
        ↓  ↓
FetchList  FetchDetails (concurrent threads, 50 at a time)
        ↓
db/seeds/pokemons.json
        ↓
rails db:seed → SQLite Database
        ↓
GraphQL API (graphql-ruby)
        ↓
Client consumption

### Seed pipeline (`lib/graphql_poke_api/`)
| Class | Role |
|---|---|
| `Client` | Net::HTTP wrapper for the external GraphQL API. Raises `RetriableError` on HTTP 429/5xx non-JSON responses so callers can distinguish transient failures from permanent ones. |
| `FetchList` | Paginates the full Pokémon list (100/page default). Skips entries with a nil name and logs a warning. |
| `FetchDetails` | Fetches details in parallel batches (50 concurrent by default). Retries up to 3 times with exponential backoff (2s → 4s → 8s) on transient API failures. Permanently failed Pokémon are collected and reported. |
| `RunLog` | Tracks and prints total declared / succeeded / failed summary. |
| `SeedGenerator` | Orchestrates the full pipeline. |

### Error handling & retries
The external PokeAPI occasionally returns non-JSON responses (e.g. Vercel `FUNCTION_INVOCATION_TIMEOUT` on HTTP 504) under load. The pipeline handles this automatically:

- **Retriable errors** (HTTP 429, 500, 502, 503, 504): retried up to 3 times per Pokémon with exponential backoff — 2s, 4s, 8s between attempts.
- **Permanent errors** (any other failure): logged immediately with the full raw response body and marked as failed.
- **Final failures**: collected and printed in the seed summary so you know exactly which Pokémon to investigate.

### Testing
RSpec is used for testing.

Run tests with:
bundle exec rspec

### API Documentation (Swagger)
Swagger UI is available via rswag:

http://localhost:3000/api-docs

It documents available API endpoints.

## Key Features
Import Pokémon from external GraphQL API with concurrent batching
Automatic retry with exponential backoff on transient API failures
Store structured Pokémon data in SQLite with slug and type_names columns
GraphQL API with Relay cursor pagination, name search, and type filtering
Slug-based permalink addressing (`pokemon(slug:)` query + virtual `permalink` field)
Swagger documentation for endpoints
Test coverage with RSpec

## System Requirements
Ruby 4.0.2
Rails 8.1.3
Bundler installed
SQLite3

## Notes
This project uses API-only Rails mode
No frontend is included
No background job queue required — seed pipeline runs synchronously via `rails runner`
Designed for simplicity and demonstration purposes