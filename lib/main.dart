import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'modem_client.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
        title: 'ZLT Tool',
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.teal),
        darkTheme: ThemeData(
            useMaterial3: true,
            colorSchemeSeed: Colors.teal,
            brightness: Brightness.dark),
        home: const LoginPage(),
      );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final host = TextEditingController(text: '192.168.70.1');
  final user = TextEditingController(text: 'user');
  final pass = TextEditingController();
  bool busy = false;
  String? err;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      host.text = p.getString('host') ?? host.text;
      user.text = p.getString('user') ?? user.text;
    });
  }

  Future<void> go() async {
    setState(() { busy = true; err = null; });
    final cl = ModemClient(host.text.trim(), user.text.trim(), pass.text);
    try {
      await cl.login();
      final p = await SharedPreferences.getInstance();
      await p.setString('host', host.text.trim());
      await p.setString('user', user.text.trim());
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => HomePage(client: cl)));
    } catch (e) {
      setState(() => err = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text('ZLT X28 Pro')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(padding: const EdgeInsets.all(20), shrinkWrap: true, children: [
              TextField(controller: host, decoration: const InputDecoration(labelText: 'Modem IP')),
              TextField(controller: user, decoration: const InputDecoration(labelText: 'User')),
              TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
              const SizedBox(height: 16),
              FilledButton(onPressed: busy ? null : go, child: Text(busy ? '...' : 'Login')),
              if (err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err!, style: const TextStyle(color: Colors.red))),
            ]),
          ),
        ),
      );
}

class HomePage extends StatelessWidget {
  final ModemClient client;
  const HomePage({super.key, required this.client});
  @override
  Widget build(BuildContext c) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('ZLT X28 Pro'),
            bottom: const TabBar(tabs: [Tab(text: 'Status'), Tab(text: 'Control'), Tab(text: 'Console')]),
          ),
          body: TabBarView(children: [
            StatusTab(client: client),
            ControlTab(client: client),
            ConsoleTab(client: client),
          ]),
        ),
      );
}

class StatusTab extends StatefulWidget {
  final ModemClient client;
  const StatusTab({super.key, required this.client});
  @override
  State<StatusTab> createState() => _StatusTabState();
}

class _StatusTabState extends State<StatusTab> {
  Map<String, String> data = {};
  String? err;
  Timer? t;

  @override
  void initState() {
    super.initState();
    poll();
    t = Timer.periodic(const Duration(seconds: 5), (_) => poll());
  }

  Future<void> poll() async {
    try {
      final d = await widget.client.status();
      if (mounted) setState(() { data = d; err = null; });
    } catch (e) {
      if (mounted) setState(() => err = '$e');
    }
  }

  @override
  void dispose() { t?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext c) => ListView(children: [
        if (err != null) ListTile(title: Text(err!, style: const TextStyle(color: Colors.red))),
        for (final e in data.entries) ListTile(dense: true, title: Text(e.key), trailing: Text(e.value)),
      ]);
}

class ControlTab extends StatefulWidget {
  final ModemClient client;
  const ControlTab({super.key, required this.client});
  @override
  State<ControlTab> createState() => _ControlTabState();
}

class _ControlTabState extends State<ControlTab> {
  final lte = TextEditingController(text: '1,3,7,8,20,38,40');
  final nr = TextEditingController(text: '78');
  final apn = TextEditingController();
  final apnName = TextEditingController(text: 'custom');
  final apnUser = TextEditingController();
  final apnPass = TextEditingController();
  String mode = 'AUTO';
  String msg = '';

  Future<void> exec(String a, [Map<String, String> v = const {}]) async {
    try {
      final r = await widget.client.run(a, v);
      setState(() => msg = r);
    } catch (e) {
      setState(() => msg = '$e');
    }
  }

  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Network mode', style: TextStyle(fontWeight: FontWeight.bold)),
        DropdownButton<String>(
          value: mode,
          items: const ['AUTO', '5G_SA', '5G_NSA', 'LTE']
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: (v) => setState(() => mode = v!),
        ),
        FilledButton(onPressed: () => exec('setMode', {'mode': mode}), child: const Text('Apply mode')),
        const Divider(height: 32),
        const Text('Band lock', style: TextStyle(fontWeight: FontWeight.bold)),
        TextField(controller: lte, decoration: const InputDecoration(labelText: 'LTE bands (comma separated)')),
        TextField(controller: nr, decoration: const InputDecoration(labelText: '5G NR bands')),
        FilledButton(onPressed: () => exec('setBands', {'lte': lte.text, 'nr': nr.text}), child: const Text('Apply bands')),
        const Divider(height: 32),
        const Text('APN', style: TextStyle(fontWeight: FontWeight.bold)),
        TextField(controller: apnName, decoration: const InputDecoration(labelText: 'Profile name')),
        TextField(controller: apn, decoration: const InputDecoration(labelText: 'APN')),
        TextField(controller: apnUser, decoration: const InputDecoration(labelText: 'APN user')),
        TextField(controller: apnPass, decoration: const InputDecoration(labelText: 'APN password')),
        FilledButton(
            onPressed: () => exec('setApn', {
                  'name': apnName.text, 'apn': apn.text,
                  'apnuser': apnUser.text, 'apnpass': apnPass.text, 'auth': 'none'}),
            child: const Text('Apply APN')),
        const Divider(height: 32),
        OutlinedButton(onPressed: () => exec('reboot'), child: const Text('Reboot modem')),
        const SizedBox(height: 12),
        SelectableText(msg),
      ]);
}

/// Raw request console: lets you probe endpoints while mapping the API.
class ConsoleTab extends StatefulWidget {
  final ModemClient client;
  const ConsoleTab({super.key, required this.client});
  @override
  State<ConsoleTab> createState() => _ConsoleTabState();
}

class _ConsoleTabState extends State<ConsoleTab> {
  final path = TextEditingController(text: '/');
  final body = TextEditingController();
  String method = 'GET';
  String out = '';

  Future<void> send() async {
    try {
      final r = await widget.client.raw(method, path.text,
          body: body.text.isEmpty ? null : body.text,
          headers: body.text.isEmpty ? {} : {'Content-Type': 'application/json'});
      setState(() => out = r);
    } catch (e) {
      setState(() => out = '$e');
    }
  }

  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          DropdownButton<String>(
            value: method,
            items: const ['GET', 'POST']
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: (v) => setState(() => method = v!),
          ),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: path, decoration: const InputDecoration(labelText: 'Path'))),
        ]),
        TextField(controller: body, maxLines: 3, decoration: const InputDecoration(labelText: 'Body (optional)')),
        const SizedBox(height: 8),
        FilledButton(onPressed: send, child: const Text('Send')),
        const SizedBox(height: 12),
        SelectableText(out),
      ]);
}
