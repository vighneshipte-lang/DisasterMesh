# DisasterMesh

An offline emergency communication app for floods, storms and other disasters. When cell towers fail, nearby phones talk to each other directly over **Bluetooth Low Energy (BLE)**, with no internet needed.

> **Status: early prototype.** The core messaging pieces are written and unit-tested. Real multi-phone relaying, security and the safety features are being built (see the roadmap).

---

## The problem

During floods and storms, mobile networks often go down and people cannot reach family or rescuers. DisasterMesh turns every phone running the app into a node in a local network, so people can still send messages, share their status and ask for help.

## Current features

"Implemented" means the code is written. Testing with several real phones is still ongoing.

| Feature | Status |
|---|---|
| Discover nearby DisasterMesh phones over BLE | Implemented |
| One-to-one chat with a nearby phone | Implemented |
| Profile (display name) and permanent device ID | Implemented |
| Local notifications for new messages | Implemented |
| Offline map with cached tiles | Implemented |
| GPS location | Implemented |
| Flashlight SOS and emergency whistle | Implemented |
| Message envelope (id, sender, destination, hop limit) | Implemented, unit-tested |
| Broadcast destination (`ALL`) | Implemented, unit-tested |
| Duplicate and own-message filtering, hop limit | Implemented, unit-tested |
| Queue of messages waiting to be passed on (`pendingForward`) | Implemented |

## Planned features

| Feature | Status |
|---|---|
| Relay service that really forwards queued messages over BLE | Next |
| Store-and-forward with retry and expiry | Planned |
| Signed and encrypted messages | Planned |
| Real SOS broadcast over the mesh (name + GPS) | Planned |
| "I'm safe" / "Need help" status and a live status map | Planned |
| Send exact GPS to an emergency contact | Planned |
| Location-based disaster alerts and weather (cached when online) | Planned |
| Safety tips and helplines in 12 Indian languages | Planned |
| Offline first-aid guidance for people and animals | Planned |

## How it works

1. Each phone advertises itself over BLE and scans for others.
2. Two phones connect and exchange messages through a BLE GATT service.
3. Every message is a small **envelope** with a unique id, sender, destination and a hop limit.
4. When a phone receives a message it:
   - ignores it if it has already seen that id, or if it is its own message,
   - keeps it if it is addressed to this phone or to everyone (`ALL`),
   - puts a copy in a forward queue (one hop lower) if it should travel further.
5. The relay that sends the forward queue to other phones is the next piece of work. That is what lets a message cross an area far larger than one phone's range.

More detail: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)

## Tech stack

- **Flutter / Dart** for the UI and app logic
- **Kotlin** foreground service for the BLE GATT server and advertising
- `flutter_blue_plus` for BLE scanning and connecting
- `flutter_map`, `latlong2`, `flutter_map_tile_caching` for the offline map
- `geolocator` for GPS
- `flutter_local_notifications`, `permission_handler`, `shared_preferences`
- `torch_light`, `audioplayers` for the flashlight SOS and whistle

## Getting started

### Requirements

- Flutter (stable) and the Android SDK (install Android Studio)
- A **real Android phone** with USB debugging on. Emulators cannot test Bluetooth.
- **2 phones** to test chat, **3 phones** to test multi-hop relaying.

### Run

```bash
git clone https://github.com/vighneshipte-lang/DisasterMesh.git
cd DisasterMesh
flutter pub get
flutter run -d <your-device-id>
```

On first launch, allow Nearby devices / Bluetooth, Location and Notifications, and turn Bluetooth on.

### Run the tests

```bash
flutter test test/mesh_router_test.dart
```

### Windows build tips

- Turn on **Developer Mode** (`start ms-settings:developers`). Flutter plugins need symlink support.
- Keep the project on the **same drive as the Flutter pub cache** (usually `C:`). Kotlin's incremental compiler fails when they are on different drives.
- If you see an Android Gradle Plugin or Gradle version error, update the versions in `android/settings.gradle.kts` and `android/gradle/wrapper/gradle-wrapper.properties` to what your Flutter version asks for.
- If a plugin complains it is compiled against an old Android version, set a newer `compileSdk` for all subprojects in `android/build.gradle.kts`.

## Permissions

Bluetooth scan/connect/advertise (nearby devices), location (BLE scanning and GPS), notifications, and a foreground service so the mesh keeps running.

## Project structure

```
lib/
  models/     message envelope (MeshMessage)
  routing/    routing rules (MeshRouter)
  services/   BLE, message reception, storage, profile
  screens/    UI screens
  theme/      colours and styles
android/      Kotlin BLE foreground service
test/         unit tests
docs/         architecture notes
```

## Roadmap

1. Relay service that sends queued messages to neighbours, with retry and expiry
2. Message signing and encryption
3. Real SOS broadcast, "I'm safe" status and live status map
4. Share exact GPS with an emergency contact
5. Cached disaster alerts and weather, relayed through phones that have internet
6. Safety tips and helplines in 12 languages
7. Offline first-aid videos and guides, reviewed by a doctor and a vet

## Known limitations

- The app must be open on a relaying phone (background relaying is not done yet).
- Messages are not yet signed or encrypted, so identities can be faked.
- Android notifications show the raw message text until the native Kotlin code reads the envelope.
- BLE range is short (tens of metres). Range grows through multi-hop relaying.
- Android only for now.

## Safety notice

DisasterMesh is a communication aid. It does **not** replace official emergency services. Where phone service works, call your local emergency number (112 in India).

## Team

- Vighnesh Ipte ([@vighneshipte-lang](https://github.com/vighneshipte-lang))
- Nishika Bambal ([@8BAMbal](https://github.com/8BAMbal))
- Sameer Bhosale ([@shinigamigotya](https://github.com/shinigamigotya))

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

See [LICENSE](LICENSE).
