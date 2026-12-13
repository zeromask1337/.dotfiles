---
name: real-profile-browsing
description: Use only when the user explicitly requests their signed-in browser profile.
---

Ordinary browser automation uses an isolated profile. For an explicitly requested signed-in session, use the local agent-browser-profile wrapper for each invocation with a separate named session. Close that session when finished.

Keep credentials, tokens, cookies, and other private data out of output. Leave the login shell environment unchanged.
