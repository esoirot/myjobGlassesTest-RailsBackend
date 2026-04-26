# 📘 Pokémon GraphQL API — Rails Project

This project is a **Rails API-only backend** that:
- Imports Pokémon data from an external GraphQL API  
- Stores it locally (SQLite)  
- Exposes it via its own **GraphQL API**  
- Supports **custom Pokémon instances, trainers, and rosters**

It includes:

External GraphQL data ingestion (PokeAPI) with retry/backoff
Concurrent seed pipeline (parallel HTTP fetching)
GraphQL API (graphql-ruby)
SQLite database
Test suite (RSpec)
API documentation (Swagger / rswag)
PokemonInstance CRUD with level-based stat growth and custom image uploads (Active Storage + Apollo Upload)

## Tech Stack
Ruby: 4.0.2
Rails: 8.1.3
Bundler
Database: SQLite3
API: GraphQL (graphql-ruby)
Testing: RSpec
Documentation: Swagger (rswag)
Jobs: Rails ActiveJob (async adapter)

## System Requirements
Ruby 4.0.2
Rails 8.1.3
Bundler
SQLite3

## Setup Instructions
1. Clone the repository
git clone https://github.com/esoirot/myjobGlassesTest-RailsBackend.git
cd myjobGlassesTest-RailsBackend

2. Install dependencies
bundle install

3. Setup database
rails db:create
rails db:migrate
rails db:seed

4. Run the server
rails server

API will be available at:
http://localhost:3000

Swagger available at :
http://localhost:3000/api-docs

## Run Tests
bundle exec rspec

## Run linter
bundle exec rubocop

## Run linter with autofix
bundle exec rubocop -A 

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

## Generate / Update Pokémon seed data
We can generate / update Pokémon seed data (fetch from external API)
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

Once `db/seeds/pokemons.json` is generated, load it:
rails db:seed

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

## PokémonInstance API

`PokemonInstance` represents a user-owned Pokémon. It can be linked to a `PokemonBase` (omit `pokemonBaseId` for a fully custom instance). Every field can also be set directly on the instance — own values always take priority over the linked PokemonBase.

### Fields
| Field | Type | Notes |
|---|---|---|
| `id` | ID | Relay global ID |
| `isCustom` | Boolean | `true` when no PokemonBase is linked (`pokemon_base_id` is nil) |
| `level` | Int | Default 1 |
| `exp` | Int | Default 0 |
| `nickname` | String | Display: stored value → "custom pokémon" (if artwork) → base/own name |
| `stats` | [PokemonStat] | Computed at current level using own stats if set, else base stats; `[]` when neither is available |
| `artworkUrl` | String | Custom upload → own `imageUrl` → base `imageUrl` → `/images/default.jpg` |
| `name` | String | Own value if set, else from PokemonBase; `null` when neither |
| `slug` | String | Own value if set, else from PokemonBase; `null` when neither |
| `pokeId` | Int | **Custom instances**: auto-assigned as `max(custom poke_ids) + 1` (starts at 1); any client-provided value is ignored. **Base-linked instances**: own value if set, else from PokemonBase |
| `height` | Int | Own value if set, else from PokemonBase; `null` when neither |
| `weight` | Int | Own value if set, else from PokemonBase; `null` when neither |
| `typeNames` | [String] | Own `typeNames` column (comma-separated) if non-empty, else from PokemonBase; `[]` when neither |
| `permalink` | String | `/pokemon/<slug>` using own slug first; `null` when no slug |

### Stat Growth Formula
```
stat = base_stat + floor((level-1) × (base_stat/50 + total_base_stats/100))
```
Applies to all instances that have stats (via own `stats` field or linked PokemonBase). At level 1, computed equals raw stats exactly. Individual Values (IVs) and Effort Values (EVs) are not implemented; they are documented as future extension points.

### Example queries

```graphql
# Create a real instance linked to a PokemonBase
mutation {
  createPokemonInstance(input: { pokemonBaseId: "<gid>", nickname: "Sparky", level: 5 }) {
    pokemonInstance { id isCustom nickname level stats { name baseStat } artworkUrl }
  }
}

# Create a fully custom instance with own fields (no base)
mutation {
  createPokemonInstance(input: {
    nickname: "Dragonite Jr"
    name: "Dragonite Jr"
    pokeId: 999
    height: 21
    weight: 2100
    imageUrl: "https://example.com/custom.png"
    typeNames: "dragon,flying"
    stats: [{ statName: "hp", baseStat: 91 }, { statName: "attack", baseStat: 134 }]
    types: [{ typeName: "dragon" }, { typeName: "flying" }]
  }) {
    pokemonInstance { id isCustom nickname name typeNames artworkUrl stats { name baseStat } }
  }
}

# Update own fields (overrides base values)
mutation {
  updatePokemonInstance(input: {
    id: "<gid>"
    name: "Renamed"
    imageUrl: "https://example.com/new.png"
    typeNames: "fire"
    stats: [{ statName: "hp", baseStat: 80 }]
  }) {
    pokemonInstance { name artworkUrl typeNames stats { name baseStat } }
  }
}

# Clear custom artwork and own imageUrl (artworkUrl falls back to base or default.jpg)
mutation {
  updatePokemonInstance(input: { id: "<gid>", clearCustomArtwork: true }) {
    pokemonInstance { artworkUrl }
  }
}

# List with filters and sorting (searches own name OR base name)
{
  pokemonInstances(search: "char", levelGt: 5, pokemonType: "fire", sortBy: LEVEL, sortDirection: DESC, first: 10) {
    nodes { id nickname level exp name typeNames stats { name baseStat } artworkUrl }
    pageInfo { hasNextPage endCursor }
  }
}

# Delete
mutation { deletePokemonInstance(input: { id: "<gid>" }) { success } }
```

