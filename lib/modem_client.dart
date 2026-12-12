import 'dart:convert';
import 'dart:io';

/// One HTTP call template. {placeholders} are filled from vars.
class ApiAction {
  final String method, path;
  final String? body;
  final Map<String, String> headers;
  const ApiAction(this.method, this.path,
      {this.body, this.headers = const {}});
}

/// Endpoint map for a firmware. Fill from the HAR capture, then everything
/// else in the app works unchanged. Values below are PLACEHOLDERS (unverified).
class ModemProfile {
  final String name;
  final Map<String, ApiAction> actions;
  /// Display label -> key in the JSON returned by the "status" action.
  final Map<String, String> statusKeys;
  const ModemProfile(this.name, this.actions, this.statusKeys);
}

const defaultProfile = ModemProfile(
  'ZLT X28 Pro (TEMPLATE - fill from HAR)',
  {
    // TODO: replace every path/body with what the real panel sends.
    'login': ApiAction('POST', '/TODO/login',
        body: '{"user":"{user}","password":"{pass}"}',
        headers: {'Content-Type': 'application/json'}),
    'status': ApiAction('GET', '/TODO/status'),
    'setBands': ApiAction('POST', '/TODO/set_bands',
        body: '{"lte":"{lte}","nr":"{nr}"}',
        headers: {'Content-Type': 'application/json'}),
    'setMode': ApiAction('POST', '/TODO/set_mode',
        body: '{"mode":"{mode}"}',
        headers: {'Content-Type': 'application/json'}),
    'setApn': ApiAction('POST', '/TODO/set_apn',
        body: '{"name":"{name}","apn":"{apn}","user":"{apnuser}","pass":"{apnpass}","auth":"{auth}"}',
        headers: {'Content-Type': 'application/json'}),
    'reboot': ApiAction('POST', '/TODO/reboot'),
  },
  {
    'Operator': 'operator',
    'Network': 'network_type',
    'Band': 'band',
    'RSRP': 'rsrp',
    'RSRQ': 'rsrq',
    'SINR': 'sinr',
    'Cell ID': 'cell_id',
    'PLMN': 'plmn',
    'SIM': 'sim_status',
  },
);

class ModemClient {
  final String host;
  final String user, pass;
  ModemProfile profile;
  final HttpClient _http = HttpClient();
  final Map<String, String> _cookies = {};

  ModemClient(this.host, this.user, this.pass, [this.profile = defaultProfile]) {
    // Modem uses a self-signed cert: trust it ONLY for this host.
    _http.badCertificateCallback = (c, h, p) => h == host;
    _http.connectionTimeout = const Duration(seconds: 8);
  }

  String _fill(String s, Map<String, String> v) {
    var out = s;
    v.forEach((k, val) => out = out.replaceAll('{$k}', val));
    return out;
  }

  Future<String> raw(String method, String path,
      {String? body, Map<String, String> headers = const {}}) async {
    final req = await _http.openUrl(method, Uri.parse('https://$host$path'));
    headers.forEach(req.headers.set);
    if (_cookies.isNotEmpty) {
      req.headers.set(
          'Cookie', _cookies.entries.map((e) => '${e.key}=${e.value}').join('; '));
    }
    if (body != null) req.add(utf8.encode(body));
    final res = await req.close();
    for (final c in res.cookies) {
      _cookies[c.name] = c.value;
    }
    final text = await res.transform(utf8.decoder).join();
    if (res.statusCode >= 400) {
      throw HttpException('HTTP ${res.statusCode}: $text');
    }
    return text;
  }

  Future<String> run(String action, [Map<String, String> vars = const {}]) {
    final a = profile.actions[action];
    if (a == null) throw StateError('Unknown action: $action');
    return raw(a.method, _fill(a.path, vars),
        body: a.body == null ? null : _fill(a.body!, vars),
        headers: a.headers);
  }

  Future<void> login() =>
      run('login', {'user': user, 'pass': pass}).then((_) {});

  Future<Map<String, String>> status() async {
    final text = await run('status');
    final j = jsonDecode(text);
    final out = <String, String>{};
    profile.statusKeys.forEach((label, key) {
      if (j is Map && j[key] != null) out[label] = '${j[key]}';
    });
    return out;
  }

  void close() => _http.close(force: true);
}
