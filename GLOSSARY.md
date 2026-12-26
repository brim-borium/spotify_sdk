# Spotify Client Integration

The shared domain vocabulary for authenticating users, controlling Spotify playback, and browsing App Remote content across Android, iOS, and Web.

## Language

### Connection and lifecycle

**App Remote**:
The local inter-process communication bridge to the installed Spotify mobile app for playback control, state observation, and **Content Item** browsing.
_Avoid_: Remote API, IPC client, mobile player

**Web Playback Player**:
The browser-hosted Spotify audio player instantiated on Web, addressable as a **Spotify Connect Device** with a configurable display name.
_Avoid_: Browser remote, web IPC, HTML player

**Connection State**:
The deterministic lifecycle phase of an **App Remote** or **Web Playback Player** session: `connecting`, `connected`, `reconnecting`, or `disconnected`.
_Avoid_: Connection phase, link status, ready state

**Connection Status**:
The observable snapshot of an **App Remote** or **Web Playback Player** session, combining its active **Connection State**, reconnect attempt count, and any error details.
_Avoid_: Connection info, socket status, link state

**Reconnect Policy**:
Opt-in rules governing automatic exponential-backoff retries and foreground app-resume recovery after a non-terminal **App Remote** disconnect.
_Avoid_: Retry config, backoff settings, auto-connect options

### Authentication

**Serverless PKCE Auth**:
Client-side OAuth 2.0 Authorization Code with PKCE (`S256`) flow that obtains and refreshes a **Spotify Token** directly with Spotify without a backend client secret.
_Avoid_: Implicit grant, token login, web auth

**Token Swap**:
A backend OAuth flow that exchanges a short-lived authorization code on a developer-hosted server holding a Spotify client secret.
_Avoid_: PKCE exchange, client auth, token refresh

**Spotify Token**:
A refreshable OAuth 2.0 credential bundle containing a bearer access token, refresh token, expiration timestamp, and granted scopes obtained via **Serverless PKCE Auth**.
_Avoid_: Auth token, session token, bearer bundle, credentials

### Playback, devices, and content

**Spotify URI**:
A resource-specific Spotify identifier (such as a track, album, playlist, episode, or show URI) used to target playback, queueing, or library actions.
_Avoid_: Track URL, resource ID, media link

**Player State**:
The instantaneous playback snapshot of an active **App Remote** or **Web Playback Player** session, including the active **Playable Item**, pause state, playback speed, position, **Player Options**, and **Player Restrictions**.
_Avoid_: Playback status, audio state, now playing

**Player Context**:
The catalog container holding the active **Playable Item**, identifying its display titles, container type, and **Spotify URI**.
_Avoid_: Playback source, active playlist, container metadata

**Playable Item**:
A single playable audio entity, encompassing both music tracks and podcast episodes, with optional relinked **Spotify URI** metadata across regions.
_Avoid_: Song, media item, audio entry

**Player Options**:
Toggleable playback flags controlling shuffle enablement and **Repeat Mode**.
_Avoid_: Playback settings, shuffle config

**Player Restrictions**:
Playback action permissions dictated by **User Playback Capabilities** or catalog licensing, such as skipping, seeking, or toggling shuffle.
_Avoid_: Playback limits, disabled controls

**Repeat Mode**:
The loop behavior of the active **Playback Queue**: off, single track, or full **Player Context**.
_Avoid_: Loop state, repeat setting

**Podcast Playback Speed**:
A discrete playback rate multiplier applied during podcast episode playback.
_Avoid_: Audio speed, playback rate, tempo

**Crossfade Configuration**:
The user setting controlling whether consecutive **Playable Items** overlap smoothly and for what duration.
_Avoid_: Fade settings, gapless config

**Spotify Connect Device**:
A playback-capable endpoint registered to the user's account and addressable for playback transfer or remote volume control via Spotify Connect.
_Avoid_: Output device, speaker, player target, remote device

**Playback Queue**:
The user's active listening sequence consisting of the currently playing **Playable Item** and the ordered list of upcoming **Playable Items**.
_Avoid_: Up next, playlist queue, track list

**Content Item**:
A browsable or playable entry exposed by the native mobile **App Remote** content catalog, optionally containing nested child **Content Items**.
_Avoid_: List item, catalog entry, recommendation item, media item

**Content Type**:
A contextual recommendation feed category (`default`, `navigation`, `fitness`, `automotive`, `wake`, `sleep`, `gaming`) used to query root **Content Items** from the mobile **App Remote**.
_Avoid_: Feed type, recommendation filter, MIME type

**Artwork Image**:
Cover art bytes resolved from a persistent image **Spotify URI** at a requested display size.
_Avoid_: Thumbnail, cover photo, album art blob

### User and library

**User Session Status**:
Whether the user is currently logged in to the Spotify session on the device.
_Avoid_: Login state, account status, auth status

**User Playback Capabilities**:
The user's account tier permission for on-demand playback (such as Free vs. Premium).
_Avoid_: Account tier, subscription status, entitlements

**Library State**:
Whether a **Spotify URI** is currently saved to the user's personal library and whether saving that item is permitted.
_Avoid_: Saved status, favorite state, collection flag