### Custom artwork upload (Apollo Upload multipart)
```bash
curl http://localhost:3000/graphql \
  -F operations='{"query":"mutation($id:ID!,$image:Upload!){uploadPokemonInstanceArtwork(input:{id:$id,image:$image}){pokemonInstance{artworkUrl}}}","variables":{"id":"<gid>","image":null}}' \
  -F map='{"0":["variables.image"]}' \
  -F 0=@/path/to/image.png
```

> **Note on file validation**: `apollo_upload_server` (v2.1.8) wraps uploaded files in `Wrappers::UploadedFile`, a `DelegateClass` of `ActionDispatch::Http::UploadedFile` — not a subclass — so `is_a?(ActionDispatch::Http::UploadedFile)` returns `false` for it. The mutation validates with `respond_to?(:tempfile)` (duck typing) to accept both the real class and the gem wrapper.

Replace `public/images/default.jpg` with the actual fallback image before deploying.

## Trainer & Roster API

`Trainer` represents a Pokémon trainer. Each Trainer owns exactly one `Roster`, which is auto-created on trainer creation and holds up to 6 `PokemonInstance` members. A `PokemonInstance` can belong to at most one Roster.

### Trainer fields
| Field | Type | Notes |
|---|---|---|
| `id` | ID | Relay global ID |
| `name` | String | Required |
| `imageUrl` | String | `null` when no profile image is attached |
| `roster` | Roster | Always present (auto-created) |

### Roster fields
| Field | Type | Notes |
|---|---|---|
| `id` | ID | Relay global ID |
| `trainer` | Trainer | Owner |
| `pokemonInstances` | [PokemonInstance] | Current team members (max 6) |
| `memberCount` | Int | Live count of current members |

### Example queries

```graphql
# List trainers with search and sorting
{
  trainers(first: 10, search: "Ash", sortBy: NAME, sortDirection: ASC) {
    nodes { id name imageUrl roster { id memberCount pokemonInstances { id nickname } } }
    pageInfo { hasNextPage endCursor }
  }
}

# Fetch a single trainer
{ trainer(id: "<gid>") { id name imageUrl roster { id memberCount pokemonInstances { id nickname level artworkUrl } } } }
```

### Example mutations

```graphql
# Create a trainer (roster is auto-created)
mutation {
  createTrainer(input: { name: "Ash Ketchum" }) {
    trainer { id name roster { id memberCount } }
  }
}

# Update trainer name
mutation {
  updateTrainer(input: { id: "<gid>", name: "Gary Oak" }) {
    trainer { id name }
  }
}

# Delete trainer (cascade-deletes roster; roster_id on member instances is set to null)
mutation { deleteTrainer(input: { id: "<gid>" }) { success } }

# Add a PokémonInstance to the roster (max 6; instance can be in only one roster)
mutation {
  addPokemonToRoster(input: { rosterId: "<roster-gid>", pokemonInstanceId: "<instance-gid>" }) {
    roster { id memberCount pokemonInstances { id nickname } }
  }
}

# Remove a PokémonInstance from the roster
mutation {
  removePokemonFromRoster(input: { rosterId: "<roster-gid>", pokemonInstanceId: "<instance-gid>" }) {
    roster { id memberCount }
  }
}
```

### Trainer profile image upload (Apollo Upload multipart)
```bash
curl http://localhost:3000/graphql \
  -F operations='{"query":"mutation($id:ID!,$image:Upload!){uploadTrainerImage(input:{id:$id,image:$image}){trainer{id name imageUrl}}}","variables":{"id":"<gid>","image":null}}' \
  -F map='{"0":["variables.image"]}' \
  -F 0=@/path/to/photo.jpg
```

## Key Features
- Import Pokémon from external GraphQL API with concurrent batching
- Automatic retry with exponential backoff on transient API failures
- Store structured Pokémon data in SQLite with slug and type_names columns
- GraphQL API with Relay cursor pagination, name search, and type filtering
- Slug-based permalink addressing (`pokemon(slug:)` query + virtual `permalink` field)
- PokémonInstance CRUD with level-based stat growth, nickname logic, and custom artwork upload
- Trainer & Roster CRUD — team management with a max-6 member limit, profile image upload
- Swagger documentation for endpoints
- Test coverage with RSpec

## Notes
This project uses API-only Rails mode
No frontend is included
No background job queue required — seed pipeline runs synchronously via `rails runner`
Designed for simplicity and demonstration purposes