## 1.0.0
* Add initial implementation of secure persistent resource storage.

## 1.0.1
* Set lover Dart sdk requirements
* 
## 1.0.2
* Upgrade resource_storage version to 1.0.2

## 1.1.0
* Require Dart 3.8 and Flutter 3.32
* Upgrade flutter_secure_storage to v10. On Android the data stored using EncryptedSharedPreferences
  is migrated automatically to the new encrypted storage on first access. Minimum Android SDK is 23.
* Add tests

## 2.0.0
**Breaking changes**

* Upgrade flutter_secure_storage to v11.
* Android: data stored by versions before 1.1.0 (using EncryptedSharedPreferences) can not be read
  anymore and is deleted on first access. Only version 1.1.x migrates it, on first access to the storage.
  If you need to keep such data, release your application with version 1.1.x first.
  Data stored by version 1.1.x is kept.
* Android: minimum SDK is 24.
* Require Flutter 3.35.
* If you provide a custom `FlutterSecureStorage`: `AndroidOptions.encryptedSharedPreferences` and
  `AndroidOptions.sharedPreferencesName` were removed from the plugin, use `storageNamespace` instead.
