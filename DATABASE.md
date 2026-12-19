# Database reference

```mermaid
erDiagram
  AUTH_USERS ||--o| PROFILES : owns
  CRICKET_MATCHES ||--o{ MATCH_LINES : records
  CRICKET_PLAYERS ||--o{ MATCH_LINES : appears
  CRICKET_PLAYERS ||--o| PLAYER_ASSETS : illustrates
```

cricket_matches stores the Cricsheet document and summary columns keyed by numeric match ID. cricket_players stores source IDs, display fields, team history and format coverage. match_lines stores one player per match and skips super-over deliveries. The rankings RPC aggregates those small rows, optionally filtering by format, event and season. data_coverage reports completeness. refresh_directory is a server-only SQL function.

profiles stores one JSON settings document per authenticated user, including favorite names, search terms, recent conversations and saved reports. RLS checks auth.uid() on reads and writes. Client writes are serialized per account, but multiple devices can overwrite one another. Public assets are keyed by player ID. An administrator publishes asset metadata from a trusted backend. Curators can update only granted player metadata columns. Review existing grants and RLS before deployment. No client delete workflow for cricket records.
