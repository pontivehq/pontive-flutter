# Security

This plugin signs users in and holds their tokens on the device for the Flutter apps that import it, through the Pontive Swift and Android SDKs. A way to
complete a sign-in the app did not start, to get a token or ID token accepted that should be refused,
to read the stored tokens from outside the app, or to make a refresh token be spent twice is a
security issue, not a bug report.

## Reporting a vulnerability

Report privately through GitHub: **Security → Report a vulnerability** on this repository. Please do
not open a public issue.

Include the version, the device and its iOS or Android version, what an attacker sends or controls, and what the
app then accepts or does. We aim to acknowledge reports within three working days.

## What protects this repository

- `main` is protected: every change goes through a reviewed pull request, CI must pass, and history
  cannot be rewritten.
- CI analyzes the Dart code with infos as errors, runs the unit tests, checks the platform channels
  are generated from their definition, and runs the example's tests on an Android emulator and an
  iOS simulator.
- Releases are published to pub.dev from a protected environment with GitHub's OIDC token: no
  publishing credential is stored in the repository.
- The plugin's native code is the Pontive Swift and Android SDKs. Tokens never leave them: the
  refresh token is never sent to Dart.

For Pontive's services themselves (sign-in, the APIs, the MCP server), use the same reporting channel.
