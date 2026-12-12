import 'dict.dart';

/// Current language code: 'en' or 'hi'. Set by AppData.
String gLang = 'en';

const Map<String, List<String>> _extra = {
  'backupNow': ['Back up now', 'अभी बैकअप लें'],
  'restore': ['Restore from backup', 'बैकअप से वापस लाएं'],
  'backupHelp': [
    'Creates one file with all your data and lock details. Choose Google Drive in the share sheet to keep it safe.',
    'सारा डेटा और लॉक की जानकारी एक फाइल में बनती है। सुरक्षित रखने के लिए शेयर शीट में Google Drive चुनें।'
  ],
  'restored': ['Backup restored', 'बैकअप वापस आ गया'],
  'badFile': ['This is not an ALADIN+ backup.', 'यह ALADIN+ का बैकअप नहीं है।'],
  'weatherCity': ['Weather location', 'मौसम की जगह'],
  'lat': ['Latitude', 'अक्षांश'],
  'lon': ['Longitude', 'देशांतर'],
  'sunny': ['Clear', 'साफ'],
  'cloudy': ['Cloudy', 'बादल'],
  'rainy': ['Rain', 'बारिश'],
  'foggy': ['Fog', 'कोहरा'],
  'stormy': ['Storm', 'तूफ़ान'],
  'snowy': ['Snow', 'बर्फ़'],
  'noWeather': ['Weather unavailable', 'मौसम उपलब्ध नहीं'],
  'deleteQ': ['Delete', 'हटाएं'],
  'billPhoto': ['Bill photo', 'बिल की फोटो'],
  'fingerprintWhy': ['Unlock ALADIN+', 'ALADIN+ अनलॉक करें'],
  'noBio': ['Fingerprint not available. Use your password.', 'फिंगरप्रिंट उपलब्ध नहीं। पासवर्ड इस्तेमाल करें।'],
  'dueDate': ['Due date', 'अंतिम तारीख'],
  'reminderSet': ['Reminder saved', 'रिमाइंडर सेव हुआ'],
  'cylCycle': ['Cylinder lasts (days)', 'सिलेंडर कितने दिन चलता है'],
  'payNote': ['Last payment note', 'पिछले भुगतान का नोट'],
  'pickBill': ['Pick bill', 'बिल चुनें'],
  'unitsLabel': ['units', 'यूनिट'],
  'notePh': ['Important notes', 'ज़रूरी नोट'],
};

String tr(String k) {
  final v = kDict[k] ?? _extra[k];
  if (v == null) return k;
  return v[gLang == 'hi' ? 1 : 0];
}
