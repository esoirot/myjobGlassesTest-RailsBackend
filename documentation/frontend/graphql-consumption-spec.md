# React Frontend — GraphQL Consumption Spec

## Endpoint

| Property | Value |
|----------|-------|
| URL | `http://localhost:3000/graphql` |
| Method | `POST` |
| Content-Type | `application/json` |

All queries and mutations are sent to this single endpoint. There are no REST routes.

## Authentication

**There is no authentication and there will never be any.** The API is fully public. No tokens, no headers, no sessions. Every request is anonymous.

---

## Schema

### Queries

#### `pokemon(slug: String!): PokemonBase`

Returns a single Pokémon by its slug, or `null` if not found.

```graphql
query GetPokemon($slug: String!) {
  pokemon(slug: $slug) {
    id
    pokeId
    name
    slug
    weight
    height
    imageUrl
    permalink
    typeNames
    stats {
      name
      baseStat
    }
  }
}
```

#### `pokemons(...): PokemonBaseConnection`

Returns a Relay cursor-paginated list. Default order is `pokeId ASC`; use `sortBy` / `sortDirection` to change it.

```graphql
query ListPokemons(
  $first: Int
  $after: String
  $last: Int
  $before: String
  $search: String
  $pokemonType: String
  $pokeIdGt: Int
  $pokeIdLt: Int
  $pokeIdEq: Int
  $sortBy: PokemonSortField
  $sortDirection: SortDirection
) {
  pokemons(
    first: $first
    after: $after
    last: $last
    before: $before
    search: $search
    pokemonType: $pokemonType
    pokeIdGt: $pokeIdGt
    pokeIdLt: $pokeIdLt
    pokeIdEq: $pokeIdEq
    sortBy: $sortBy
    sortDirection: $sortDirection
  ) {
    nodes {
      id
      pokeId
      name
      slug
      weight
      height
      imageUrl
      permalink
      typeNames
    }
    pageInfo {
      hasNextPage
      hasPreviousPage
      endCursor
      startCursor
    }
  }
}
```

Arguments:

| Argument | Type | Description |
|---|---|---|
| `first` | `Int` | Records to fetch (forward pagination) |
| `after` | `String` | Cursor — start after this position |
| `last` | `Int` | Records to fetch (backward pagination) |
| `before` | `String` | Cursor — fetch before this position |
| `search` | `String` | Case-insensitive substring match on `name` |
| `pokemonType` | `String` | Filter by type, e.g. `"fire"`, `"water"` |
| `pokeIdGt` | `Int` | Only Pokémon with pokeId **greater than** this value |
| `pokeIdLt` | `Int` | Only Pokémon with pokeId **less than** this value |
| `sortBy` | `PokemonSortField` | Field to sort by (see enum below) |
| `sortDirection` | `SortDirection` | `ASC` (default) or `DESC` |

`PokemonSortField` enum values: `POKE_ID`, `NAME`, `WEIGHT`, `HEIGHT`, `STAT_HP`, `STAT_ATTACK`, `STAT_DEFENSE`, `STAT_SPECIAL_ATTACK`, `STAT_SPECIAL_DEFENSE`, `STAT_SPEED`

---

### Types

#### `PokemonBase`

| Field | GraphQL type | Description |
|---|---|---|
| `id` | `ID!` | Relay global ID (base64-encoded) |
| `pokeId` | `Int!` | Numeric ID from PokeAPI |
| `name` | `String!` | Lowercase name, e.g. `"bulbasaur"` |
| `slug` | `String!` | URL-safe identifier, identical to `name` |
| `weight` | `Int!` | Weight in hectograms |
| `height` | `Int!` | Height in decimetres |
| `imageUrl` | `String!` | CDN artwork URL |
| `permalink` | `String!` | Virtual path: `"/pokemon/<slug>"` |
| `typeNames` | `[String!]!` | e.g. `["grass", "poison"]` |
| `stats` | `[PokemonStat!]!` | Array of stat objects |

#### `PokemonStat`

| Field | GraphQL type | Description |
|---|---|---|
| `name` | `String!` | Stat name, e.g. `"speed"`, `"attack"` |
| `baseStat` | `Int!` | Base stat value |

#### `PokemonBaseConnection` (Relay)

| Field | Type | Description |
|---|---|---|
| `nodes` | `[PokemonBase!]!` | Current page of results |
| `pageInfo` | `PageInfo!` | Cursor info for pagination |

#### `PageInfo`

| Field | Type |
|---|---|
| `hasNextPage` | `Boolean!` |
| `hasPreviousPage` | `Boolean!` |
| `endCursor` | `String` |
| `startCursor` | `String` |

---

## How the Frontend Consumes It

