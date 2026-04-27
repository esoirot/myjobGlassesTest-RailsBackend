# Pokémon GraphQL API — Rails Backend

A **Rails 8.1 API-only backend** that imports Pokémon data from an external GraphQL API, stores it locally, and exposes it via its own GraphQL API with full trainer and roster management.

## Features

- External GraphQL data ingestion (PokeAPI) with concurrent fetching and retry/backoff
- GraphQL API (graphql-ruby) with Relay cursor pagination, search, filtering, and sorting
- PokémonInstance CRUD — level-based stat growth, custom image uploads (Active Storage + Apollo Upload)
- Trainer & Roster management — team of up to 6, profile image upload
- REST endpoint — CSV export of top trainers by roster stats
- Test suite (RSpec) and API documentation (Swagger / rswag)

## Tech Stack

| Layer | Technology |
|---|---|
| Language | Ruby 4.0.2 |
| Framework | Rails 8.1.3 |
| Database | SQLite3 |
| API | GraphQL (graphql-ruby) |
| File uploads | Active Storage + Apollo Upload |
| Testing | RSpec |
| Documentation | Swagger (rswag) |

## System Requirements

- Ruby 4.0.2
- Bundler
- SQLite3

## Project Setup

### 1. Clone the repository

```bash
git clone https://github.com/esoirot/myjobGlassesTest-RailsBackend.git
cd myjobGlassesTest-RailsBackend
```

### 2. Install dependencies

```bash
bundle install
```

### 3. Set up the database

```bash
rails db:create db:migrate
```

### 4. Seed the database

The seed file (`db/seeds/pokemons.json`) is committed to the repo. Run:

```bash
rails db:seed
```

