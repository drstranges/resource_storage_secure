## Secure Resource Storage
[![pub package](https://img.shields.io/pub/v/resource_storage_secure.svg)](https://pub.dev/packages/resource_storage_secure)

Simple implementation of secure persistent resource storage for [cached_resource](https://pub.dev/packages/cached_resource) package,
based on [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage).

## Usage

Add `resource_storage_secure` as a dependency in your pubspec.yaml file.

```yaml
dependencies:
  cached_resource: ^1.3.0
  resource_storage_secure: ^2.0.0
```

Requires Dart 3.8 and Flutter 3.35 or newer. Since version 2.0.0 the package uses
`flutter_secure_storage` v11, so the minimum Android SDK is 24.

### Warning: upgrade from versions before 1.1.0 (Android)

Version 2.0.0 can not read the data stored on Android by versions before 1.1.0
(they used EncryptedSharedPreferences, removed in `flutter_secure_storage` v11).
On a direct upgrade this data is lost: the storage returns nothing and the old values are deleted.

| Upgrade path            | Data stored on Android |
|-------------------------|------------------------|
| 1.1.x -> 2.0.0          | kept                   |
| 1.0.x -> 1.1.x -> 2.0.0 | kept (*)               |
| 1.0.x -> 2.0.0          | lost                   |

(*) Version 1.1.x migrates the data on first access to the storage, so a user has to launch
the application with version 1.1.x (and the application has to read or write
any secure resource) before the application is updated to version 2.0.0.

So:

* if the storage is used only as a cache of data that can be fetched again,
  you can upgrade directly: resources will be just fetched again;
* if you store data that can not be restored (tokens, local only resources),
  release your application with version 1.1.x first
  and upgrade to 2.0.0 when most of users have migrated.

Other platforms are not affected.

Then provide the storage factory before the first usage of `CachedResource.secure`:

```dart
void main() {
  ResourceConfig.setup(
    secureStorageFactory: const FlutterSecureResourceStorageProvider(),
  );

  runApp(const MyApp());
}
```

## Components

1. `FlutterSecureResourceStorage`: secure persistent resource storage based on `flutter_secure_storage`.
2. `FlutterSecureResourceStorageProvider`: factory to use for configuration of `cached_resource`.

## Note: usage on Android

Note: On Android if custom `storage` configuration is not provided for [FlutterSecureResourceStorage]
then all the data are stored encrypted in a single SharedPreferences file
with name `resource_storage` (See `kResourceStorageEncryptedSharedPrefsName` constant).
Data stored by versions before 1.1.0 can not be read by version 2.0.0, see the warning above.
As by default Android backups data on Google Drive, it can cause exception 
`java.security.InvalidKeyException:Failed to unwrap key`.
You need to:

 * disable autobackup: https://developer.android.com/guide/topics/data/autobackup#EnablingAutoBackup
 * or exclude sharedprefs: https://developer.android.com/guide/topics/data/autobackup#IncludingFiles

## Notes

* All storages share the same secure storage of the plugin. The name of a storage is used
  as a prefix of keys (`storageName:key`), so do not use `:` in the name of a storage:
  storages `a` and `a:b` would intersect.
* `clear` deletes only values of its own storage. It reads all entries of the secure storage
  to find them, so it can be slow if there are a lot of entries.
* If a stored value can not be decoded, the storage returns nothing for the key,
  so the resource will be fetched again.

## Tests

Run unit tests of the package:

```shell
flutter test
```

To check the package together with [cached_resource](https://pub.dev/packages/cached_resource)
on an emulator or a device, see the
[pre-release check](https://github.com/drstranges/cached_resource#pre-release-check).
