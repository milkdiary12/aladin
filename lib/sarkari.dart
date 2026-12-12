import 'dart:async';
import 'package:http/http.dart' as http;
import 'data.dart';

/// Read-only, allow-listed reader for sarkariresult.com.
/// Only https on the allowed hosts is contacted. Redirects are followed by hand and each hop is checked.
/// No cookies or user data are sent, responses are size-capped, and only text is parsed.
const _hosts = {'www.sarkariresult.com', 'sarkariresult.com', 'www.sarkariresult.app', 'sarkariresult.app', 'sarkariresult.com.cm', 'www.sarkariresult.com.cm'};
const _maxBytes = 1500000;

bool isAllowedUrl(String u) {
  final x = Uri.tryParse(u);
  return x != null && x.scheme == 'https' && _hosts.contains(x.host) && x.userInfo.isEmpty;
}

class Found {
  final String title, url, last;
  final int level; // lowest qualification level found on the page, 0 = unknown
  final Set<String> streams; // streams named on the page; empty = none named or open to any
  Found(this.title, this.url, this.last, this.level, this.streams);
}

/// The sources that are read. Paths that do not exist on a site are skipped quietly.
class _Src {
  final String base;
  final List<String> jobs, admit, result, key;
  const _Src(this.base, this.jobs, this.admit, this.result, this.key);
}

const _sources = [
  _Src('https://www.sarkariresult.com', ['/latestjob/'], ['/admitcard/'], ['/result/'], ['/answerkey/']),
  _Src('https://www.sarkariresult.app', ['/latestjob/', '/latest-jobs/'], ['/admitcard/', '/admit-card/'], ['/result/'], ['/answerkey/', '/answer-key/']),
  _Src('https://sarkariresult.com.cm', ['/latest-jobs/'], ['/admit-card/'], ['/result/'], ['/answer-key/']),
];

const _streamWords = {
  'arts': r'\b(b\.?a\b|arts|humanities)',
  'commerce': r'commerce|b\.?com\b|accountan',
  'science': r'b\.?sc\b|\bscience|physics|chemistry|mathematics|statistics',
  'engg': r'\bb\.?e\b|b\.?tech|engineering',
  'civil': r'civil',
  'mech': r'mechanical',
  'elec': r'electrical',
  'electronics': r'electronic|telecom',
  'cs': r'computer|\bit\b|\bbca\b|\bmca\b|information technology|software',
  'law': r'\blaw\b|\bllb\b',
  'edu': r'b\.?ed\b|education|teaching|d\.?el\.?ed',
  'agri': r'agricultur|horticultur|forestry',
  'mgmt': r'management|\bmba\b|\bbba\b',
  'medical': r'mbbs|medical|nursing|pharma|\bbds\b|ayush|paramedical',
};

/// Streams named in the eligibility text. Empty when it says "any stream" or names none.
Set<String> streamsOf(String text) {
  final t = text.toLowerCase();
  if (RegExp(r'any (stream|discipline|subject|degree|recognized|recognised|graduate)|all streams').hasMatch(t)) return {};
  final out = <String>{};
  _streamWords.forEach((k, re) {
    if (RegExp(re).hasMatch(t)) out.add(k);
  });
  return out;
}

/// True when a vacancy's streams suit the user's streams. Engineering covers its branches.
bool streamFits(Set<String> need, Set<String> mine) {
  if (need.isEmpty || mine.isEmpty) return true;
  final own = {...mine};
  if (own.contains('engg')) own.addAll({'civil', 'mech', 'elec', 'electronics', 'cs'});
  if (own.contains('cs')) own.add('engg');
  return need.intersection(own).isNotEmpty;
}

class UpdateHit {
  final String type, title, url;
  UpdateHit(this.type, this.title, this.url);
}