> **Want fresher data?** Re-fetch from the external PokeAPI first (see [Generate / Update Pokémon seed data](#generate--update-pokémon-seed-data)), then run `rails db:seed`.

### 5. Start the server

```bash
rails server
```

| Endpoint | URL |
|---|---|
| GraphQL | http://localhost:3000/graphql |
| Swagger UI | http://localhost:3000/api-docs |
| CSV export | http://localhost:3000/api/v1/trainers/top_stats |

---

## Development

### Run tests

```bash
bundle exec rspec                                       # full suite
bundle exec rspec spec/path/to/file_spec.rb             # single file
bundle exec rspec spec/path/to/file_spec.rb:42          # single example
```

### Lint

```bash
bundle exec rubocop        # check
bundle exec rubocop -a     # auto-fix safe offenses
```

---

## Generate / Update Pokémon Seed Data

Fetches all Pokémon from the public GraphQL PokeAPI and writes them to `db/seeds/pokemons.json`, then load with `rails db:seed`.

```bash
# Default: 100 per list page, 50 concurrent detail requests
rails runner 'GraphqlPokeApi::SeedGenerator.generate!'

# Custom batch sizes
rails runner 'GraphqlPokeApi::SeedGenerator.generate!(list_limit: 50, detail_batch_size: 25)'
```

Sample output:

```
[FetchList] Page 1 | offset=0 limit=100 | fetched=100/1302
...
[FetchDetails] Batch 1/27 | 50 concurrent requests...
[FetchDetails] Batch 1/27 done | ok=50 failed=0
[FetchDetails] retrying "torterra" (attempt 1/3, wait 2s) — HTTP 504
...
[PokeAPI] === Seed Summary ===
[PokeAPI]   Total declared by API : 1302
[PokeAPI]   Successfully fetched  : 1298
[PokeAPI]   Failed                : 4
[PokeAPI]   Failed names          : ["missingno", ...]
```

### Error handling & retries

The external API occasionally returns non-JSON responses under load. The pipeline handles this automatically:

- **Retriable errors** (HTTP 429, 500, 502, 503, 504) — retried up to 3 times per Pokémon with exponential backoff: 2s → 4s → 8s
- **Permanent errors** — logged immediately with the raw response body and marked as failed
- **Final failures** — printed in the seed summary so you know exactly which Pokémon to investigate

---

## Architecture

```
PokeAPI GraphQL
      ↓
GraphqlPokeApi::SeedGenerator
      ↓              ↓
  FetchList     FetchDetails (concurrent threads, 50 at a time)
      ↓
db/seeds/pokemons.json
      ↓
rails db:seed → SQLite Database
      ↓
GraphQL API (graphql-ruby)
      ↓
Client consumption
```

### Seed pipeline (`lib/graphql_poke_api/`)

| Class | Role |
|---|---|
| `Client` | Net::HTTP wrapper. Raises `RetriableError` on HTTP 429/5xx non-JSON responses. |
| `FetchList` | Paginates the full Pokémon list (100/page default). |
| `FetchDetails` | Fetches details in parallel batches (50 concurrent). Retries with exponential backoff. |
| `RunLog` | Tracks and prints the seed summary. |
| `SeedGenerator` | Orchestrates the full pipeline. Entry point: `SeedGenerator.generate!` |

---

## API Overview

### GraphQL — `POST /graphql`

#### Fetch a single Pokémon

```graphql
{
  pokemon(slug: "bulbasaur") {
    pokeId name slug weight imageUrl permalink
    typeNames
    stats { name baseStat }
  }
}
```

#### Paginated list with filters

```graphql
{
  pokemons(first: 10, pokemonType: "fire", sortBy: POKE_ID, sortDirection: ASC) {
    nodes { name slug typeNames permalink }
    pageInfo { hasNextPage endCursor }
  }
}
```

#### Next page (cursor-based)

```graphql
{
  pokemons(first: 10, after: "<endCursor>") {
    nodes { name }
    pageInfo { hasNextPage endCursor }
  }
}
```

---

## PokémonInstance API

A `PokemonInstance` is a user-owned Pokémon. It can be linked to a `PokemonBase` (omit `pokemonBaseId` for a fully custom instance). Own fields always take priority over the linked PokemonBase.

### Fields

| Field | Type | Notes |
|---|---|---|
| `id` | ID | Relay global ID |
| `isCustom` | Boolean | `true` when no PokemonBase is linked |
| `level` | Int | Default 1 |
| `exp` | Int | Default 0 |
| `nickname` | String | Stored value → `"custom pokémon"` (if artwork attached) → base/own name |
| `stats` | [PokemonStat] | Level-scaled via growth formula; falls back to base stats; `[]` when neither is available |
| `rawStats` | [PokemonStat] | Raw stored base stats before level scaling — same as input `stats`; use for edit-form pre-fill |
| `artworkUrl` | String | Custom upload → own `imageUrl` → base `imageUrl` → `/images/default.jpg` |
| `name` | String | Own value if set, else from PokemonBase |
| `slug` | String | Own value if set, else from PokemonBase |
| `pokeId` | Int | Custom instances: auto-assigned, client value ignored. Base-linked: own value → base value |
| `height` | Int | Own value if set, else from PokemonBase |
| `weight` | Int | Own value if set, else from PokemonBase |
| `typeNames` | [String] | Own column if non-empty, else from PokemonBase; `[]` when neither |
| `permalink` | String | `/pokemon/<slug>` |

### Stat growth formula

```
stat = base_stat + floor((level - 1) × (base_stat / 50 + total_base_stats / 100))
```

At level 1, computed stats equal raw base stats exactly. IVs and EVs are not implemented.

### Example mutations

```graphql
# Create an instance linked to a PokemonBase
mutation {
  createPokemonInstance(input: { pokemonBaseId: "<gid>", nickname: "Sparky", level: 5 }) {
    pokemonInstance { id isCustom nickname level stats { name baseStat } artworkUrl }
  }
}

# Create a fully custom instance (no base)
mutation {
  createPokemonInstance(input: {
    nickname: "Dragonite Jr"
    name: "Dragonite Jr"
    height: 21
    weight: 2100
    typeNames: "dragon,flying"
    stats: [{ statName: "hp", baseStat: 91 }, { statName: "attack", baseStat: 134 }]
  }) {
    pokemonInstance { id isCustom nickname name typeNames stats { name baseStat } }
  }
}

# Update own fields
mutation {
  updatePokemonInstance(input: { id: "<gid>", name: "Renamed", typeNames: "fire" }) {
    pokemonInstance { name typeNames }
  }
}

# Clear custom artwork (artworkUrl falls back to base or default.jpg)
mutation {
  updatePokemonInstance(input: { id: "<gid>", clearCustomArtwork: true }) {
    pokemonInstance { artworkUrl }
  }
}

# List with filters and sorting
{
  pokemonInstances(search: "char", levelGt: 5, pokemonType: "fire", sortBy: LEVEL, sortDirection: DESC, first: 10) {
    nodes { id nickname level name typeNames stats { name baseStat } artworkUrl }
    pageInfo { hasNextPage endCursor }
  }
}

# Delete
mutation { deletePokemonInstance(input: { id: "<gid>" }) { success } }
```

### Custom artwork upload

```bash
curl http://localhost:3000/graphql \
  -F operations='{"query":"mutation($id:ID!,$image:Upload!){uploadPokemonInstanceArtwork(input:{id:$id,image:$image}){pokemonInstance{artworkUrl}}}","variables":{"id":"<gid>","image":null}}' \
  -F map='{"0":["variables.image"]}' \
  -F 0=@/path/to/image.png
```

---

## Trainer & Roster API

Each `Trainer` owns exactly one `Roster` (auto-created on trainer creation) holding up to 6 `PokemonInstance` members. A `PokemonInstance` can belong to at most one Roster.

### Trainer fields

| Field | Type | Notes |
|---|---|---|
| `id` | ID | Relay global ID |
| `name` | String | Required |
| `imageUrl` | String | `null` when no profile image attached |
| `roster` | Roster | Always present |
| `totalRosterStats` | Int | Sum of all roster members' total stats |

### Roster fields

| Field | Type | Notes |
|---|---|---|
| `id` | ID | Relay global ID |
| `trainer` | Trainer | Owner |
| `pokemonInstances` | [PokemonInstance] | Current team (max 6) |
| `memberCount` | Int | Live count |

### Example queries & mutations

```graphql
# List trainers
{
  trainers(first: 10, search: "Ash", sortBy: NAME, sortDirection: ASC) {
    nodes { id name imageUrl roster { id memberCount pokemonInstances { id nickname } } }
    pageInfo { hasNextPage endCursor }
  }
}

# Fetch single trainer
{ trainer(id: "<gid>") { id name imageUrl roster { memberCount pokemonInstances { nickname level } } } }

# Top trainers by roster stats
{ topTrainers(limit: 10) { id name totalRosterStats roster { memberCount } } }

# Create trainer (roster auto-created)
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

# Delete trainer (cascade-deletes roster; roster_id on members set to null)
mutation { deleteTrainer(input: { id: "<gid>" }) { success } }

# Add a Pokémon to the roster (max 6)
mutation {
  addPokemonToRoster(input: { rosterId: "<roster-gid>", pokemonInstanceId: "<instance-gid>" }) {
    roster { id memberCount pokemonInstances { id nickname } }
  }
}

# Remove a Pokémon from the roster
mutation {
  removePokemonFromRoster(input: { rosterId: "<roster-gid>", pokemonInstanceId: "<instance-gid>" }) {
    roster { id memberCount }
  }
}
```

### Trainer profile image upload

```bash
curl http://localhost:3000/graphql \
  -F operations='{"query":"mutation($id:ID!,$image:Upload!){uploadTrainerImage(input:{id:$id,image:$image}){trainer{id name imageUrl}}}","variables":{"id":"<gid>","image":null}}' \
  -F map='{"0":["variables.image"]}' \
  -F 0=@/path/to/photo.jpg
```

---

## REST API

### `GET /api/v1/trainers/top_stats`

CSV export of trainers ranked by total roster stats.

| Query param | Type | Description |
|---|---|---|
| `limit` | Integer (optional) | Cap the number of trainers returned |

**Response**: `Content-Type: text/csv`, `Content-Disposition: attachment; filename="best-trainers.csv"`

Columns: `Trainer`, `Trainer Total Stats`, `Pokémon Name`, `Nickname`, `Level`, `Pokémon Stats Sum`

---

## N+1 Query Prevention

### Why not `GraphQL::Dataloader`?

graphql-ruby ships with `GraphQL::Dataloader`, a lazy-batching system where each field resolver declares which objects it needs and the runtime coalesces those requests before executing them. To use it you write a `Source` class per association, then call `dataloader.with(MySource).load(id)` inside every field that touches a related record. It pays off when queries are deeply nested and the client selects fields unpredictably — you only load what was actually requested.

This codebase has a different shape:

- List resolvers always return a bounded page (Relay cursor pagination), so the full association set needed for that page is known at resolver time.
- Filter and sort scopes already add `LEFT JOIN pokemon_bases` to the query, so a separate per-object base lookup would be redundant.
- Active Storage requires loading both the attachment record and the blob record to generate a URL — batching that across two hops in a Source class adds complexity with little gain.

Writing Source classes for every association (PokemonBase, Roster, PokemonInstances per roster, attachment + blob) would produce more code than it replaces and would still need to be kept in sync with the preload chains whenever a new association is added.

### What we do instead

**Resolver-level `preload` / `includes`** — each list resolver loads the full association chain for the page in one pass before any field resolvers run:

| Resolver | Preloaded associations |
|---|---|
| `pokemon_instances` | `:pokemon_base`, `custom_artwork_attachment: :blob` |
| `trainers` | `image_attachment: :blob`, `roster: { pokemon_instances: [:pokemon_base, custom_artwork_attachment: :blob] }` |
| `top_trainers` | same as `trainers` (via `includes`, sorted in Ruby) |
| REST `top_stats` | same as `top_trainers` |

`preload` is used instead of `includes` on `pokemon_instances` and `trainers` to avoid conflicts with the `LEFT JOIN`s already added by filter scopes (`includes` with an existing join triggers a single mega-query that can produce wrong counts). `preload` always issues separate `IN (...)` batches regardless of existing joins.

**SQL-level fallback logic** — scopes and `apply_sort` use `COALESCE(pokemon_instances.col, pokemon_bases.col)` so own-field-first priority is resolved in a single query rather than per-object in Ruby.

N+1 regression tests live in `spec/graphql/query_type_spec.rb` under `"N+1 query prevention"` and assert fixed query-count ceilings for multi-record scenarios using the `QueryCounter` helper in `spec/support/query_counter.rb`.

---

## Notes

- API-only Rails mode — no frontend included
- No background job queue required — seed pipeline runs synchronously via `rails runner`
- Replace `public/images/default.jpg` with an actual fallback image before deploying
