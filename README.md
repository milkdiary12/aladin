# ALADIN+

Tension Mukt Rho Janab, Aladin Hai Na. Developed by Mr. Aditya Ji.

Milk calendar, rent, electricity, household, loans, to-do, study and exam tracker, other expenses.
Bills export as PDF, image or WhatsApp text. English and Hindi. Encrypted local data and app lock.

## APK banane ka tarika (GitHub par)

1. GitHub par naya repository banao (jaise `aladin-plus`), Private rakhna theek hai.
2. Is folder ki saari files us repo me daalo (neeche dekho).
3. Repo ke **Actions** tab me jao. Workflow "Build ALADIN+ APK" apne aap chalega (push par), ya **Run workflow** dabao.
4. 5 se 10 minute baad run khulega. Neeche **Artifacts** me `ALADIN-plus-apk` download karo.
5. Zip kholo, `app-release.apk` phone me bhejo, install karo (Unknown sources allow karna padega).

### Files GitHub par daalna
Computer par: Git install karke
```
cd aladin_plus
git init
git add .
git commit -m "ALADIN+ first version"
git branch -M main
git remote add origin https://github.com/<aapka-username>/aladin-plus.git
git push -u origin main
```
Bina Git ke: repo page par **Add file > Upload files** se saari files aur folders (`lib`, `assets`, `tools`, `.github`, `pubspec.yaml`) drag karo.
`.github` folder hidden hota hai, usko zaroor upload karna, wahi APK banata hai.

## Local build (agar Flutter installed ho)
```
flutter create --platforms=android --org com.aditya --project-name aladin_plus .
python3 tools/patch_android.py
flutter pub get
dart run flutter_launcher_icons
flutter run
```

## Dhyan rakhne wali baatein
- APK debug key se sign hota hai. Phone me install ke liye theek hai, Play Store ke liye alag signing key chahiye.
- Backup abhi ek file banata hai jo share sheet se Google Drive me save hoti hai. Apne aap Drive sync ke liye Google Cloud OAuth setup alag se karna padega.
- Reminder abhi date ke roop me save hota hai. Phone notification ke liye `flutter_local_notifications` baad me jodna hai.
- PDF export pehli baar internet se Noto font laata hai (Hindi aur rupee symbol ke liye). Bina internet ke sadha font use hota hai.

## Notes on Study and bills
- Study has two parts: Vacancies and Exam info. Vacancies are read from sarkariresult.com only (https, read-only, allow-listed host, size and time limits). Every found vacancy waits for Approve or Reject.
- Updates (admit card, result, answer key) are checked when the Study screen opens and on "Check updates". There are no background push notifications.
- Bills (text, PDF, image) use one standard layout with vendor, buyer and an ALADIN+ footer line.
