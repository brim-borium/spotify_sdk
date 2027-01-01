## 5.0.0-rc.0

Initial pure-Dart `spotify_sdk_web_api` core HTTP transport package.

- Added `SpotifyWebApiHttpClient` (`http.BaseClient`) with automatic `Authorization: Bearer` injection, single-flight `401` token refresh retry, `429` `Retry-After` backoff for short-term rate limits, and immediate `SpotifyQuotaExceededException` surfacing on `QUOTA_EXCEEDED`.
- Added generic `SpotifyPage<T>` and `SpotifyCursorPage<T>` pagination helpers with `next()`, `pages()`, and lazy `all()` streams.
