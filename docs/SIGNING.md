# Signing and distribution

The simulator workflow deliberately builds unsigned. No keys are needed to review or build it for the simulator.

For local device runs, configure your team and automatic signing in Xcode. Store durable `DEVELOPMENT_TEAM` and bundle ID settings in `project.yml` (team IDs are not secrets). Confirm ownership of `com.mowolf.leech-simulator` or replace it with an available identifier.

For a future manual TestFlight workflow, use GitHub Actions repository/environment secrets, never committed files:

| Secret | Contents |
| --- | --- |
| `APPLE_CERTIFICATE_P12_BASE64` | Base64 distribution certificate with private key |
| `APPLE_CERTIFICATE_PASSWORD` | Password for the P12 |
| `APPLE_PROVISIONING_PROFILE_BASE64` | Matching App Store profile |
| `APP_STORE_CONNECT_KEY_P8` | App Store Connect API private key |
| `APP_STORE_CONNECT_KEY_ID` | API key ID |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID |

A distribution workflow should create a temporary keychain, import the certificate/profile, archive with the correct team and bundle ID, export with App Store Connect options, upload using the API key, and remove temporary credentials in an always-run cleanup step. Add it once team, bundle ID and provisioning are known. No distribution/upload workflow is enabled in this starter.

Do not paste key material into chat. Add secrets directly in GitHub Settings → Secrets and variables → Actions. Certificates, profiles, API keys and `.env` files are ignored by Git.