1. **Single entry point** — every request is a `POST` to `/graphql` with a JSON body `{ query, variables }`.
2. **Pagination** — use `first` + `after` for forward pagination. Pass `pageInfo.endCursor` as `after` to load the next page. Reset `after` to `null` when any filter or sort argument changes.
3. **Detail pages** — route on `permalink` (e.g. `/pokemon/bulbasaur`), extract the slug from the URL, and call `pokemon(slug: $slug)`.
4. **Filtering** — `search`, `pokemonType`, `pokeIdGt`, and `pokeIdLt` compose freely with each other and with pagination. For example, pass both `pokeIdGt: 1` and `pokeIdLt: 152` to fetch only Generation 1 Pokémon.
5. **Sorting** — pass `sortBy` (a `PokemonSortField` enum value) and optionally `sortDirection` (`ASC` or `DESC`, default `ASC`). Sorting by a stat field (e.g. `STAT_HP`) orders by that Pokémon's base stat value for that stat.
6. **No auth headers** — requests carry no `Authorization` header and no cookies.

---

## PokemonInstance

### Queries

#### `pokemonInstance(id: ID!): PokemonInstance`

```graphql
query GetInstance($id: ID!) {
  pokemonInstance(id: $id) {
    id
    isCustom
    nickname
    level
    exp
    name
    slug
    pokeId
    height
    weight
    artworkUrl
    permalink
    typeNames
    totalStats
    stats { name baseStat }
  }
}
```

#### `pokemonInstances(...): PokemonInstanceConnection`

```graphql
query ListInstances(
  $first: Int
  $after: String
  $search: String
  $nickname: String
  $pokemonType: String
  $pokeIdGt: Int
  $pokeIdLt: Int
  $levelGt: Int
  $levelLt: Int
  $notInAnyRoster: Boolean
  $sortBy: PokemonInstanceSortField
  $sortDirection: SortDirection
) {
  pokemonInstances(
    first: $first
    after: $after
    search: $search
    nickname: $nickname
    pokemonType: $pokemonType
    pokeIdGt: $pokeIdGt
    pokeIdLt: $pokeIdLt
    levelGt: $levelGt
    levelLt: $levelLt
    notInAnyRoster: $notInAnyRoster
    sortBy: $sortBy
    sortDirection: $sortDirection
  ) {
    nodes {
      id isCustom nickname level exp
      name slug pokeId height weight
      artworkUrl typeNames permalink totalStats
      stats { name baseStat }
    }
    pageInfo { hasNextPage hasPreviousPage endCursor startCursor }
  }
}
```

Arguments:

| Argument | Type | Description |
|---|---|---|
| `search` | `String` | Substring match on instance's own `name` OR linked base `name` |
| `nickname` | `String` | Substring match on stored `nickname` |
| `pokemonType` | `String` | Filter by type (own `typeNames` column, or base `type_names`) |
| `pokeIdGt` / `pokeIdLt` | `Int` | Filter by Pokédex ID (own or base) |
| `levelGt` / `levelLt` | `Int` | Filter by instance level |
| `notInAnyRoster` | `Boolean` | When `true`, return only instances not assigned to any roster |
| `sortBy` | `PokemonInstanceSortField` | See enum below |
| `sortDirection` | `SortDirection` | `ASC` (default) or `DESC` |

`PokemonInstanceSortField` enum: `POKE_ID` · `NAME` · `WEIGHT` · `HEIGHT` · `STAT_HP` · `STAT_ATTACK` · `STAT_DEFENSE` · `STAT_SPECIAL_ATTACK` · `STAT_SPECIAL_DEFENSE` · `STAT_SPEED` · `LEVEL` · `NICKNAME` · `EXP`

### Types

#### `PokemonInstance`

| Field | GraphQL type | Resolution |
|---|---|---|
| `id` | `ID!` | Relay global ID |
| `isCustom` | `Boolean!` | `true` when no PokemonBase linked |
| `level` | `Int!` | Own column |
| `exp` | `Int!` | Own column |
| `nickname` | `String!` | Stored value → `"custom pokémon"` (if artwork) → name fallback |
| `stats` | `[PokemonStat!]!` | Level-scaled: own stats > base stats > `[]` |
| `totalStats` | `Int!` | Sum of all level-scaled `baseStat` values; `0` when no stats |
| `artworkUrl` | `String!` | Custom upload → own `imageUrl` → base `imageUrl` → `/images/default.jpg` |
| `name` | `String` | Own column → base → `null` |
| `slug` | `String` | Own column → base → `null` |
| `pokeId` | `Int` | Own column → base → `null` |
| `height` | `Int` | Own column → base → `null` |
| `weight` | `Int` | Own column → base → `null` |
| `typeNames` | `[String!]!` | Own column → base → `[]` |
| `permalink` | `String` | `/pokemon/<slug>` → `null` |

### Mutations

#### `createPokemonInstance`

