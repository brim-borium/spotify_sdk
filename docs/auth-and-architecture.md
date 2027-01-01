# Authentication & Architecture Guide (`spotify_sdk` v5)

Visual reference for how `spotify_sdk` separates **Serverless OAuth 2.0 PKCE** from **App Remote IPC** and **Web Playback SDK** across Android, iOS, and Web.

---

## 1. Which Flow Do I Need?

```mermaid
flowchart TD
    Start["What does your Flutter app need?"]
    Start -->|"Control Spotify Connect devices, volume, queue, or Web API"| PKCE["Call SpotifySdk.authorize()"]
    Start -->|"Control local Spotify app playback, library, ContentApi, or live streams (Android / iOS)"| Remote["Call SpotifySdk.connectToSpotifyRemote()"]
    Start -->|"Play audio directly in browser (Web)"| WebPlayer["Call SpotifySdk.connectToSpotifyRemote() on Web"]
    Start -->|"Confidential backend server holding a Client Secret"| Swap["Call SpotifySdk.getSwapToken()"]

    PKCE --> PKCEOut["Returns refreshable SpotifyToken (PKCE S256)<br/>Pass SpotifySdk.accessTokenProvider to SpotifyPersonalWebApi / SpotifyWebApiHttpClient"]
    Remote --> RemoteOut["Connects local App Remote IPC<br/>(no Web API token issued)"]
    WebPlayer --> WebOut["Runs PKCE authorize() if needed<br/>Starts Spotify Web Playback SDK"]
    Swap --> SwapOut["Returns raw authorization code<br/>for server-side token swap"]
```

> **Note:** Many mobile apps use **both** `connectToSpotifyRemote()` (for low-latency local playback & live streams) **and** `authorize()` (for Spotify Connect devices, transfer, remote volume on speakers/desktops, queue inspection, and Web API calls). On Web, `connectToSpotifyRemote()` automatically runs `authorize()` if no `accessToken` is supplied.

---

## 2. Platform Auth & Control Sequences

### Android: PKCE OAuth (Native SSO + Automatic Custom Tabs Fallback)

```mermaid
sequenceDiagram
    participant App as Flutter App
    participant Auth as AuthHandler (Kotlin)
    participant Spotify as Spotify App (Native SSO)
    participant CT as Chrome Custom Tabs
    participant Rec as RedirectUriReceiverActivity
    participant Token as accounts.spotify.com/api/token

    App->>Auth: SpotifySdk.authorize(clientId, redirectUrl)
    Auth->>Auth: Pre-check RedirectUriReceiverActivity intent-filter
    Auth->>Spotify: AuthorizationClient.openLoginActivity(Type.CODE + PKCE S256)
    alt Native SSO returns authorization code
        Spotify-->>Auth: Type.CODE + state
        Auth-->>App: PkceAuthResultDto(code, state)
    else Native SSO returns AUTHENTICATION_SERVICE_UNAVAILABLE
        Spotify-->>Auth: Type.ERROR (AUTHENTICATION_SERVICE_UNAVAILABLE)
        Auth->>CT: BrowserAuthHandler.start(authRequest)
        CT->>Rec: Redirect to spotify-sdk://auth?code=...&state=...
        Rec->>Auth: Capture callbackUrl & bring MainActivity to front
        Auth-->>App: PkceAuthResultDto(callbackUrl)
    end
    App->>Token: POST grant_type=authorization_code + code_verifier (no secret)
    Token-->>App: SpotifyToken (access_token + refresh_token)
```

### iOS: Silent PKCE (`ASWebAuthenticationSession`) vs. App Remote IPC

```mermaid
sequenceDiagram
    participant App as Flutter App
    participant OAuth as OAuthHandler (Swift)
    participant WebAuth as ASWebAuthenticationSession
    participant Remote as RemoteManager (SPTAppRemote)
    participant Spotify as Spotify iOS App
    participant Token as accounts.spotify.com/api/token

    Note over App,Token: Flow A — Silent PKCE OAuth (never launches Spotify or plays audio)
    App->>OAuth: SpotifySdk.authorize(clientId, redirectUrl)
    OAuth->>WebAuth: Present .customScheme / .https (iOS 17.4+)
    WebAuth-->>OAuth: callbackURL (spotify-sdk://auth?code=...&state=...)
    OAuth-->>App: PkceAuthResultDto(callbackUrl)
    App->>Token: POST grant_type=authorization_code + code_verifier
    Token-->>App: SpotifyToken (access_token + refresh_token)

    Note over App,Spotify: Flow B — Local App Remote IPC (explicit opt-in)
    App->>Remote: SpotifySdk.connectToSpotifyRemote(...)
    Remote->>Spotify: authorizeAndPlayURI (or connect() if token provided & running)
    Spotify-->>Remote: App Remote connected + live PlayerState streams
```

