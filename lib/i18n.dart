import 'dict.dart';

/// Current language code: 'en' or 'hi'. Set by AppData.
String gLang = 'en';

const Map<String, List<String>> _extra = {
  'cancel': ['Cancel', 'रद्द करें'],
  'deleteAsk': ['Delete this entry?', 'यह एंट्री हटाएं?'],
  'deletedT': ['Deleted', 'हटा दिया'],
  'stdRent': ['Standard monthly rent', 'हर महीने का तय किराया'],
  'stdRentHelp': [
    'Set it once. New months use it automatically, and you can still change it for any month.',
    'एक बार सेट करें। नए महीने इसी से भरेंगे, और किसी भी महीने के लिए बदल भी सकते हैं।'
  ],
  'adjPreview': ['Adjustment preview', 'हिसाब का पूर्वावलोकन'],
  'readDate': ['Current reading date', 'मौजूदा रीडिंग की तारीख'],
  'lastReadDate': ['Previous reading date', 'पिछली रीडिंग की तारीख'],
  'lastAuto': ['Previous reading (auto)', 'पिछली रीडिंग (अपने आप)'],
  'change': ['Change', 'बदलें'],
  'readingsOn': ['Readings', 'रीडिंग'],
  'cylAvgQ': ['How many days does one cylinder last at your home?', 'आपके घर में एक सिलेंडर कितने दिन चलता है?'],
  'cylNextOn': ['Next refill around', 'अगला रिफिल लगभग'],
  'cylSoon': ['Cylinder refill is due soon', 'सिलेंडर रिफिल जल्द चाहिए'],
  'cylOver': ['Cylinder refill time has passed', 'सिलेंडर रिफिल का समय निकल गया'],
  'cylAvgHist': ['Average of your refills', 'आपके रिफिल का औसत'],
  'useAvg': ['Use this', 'यही रखें'],
  'refillHist': ['Refill history', 'रिफिल का इतिहास'],
  'loanAmt': ['Loan amount ₹', 'लोन की राशि ₹'],
  'tenure': ['Tenure', 'अवधि'],
  'months': ['Months', 'महीने'],
  'years': ['Years', 'साल'],
  'totalEmisAuto': ['Total EMIs (auto)', 'कुल EMI (अपने आप)'],
  'firstDue': ['First EMI due date', 'पहली EMI की तारीख'],
  'lastDue': ['Last EMI due date', 'आखिरी EMI की तारीख'],
  'nextDue': ['Next EMI due', 'अगली EMI'],
  'schedule': ['EMI schedule', 'EMI की सूची'],
  'payYourEmi': ['Pay your EMI', 'अपनी EMI भरें'],
  'notYet': ['Not yet paid', 'अभी नहीं भरी'],
  'lapsed': ['Lapsed', 'छूट गई'],
  'forgot': ['Forgot to mark', 'मार्क करना भूल गए'],
  'dueToday': ['Due today', 'आज देय'],
  'overdue': ['Overdue', 'देर हो गई'],
  'emisPending': ['EMIs pending', 'EMI बाकी'],
  'pickStatus': ['What happened with this EMI?', 'इस EMI का क्या हुआ?'],
  'done': ['Done', 'हो गया'],
  'notDone': ['Not done yet', 'अभी बाकी'],
  'dueOpt': ['Due date (optional)', 'अंतिम तारीख (वैकल्पिक)'],
  'emiReminders': ['EMI reminders', 'EMI रिमाइंडर'],
  'reminders': ['Reminders', 'रिमाइंडर'],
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