Future<String> _get(String url) async {
  var u = url;
  final client = http.Client();
  try {
    for (var hop = 0; hop < 4; hop++) {
      if (!isAllowedUrl(u)) throw StateError('blocked');
      final req = http.Request('GET', Uri.parse(u))
        ..followRedirects = false
        ..headers['User-Agent'] = 'Mozilla/5.0 (Android) ALADIN+'
        ..headers['Accept'] = 'text/html';
      final res = await client.send(req).timeout(const Duration(seconds: 15));
      if (res.isRedirect && res.headers['location'] != null) {
        u = Uri.parse(u).resolve(res.headers['location']!).toString();
        await res.stream.drain();
        continue;
      }
      if (res.statusCode != 200) throw StateError('status ${res.statusCode}');
      final bytes = <int>[];
      await for (final c in res.stream.timeout(const Duration(seconds: 20))) {
        bytes.addAll(c);
        if (bytes.length > _maxBytes) break;
      }
      return String.fromCharCodes(bytes);
    }
    throw StateError('redirects');
  } finally {
    client.close();
  }
}

String _clean(String s, [int max = 160]) {
  var t = s.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll('&amp;', '&').replaceAll('&nbsp;', ' ').replaceAll('&#8211;', '-').replaceAll('&quot;', '"').replaceAll('&#039;', "'").replaceAll(RegExp(r'[\u0000-\u001f]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.length > max) t = t.substring(0, max);
  return t;
}

class _Link {
  final String title, url;
  _Link(this.title, this.url);
}

List<_Link> _links(String html, String base) {
  final out = <_Link>[];
  final seen = <String>{};
  for (final m in RegExp(r'<a\s[^>]*href="([^"]+)"[^>]*>(.*?)</a>', caseSensitive: false, dotAll: true).allMatches(html)) {
    final href = m.group(1)!;
    if (href.startsWith('#')) continue;
    final abs = Uri.parse(base).resolve(href).toString();
    if (!isAllowedUrl(abs) || Uri.parse(abs).path.length < 6) continue;
    final t = _clean(m.group(2)!);
    if (t.length < 8 || !seen.add(abs)) continue;
    out.add(_Link(t, abs));
  }
  return out;
}

/// Qualification level words -> level. 1 10th, 2 12th/ITI, 3 diploma, 4 graduate, 5 master, 6 PhD.
int levelOf(String text) {
  final t = text.toLowerCase();
  final found = <int>[];
  if (RegExp(r'\b(10th|class x\b|matric|high school|ssc exam)').hasMatch(t)) found.add(1);
  if (RegExp(r'(12th|10\s*\+\s*2|intermediate|\bi\.?t\.?i\b|higher secondary)').hasMatch(t)) found.add(2);
  if (RegExp(r'diploma|polytechnic').hasMatch(t)) found.add(3);
  if (RegExp(r'graduat|bachelor|b\.?sc|b\.?tech|b\.?e\b|b\.?com|\bb\.?a\b|degree').hasMatch(t)) found.add(4);
  if (RegExp(r'master|post graduat|m\.?sc|m\.?tech|m\.?com|\bm\.?a\b|mba').hasMatch(t)) found.add(5);
  if (RegExp(r'ph\.?d|doctorate').hasMatch(t)) found.add(6);
  if (found.isEmpty) return 0;
  found.sort();
  return found.first;
}

String _eligText(String html) {
  final t = _clean(html, 400000);
  final i = t.toLowerCase().indexOf('eligib');
  if (i < 0) {
    final j = t.toLowerCase().indexOf('qualification');
    return j < 0 ? '' : t.substring(j, (j + 700).clamp(0, t.length));
  }
  return t.substring(i, (i + 900).clamp(0, t.length));
}

Set<String> _words(String s) {
  const stop = {'online', 'form', '2025', '2026', '2027', 'apply', 'recruitment', 'various', 'post', 'posts', 'vacancy', 'notification', 'admit', 'card', 'result', 'answer', 'key', 'exam', 'date', 'out', 'download', 'the', 'for', 'and', 'of'};
  return s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').split(' ').where((w) => w.length > 1 && !stop.contains(w)).toSet();
}

bool _same(String a, String b) {
  final x = _words(a), y = _words(b);
  if (x.isEmpty || y.isEmpty) return false;
  final inter = x.intersection(y).length;
  return inter / (x.length < y.length ? x.length : y.length) >= .75 && inter >= 2;
}

String _lastDateOf(String text) {
  const mon = {'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6, 'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12};
  final m = RegExp(r'Last Date[^0-9]{0,40}(\d{1,2})[/\-. ]+(\d{1,2}|[A-Za-z]{3,9})[/\-., ]+(\d{4})', caseSensitive: false).firstMatch(text);
  if (m == null) return '';
  final d = int.parse(m.group(1)!);
  final mg = m.group(2)!;
  final mo = int.tryParse(mg) ?? mon[mg.toLowerCase().substring(0, 3)] ?? 0;
  final y = int.parse(m.group(3)!);
  if (mo < 1 || mo > 12 || d < 1 || d > 31) return '';
  return '$y-${mo.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
}

Future<List<Found>> _fromSource(_Src src, Set<String> skipUrls, int maxDetails) async {
  final out = <Found>[];
  var n = 0;
  for (final path in src.jobs) {
    String html;
    try {
      html = await _get('${src.base}$path');
    } catch (_) {
      continue;
    }
    for (final l in _links(html, '${src.base}$path')) {
      if (skipUrls.contains(l.url)) continue;
      if (!RegExp(r'online form|recruitment|vacancy|apply|bharti', caseSensitive: false).hasMatch(l.title)) continue;
      if (RegExp(r'admit card|result|answer key|syllabus', caseSensitive: false).hasMatch(l.title)) continue;
      if (n++ >= maxDetails) break;
      var level = 0, last = '';
      var streams = <String>{};
      try {
        final page = _clean(await _get(l.url), 400000);
        final el = _eligText(page);
        level = levelOf(el);
        streams = streamsOf(el);
        last = _lastDateOf(page);
      } catch (_) {}
      if (last.isEmpty) {
        final lm = RegExp(r'Last Date\s*:?\s*(\d{2})/(\d{2})/(\d{4})', caseSensitive: false).firstMatch(l.title);
        if (lm != null) last = '${lm.group(3)}-${lm.group(2)}-${lm.group(1)}';
      }
      out.add(Found(l.title.split('|').first.trim(), l.url, last, level, streams));
    }
    if (out.isNotEmpty) break; // first working path of a source is enough
  }
  return out;
}

/// New vacancies from all sources. The same vacancy listed on several sites is kept once.
Future<List<Found>> fetchVacancies(Set<String> skipUrls, {int maxDetails = 10}) async {
  final parts = await Future.wait(_sources.map((s) => _fromSource(s, skipUrls, maxDetails).catchError((_) => <Found>[])));
  final out = <Found>[];
  for (final p in parts) {
    for (final f in p) {
      if (out.any((o) => _same(o.title, f.title))) continue;
      out.add(f);
    }
  }
  return out;
}

/// Admit cards, results, answer keys and corrections that look like they belong to the given vacancy names.
Future<Map<String, List<UpdateHit>>> fetchUpdates(Map<String, String> idToName) async {
  final res = <String, List<UpdateHit>>{};
  final jobs = <Future<void>>[];
  void add(String type, String url, String id, String title) {
    final list = res[id] ??= [];
    if (list.any((h) => h.url == url || (h.type == type && _same(h.title, title)))) return;
    list.add(UpdateHit(type, title, url));
  }

  Future<void> scan(String type, String base, String path) async {
    String html;
    try {
      html = await _get('$base$path');
    } catch (_) {
      return;
    }
    for (final l in _links(html, '$base$path')) {
      final t = RegExp(r'correction|edit form', caseSensitive: false).hasMatch(l.title) ? 'corr' : type;
      for (final v in idToName.entries) {
        if (_same(v.value, l.title)) add(t, l.url, v.key, l.title.split('|').first.trim());
      }
    }
  }

  for (final s in _sources) {
    for (final p in s.admit) {
      jobs.add(scan('admit', s.base, p));
    }
    for (final p in s.result) {
      jobs.add(scan('result', s.base, p));
    }
    for (final p in s.key) {
      jobs.add(scan('key', s.base, p));
    }
    for (final p in s.jobs) {
      jobs.add(scan('job', s.base, p));
    }
  }
  await Future.wait(jobs);
  for (final l in res.values) {
    l.removeWhere((h) => h.type == 'job');
  }
  return res;
}

/// Highest level the user has, from the saved qualification keys.
int userLevel(List<dynamic> keys) {
  const m = {'q10': 1, 'q12': 2, 'qDip': 3, 'qUG': 3, 'qGrad': 4, 'qMaster': 5, 'qPM': 6};
  var hi = 0;
  for (final k in keys) {
    final v = m[k] ?? 0;
    if (v > hi) hi = v;
  }
  return hi;
}

String nowStamp() => '${todayS()} ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}';