### Web: Origin-Checked Popup PKCE & Web Playback SDK

```mermaid
sequenceDiagram
    participant App as Flutter Web App
    participant Adapter as BrowserWindowAdapter
    participant Popup as OAuth Popup + callback.html
    participant Token as accounts.spotify.com/api/token
    participant SDK as Spotify Web Playback SDK

    App->>Adapter: SpotifySdk.authorize(clientId, http://127.0.0.1:8080/callback.html)
    Adapter->>Adapter: Validate http(s) redirect scheme
    Adapter->>Popup: window.open(accounts.spotify.com/authorize + PKCE S256)
    Popup-->>Adapter: postMessage(query, window.location.origin)
    Adapter-->>App: callbackUri (verified origin + CSRF state)
    App->>Token: POST grant_type=authorization_code + code_verifier
    Token-->>App: SpotifyToken (stored in localStorage)
    App->>SDK: connectToSpotifyRemote() -> Spotify.Player({ getOAuthToken })
    SDK->>App: getOAuthToken() on connect & expiry -> getValidAccessToken()
```

---

## 3. Token Lifecycle & 180-Day Refresh Cap

```mermaid
stateDiagram-v2
    [*] --> SignedOut
    SignedOut --> Active: SpotifySdk.authorize()
    Active --> Active: getValidAccessToken() (not expired)
    Active --> Refreshing: Within 60s expiry leeway or forceRefresh
    Refreshing --> Active: POST /api/token (single-flight lock)<br/>preserves or rotates refresh_token
    Refreshing --> SignedOut: HTTP 400 invalid_grant (180-day cap / revoked)<br/>stale tokens auto-cleared
    Active --> SignedOut: SpotifySdk.clearAuth()
```

---

## 4. Feature-to-Session Matrix

| Feature | Android / iOS | Web |
|---|---|---|
| `pause`, `resume`, `skipNext`, `skipPrevious`, `seek*`, `setVolume` (local) | App Remote IPC (`connectToSpotifyRemote`) / Connect REST (`setVolume`) | Zero-quota Web Playback SDK JS (`Spotify.Player`) when local browser playback is active; `spotify_sdk_web_api` Connect REST fallback when remote |
| `play`, `queue`, `skipToIndex`, `toggle*`, `setShuffle`, `setRepeatMode` | App Remote IPC (`connectToSpotifyRemote`) | `spotify_sdk_web_api` (`PlayerApi`) with `401` single-flight refresh & `429` backoff |
| `addToLibrary`, `removeFromLibrary`, `getLibraryState`, `getCapabilities`, `getImage` | App Remote IPC (`connectToSpotifyRemote`) | PKCE OAuth + `spotify_sdk_web_api` (`LibraryApi` `/v1/me/library*`) & Web Playback SDK |
| `getCrossFadeState` | App Remote IPC (`connectToSpotifyRemote`) | Returns `null` (not exposed by Web Playback SDK / Web API) |
| `getRecommendedContentItems`, `getChildrenOfContentItem`, `playContentItem` | App Remote IPC (`connectToSpotifyRemote`) | Throws `SpotifyUnimplementedException` |
| `getAvailableDevices`, `transferPlayback`, `getVolume`, `setVolume`, `getQueue` | **PKCE OAuth** (`authorize`) via `spotify_sdk_web_api` (`SpotifyConnectApiClient`: `401` refresh & `429` backoff) | Zero-quota local JS (`getVolume`/`setVolume`) + `spotify_sdk_web_api` Connect REST (`authorize` / `connectToSpotifyRemote`) |
| Full Spotify Web API (catalog, playlists, search, user profile) | `SpotifySdk.accessTokenProvider` → `SpotifyPersonalWebApi` / `SpotifyWebApiHttpClient` | Same (`spotify_sdk_web_api`, WASM-ready) |
| `setVolume` on active mobile phone | Returns `SpotifyPlaybackException(code: 'VOLUME_CONTROL_DISALLOW')` (`supportsVolume == false`); works on Connect speakers/desktops | Local browser player volume (`0.0..1.0`) |
| `setName` | Throws `SpotifyUnimplementedException` | Web Playback SDK (`connectToSpotifyRemote`) |
