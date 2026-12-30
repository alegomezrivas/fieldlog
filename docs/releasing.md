# Releasing

A release is published by [`release.yml`](../.github/workflows/release.yml)
when a tag like `v1.0.0` is pushed. It builds two signed APKs (arm64 and
universal), adds their SHA-256 sums and creates the GitHub release.

## Once: the signing key

The key must stay the same for every release: Android only installs an update
signed with the same key. Keep a copy of the file and both passwords somewhere
safe, outside the repository.

1. Create the key with the `keytool` of a JDK (Android Studio includes one):

   ```bash
   keytool -genkeypair -v -keystore fieldlog-upload.jks -keyalg RSA \
     -keysize 4096 -validity 10000 -alias fieldlog
   ```

2. Encode it as Base64 for GitHub:

   ```bash
   base64 -w 0 fieldlog-upload.jks > fieldlog-upload.jks.base64   # Linux
   base64 -i fieldlog-upload.jks -o fieldlog-upload.jks.base64     # macOS
   ```

   On Windows (PowerShell):

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("fieldlog-upload.jks")) |
     Set-Content fieldlog-upload.jks.base64
   ```

3. In the repository on GitHub, open **Settings → Secrets and variables →
   Actions** and add four repository secrets:

   | Secret | Value |
   |---|---|
   | `ANDROID_KEYSTORE_BASE64` | Contents of `fieldlog-upload.jks.base64` |
   | `ANDROID_KEYSTORE_PASSWORD` | Password of the keystore |
   | `ANDROID_KEY_ALIAS` | `fieldlog` |
   | `ANDROID_KEY_PASSWORD` | Password of the key (the same one if you pressed Enter) |

4. Delete `fieldlog-upload.jks.base64`. Never commit either file: `.gitignore`
   already excludes `*.jks` and `key.properties`.

Without the secrets the workflow stops before building: a release is never
signed with the debug key.

## Each release

1. Set the new version in `pubspec.yaml`, for example `version: 1.1.0+2`.
   The number after `+` must grow with each release.
2. Merge it into `main` with CI green.
3. Tag that commit and push the tag:

   ```bash
   git tag v1.1.0
   git push origin v1.1.0
   ```

The tag must match the version, or the workflow stops.

## Signing a local build

To build a signed APK on your computer, create `android/key.properties`:

```properties
storeFile=/absolute/path/to/fieldlog-upload.jks
storePassword=...
keyAlias=fieldlog
keyPassword=...
```

Then run `fvm flutter build apk --release`. Without that file, release builds
use the debug key, which is fine for testing.
