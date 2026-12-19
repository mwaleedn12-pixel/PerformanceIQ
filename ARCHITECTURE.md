# Architecture

```mermaid
flowchart TD
  ZIP[Cricsheet] --> V[Python validation]
  V --> B[Compressed local archive]
  V --> I[Privileged importer]
  I --> PG[Postgres with RLS]
  PG --> R[REST and ranking RPC]
  B --> D[Local adapter]
  R --> UI[Flutter screens]
  D --> UI
  ZIP --> T[Chronological training]
  T --> M[Forecast artifact]
  M --> UI
  UI --> A[Supabase Auth and user profile]
  UI --> E[Optional analyst function]
  E --> R
```

main.dart owns the five sections and discovery controls. Core contains the Material theme, launch gate, account store and public archive adapters. StatefulWidget, ValueNotifier and FutureBuilder keep state local. Features contains the rendering, reporting, rankings and scouting tools. Legacy screens retain their independent calculations and route constructors.

Without a key the archive adapter returns bundled historical data using the same response shape. Compressed match details are decoded on demand. The local index holds team and player summaries. Configured builds request the remote archive. Public HTTP reads coalesce pending requests, retry once and cache up to six small responses for five minutes. Pull to refresh invalidates that cache. The forecast and PSL scouting lab always use the shipped historical snapshot. Guest settings use shared preferences. Authenticated data uses the protected profile document.

The GLB stage decodes bundled triangles only after selection. Drag changes yaw, pinch changes scale, and depth-sorted triangles are shaded in the Flutter canvas. External models use model_viewer_plus on Android. The in-app painter is intentionally limited to the bundled asset layout. Real-device frame time and memory are unmeasured. Large remote JSON queries and synchronous computation are remaining optimization work.