```graphql
mutation CreateInstance(
  $pokemonBaseId: ID
  $nickname: String
  $level: Int
  $exp: Int
  $name: String
  $slug: String
  $pokeId: Int
  $height: Int
  $weight: Int
  $imageUrl: String
  $typeNames: String
  $stats: [StatInput!]
  $types: [TypeInput!]
) {
  createPokemonInstance(input: {
    pokemonBaseId: $pokemonBaseId
    nickname: $nickname
    level: $level
    exp: $exp
    name: $name
    slug: $slug
    pokeId: $pokeId
    height: $height
    weight: $weight
    imageUrl: $imageUrl
    typeNames: $typeNames
    stats: $stats
    types: $types
  }) {
    pokemonInstance {
      id isCustom nickname level exp
      name pokeId height weight artworkUrl typeNames
      stats { name baseStat }
    }
  }
}
```

`StatInput`: `{ statName: String!, baseStat: Int! }`
`TypeInput`: `{ typeName: String! }`

#### `updatePokemonInstance`

Same arguments as `createPokemonInstance` except `pokemonBaseId` is replaced by `id: ID!`. All fields except `id` are optional — only supplied fields are changed. Additionally accepts `clearCustomArtwork: Boolean` — when `true`, purges the attached artwork and sets `imageUrl` to `null`, forcing `artworkUrl` to fall back to the base or `default.jpg`.

```graphql
mutation UpdateInstance(
  $id: ID!
  $nickname: String
  $level: Int
  $exp: Int
  $name: String
  $slug: String
  $pokeId: Int
  $height: Int
  $weight: Int
  $imageUrl: String
  $typeNames: String
  $stats: [StatInput!]
  $types: [TypeInput!]
  $clearCustomArtwork: Boolean
) {
  updatePokemonInstance(input: {
    id: $id
    nickname: $nickname
    level: $level
    exp: $exp
    name: $name
    slug: $slug
    pokeId: $pokeId
    height: $height
    weight: $weight
    imageUrl: $imageUrl
    typeNames: $typeNames
    stats: $stats
    types: $types
    clearCustomArtwork: $clearCustomArtwork
  }) {
    pokemonInstance {
      id isCustom nickname level exp
      name pokeId height weight artworkUrl typeNames totalStats
      stats { name baseStat }
    }
  }
}
```

#### `deletePokemonInstance`

```graphql
mutation DeleteInstance($id: ID!) {
  deletePokemonInstance(input: { id: $id }) { success }
}
```

#### `uploadPokemonInstanceArtwork` (multipart)

```graphql
mutation UploadArtwork($id: ID!, $image: Upload!) {
  uploadPokemonInstanceArtwork(input: { id: $id, image: $image }) {
    pokemonInstance { artworkUrl nickname }
  }
}
```

Send as `multipart/form-data` using the Apollo Upload spec (see swagger `/graphql#upload` entry).

---

## Trainer

A `Trainer` has a name, an optional profile image, and exactly one `Roster` (auto-created on trainer creation). The roster holds up to 6 `PokemonInstance` members.

### Queries

#### `trainer(id: ID!): Trainer`

Returns a single Trainer by Relay global ID, or `null` if not found.

```graphql
query GetTrainer($id: ID!) {
  trainer(id: $id) {
    id
    name
    imageUrl
    totalRosterStats
    roster {
      id
      memberCount
      pokemonInstances {
        id nickname level artworkUrl totalStats
      }
    }
  }
}
```

#### `trainers(...): TrainerConnection`

Relay cursor-paginated list. Default order is `ID ASC`.

```graphql
query ListTrainers(
  $first: Int
  $after: String
  $search: String
  $sortBy: TrainerSortField
  $sortDirection: SortDirection
) {
  trainers(
    first: $first
    after: $after
    search: $search
    sortBy: $sortBy
    sortDirection: $sortDirection
  ) {
    nodes {
      id
      name
      imageUrl
      totalRosterStats
      roster { memberCount }
    }
    pageInfo { hasNextPage hasPreviousPage endCursor startCursor }
  }
}
```

Arguments:

| Argument | Type | Description |
|---|---|---|
| `first` / `after` / `last` / `before` | pagination | Relay cursor pagination |
| `search` | `String` | Case-insensitive substring match on trainer name |
| `sortBy` | `TrainerSortField` | `ID` or `NAME` (default: `ID`) |
| `sortDirection` | `SortDirection` | `ASC` (default) or `DESC` |

`TrainerSortField` enum values: `ID`, `NAME`

#### `topTrainers(limit: Int): [Trainer!]!`

Returns trainers ranked by `totalRosterStats` descending (highest total first). Not paginated — returns a plain array.

```graphql
query TopTrainers($limit: Int) {
  topTrainers(limit: $limit) {
    id
    name
    imageUrl
    totalRosterStats
    roster {
      memberCount
      pokemonInstances {
        id nickname level totalStats artworkUrl
      }
    }
  }
}
```

