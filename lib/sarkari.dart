import 'dart:async';
import 'package:http/http.dart' as http;
import 'data.dart';

/// Read-only, allow-listed reader for sarkariresult.com.
/// Only https on the allowed hosts is contacted. Redirects are followed by hand and each hop is checked.
/// No cookies or user data are sent, responses are size-capped, and only text is parsed.
const _hosts = {'www.sarkariresult.com', 'sarkariresult.com'};
const _maxBytes = 1500000;

bool isAllowedUrl(String u) {
  final x = Uri.tryParse(u);
  return x != null && x.scheme == 'https' && _hosts.contains(x.host) && x.userInfo.isEmpty;
}

class Found {
  final String title, url, last;
  final int level; // lowest qualification level found on the page, 0 = unknown
  Found(this.title, this.url, this.last, this.level);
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

/// New vacancies from the latest-jobs list, with the lowest qualification level of each.
Future<List<Found>> fetchVacancies(Set<String> skipUrls, {int maxDetails = 18}) async {
  const base = 'https://www.sarkariresult.com/latestjob/';
  final html = await _get(base);
  final out = <Found>[];
  var n = 0;
  for (final l in _links(html, base)) {
    if (skipUrls.contains(l.url)) continue;
    if (!RegExp(r'online form|recruitment|vacancy|apply|bharti', caseSensitive: false).hasMatch(l.title)) continue;
    if (n++ >= maxDetails) break;
    var level = 0;
    try {
      level = levelOf(_eligText(await _get(l.url)));
    } catch (_) {}
    final lm = RegExp(r'Last Date\s*:?\s*(\d{2})/(\d{2})/(\d{4})', caseSensitive: false).firstMatch(l.title);
    final last = lm == null ? '' : '${lm.group(3)}-${lm.group(2)}-${lm.group(1)}';
    final title = l.title.split('|').first.trim();
    out.add(Found(title, l.url, last, level));
  }
  return out;
}

/// Admit cards, results and answer keys that look like they belong to the given vacancy names.
Future<Map<String, List<UpdateHit>>> fetchUpdates(Map<String, String> idToName) async {
  final res = <String, List<UpdateHit>>{};
  const pages = {'admit': 'https://www.sarkariresult.com/admitcard/', 'result': 'https://www.sarkariresult.com/result/', 'key': 'https://www.sarkariresult.com/answerkey/'};
  for (final e in pages.entries) {
    String html;
    try {
      html = await _get(e.value);
    } catch (_) {
      continue;
    }
    for (final l in _links(html, e.value)) {
      for (final v in idToName.entries) {
        if (_same(v.value, l.title)) {
          (res[v.key] ??= []).add(UpdateHit(e.key, l.title.split('|').first.trim(), l.url));
        }
      }
    }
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
