# Pixel Service App — Flutter Android Project

A bilingual Gujarati + English starter app for Pixel Infotech service recording.

## Included in this starter
- Dashboard: total, pending, completed services and outstanding dues
- New service entry: customer, phone, product, complaint, charges, paid amount and status
- Local persistent records using SharedPreferences
- Camera capture for before/after service photos (stores local file paths)
- WhatsApp message hand-off for a service record
- Basic billing and service summary reports
- Gujarati / English UI toggle

## Important current limitations
This is Version 1.0 starter source, not a production release:
- Records are stored locally on one phone. Cloud sync, staff accounts and multi-device access are not yet configured.
- Photo paths are stored locally; cloud photo upload/backup is not configured.
- WhatsApp opens a pre-filled message; it does not send automatically.
- No contact-book import or call-history access is included yet.
- Add Firebase project credentials and secure access rules before enabling cloud/staff features.

## Build APK
Install Flutter SDK and Android Studio on a computer, then:
```bash
flutter pub get
flutter run
flutter build apk --release
```
APK output:
`build/app/outputs/flutter-apk/app-release.apk`

## Android permissions
The image picker plugin manages the camera/photo access flow. Review Android manifest permissions and test on the target Android version.

## Next production steps
1. Create Firebase project and configure Android app package ID.
2. Add Firebase Authentication with Admin/Technician roles.
3. Move records to Cloud Firestore and photos to Firebase Storage.
4. Add cloud backup, staff assignment, contact picker and call-history workflow with explicit Android permissions.
5. Test restore, access control, data privacy and APK on real devices.


## Version 2 feature branch
- Product catalogue with internal purchase price and customer-facing selling price
- Opening stock, stock in/out and low-stock alert
- Estimate builder with product selection, quantity, GST and discount
- Purchase cost and estimated margin shown only inside the app
- Stock is deducted when an estimate is confirmed and returned if a confirmed estimate is cancelled
- Service search by customer/mobile, product and status filters, details, edit/delete and WhatsApp message
- Existing service records remain stored under the original local preference key
