# Meu Auto

Meu Auto is a Flutter app for managing vehicles, fuel, maintenance,
warranties, documents, expenses, reminders, partners, and reports.

This public repository is a clean copy of the app source code. The original
private repository, release signing key, signing passwords, personal data,
backups, and APK releases are not included.

## Features

- Vehicle records and odometer tracking
- Fuel consumption and cost calculations
- Maintenance and warranty reminders
- Documents, expenses, partners, and reports
- Local notifications
- Backup and restore support in the app

## Project layout

The Flutter project is in the `app/` directory.

```bash
cd app
flutter pub get
flutter test test_telas/telas_test.dart
```

## Android build note

The Android project is generated with Flutter and adjusted by
`app/android_extra/patch_android.py`. Release signing requires your own
keystore and a local `app/android_extra/keystore/key.properties` file based on
`app/android_extra/keystore/key.properties.example`. Never commit a real
keystore or signing passwords.

## License

MIT. See [LICENSE](LICENSE).

## Português

Meu Auto é um aplicativo Flutter para gerenciar veículos, combustível,
manutenções, garantias, documentos, gastos, lembretes, parceiros e relatórios.
Esta é uma cópia pública e limpa do código-fonte, sem chave de assinatura,
senhas, dados pessoais, backups ou APKs do repositório privado original.