### Types

#### `Trainer`

| Field | GraphQL type | Description |
|---|---|---|
| `id` | `ID!` | Relay global ID |
| `name` | `String!` | Trainer name |
| `imageUrl` | `String` | Active Storage blob URL; `null` when no image attached |
| `roster` | `Roster!` | The trainer's team |
| `totalRosterStats` | `Int!` | Sum of all roster members' level-scaled `totalStats`; `0` for empty roster |

#### `Roster`

| Field | GraphQL type | Description |
|---|---|---|
| `id` | `ID!` | Relay global ID |
| `trainer` | `Trainer!` | Owning trainer |
| `pokemonInstances` | `[PokemonInstance!]!` | Current members (plain list, max 6) |
| `memberCount` | `Int!` | Number of current members (0–6) |

### Mutations

#### `createTrainer`

```graphql
mutation CreateTrainer($name: String!, $image: Upload) {
  createTrainer(input: { name: $name, image: $image }) {
    trainer {
      id name imageUrl
      roster { id memberCount }
    }
  }
}
```

| Argument | Type | Required | Description |
|---|---|---|---|
| `name` | `String` | yes | Trainer name |
| `image` | `Upload` | no | Profile image (multipart) |

The roster is auto-created in the same DB transaction — it will always be present on the returned trainer.

#### `updateTrainer`

```graphql
mutation UpdateTrainer($id: ID!, $name: String, $clearImage: Boolean) {
  updateTrainer(input: { id: $id, name: $name, clearImage: $clearImage }) {
    trainer {
      id name imageUrl
    }
  }
}
```

| Argument | Type | Required | Description |
|---|---|---|---|
| `id` | `ID!` | yes | Relay global ID of the Trainer |
| `name` | `String` | no | New trainer name (unchanged if omitted) |
| `clearImage` | `Boolean` | no | When `true`, purges the attached profile image |

#### `deleteTrainer`

```graphql
mutation DeleteTrainer($id: ID!) {
  deleteTrainer(input: { id: $id }) { success }
}
```

Cascade-destroys the Roster. Roster members have `roster_id` set to `NULL` (instances are not deleted).

#### `uploadTrainerImage` (multipart)

Attaches or replaces the trainer's profile image.

```graphql
mutation UploadTrainerImage($id: ID!, $image: Upload!) {
  uploadTrainerImage(input: { id: $id, image: $image }) {
    trainer { id imageUrl }
  }
}
```

```bash
curl http://localhost:3000/graphql \
  -F operations='{"query":"mutation($id:ID!,$image:Upload!){uploadTrainerImage(input:{id:$id,image:$image}){trainer{imageUrl}}}","variables":{"id":"<gid>","image":null}}' \
  -F map='{"0":["variables.image"]}' \
  -F 0=@/path/to/photo.jpg
```

---

## Roster Mutations

#### `addPokemonToRoster`

Adds a `PokemonInstance` to a Roster. Raises if the roster already has 6 members or if the instance already belongs to another roster.

```graphql
mutation AddPokemon($rosterId: ID!, $pokemonInstanceId: ID!) {
  addPokemonToRoster(input: { rosterId: $rosterId, pokemonInstanceId: $pokemonInstanceId }) {
    roster {
      id memberCount
      pokemonInstances { id nickname level totalStats artworkUrl }
    }
  }
}
```

#### `removePokemonFromRoster`

Removes a `PokemonInstance` from a Roster (sets `roster_id` to `null` — does not delete the instance). Raises if the instance is not a member of the given roster.

```graphql
mutation RemovePokemon($rosterId: ID!, $pokemonInstanceId: ID!) {
  removePokemonFromRoster(input: { rosterId: $rosterId, pokemonInstanceId: $pokemonInstanceId }) {
    roster {
      id memberCount
      pokemonInstances { id nickname level totalStats artworkUrl }
    }
  }
}
```

---

## REST Endpoint

### `GET /api/v1/trainers/top_stats`

CSV export of all trainers ranked by total roster stats.

| Property | Value |
|---|---|
| URL | `http://localhost:3000/api/v1/trainers/top_stats` |
| Method | `GET` |
| Query param | `limit` (optional integer) — cap number of trainers returned |
| Response type | `text/csv` |
| Disposition | `attachment; filename="best-trainers.csv"` |

CSV columns: `Trainer`, `Trainer Total Stats`, `Pokémon Name`, `Nickname`, `Level`, `Pokémon Stats Sum`

One row per roster member per trainer. Trainers with an empty roster emit a single row with nil Pokémon columns. Nickname follows the same display logic as `PokemonInstance#nickname`.

```
GET /api/v1/trainers/top_stats?limit=10
```

---