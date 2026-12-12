import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:turnoff/services/native_service.dart';

const neon = Color(0xFF39FF88);

void main() => runApp(MaterialApp(
  debugShowCheckedModeBanner: false,
  title: 'Turn Off',
  theme: ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'monospace',
    scaffoldBackgroundColor: Colors.black,
    colorScheme: const ColorScheme.dark(
        primary: neon, onPrimary: Colors.black, surface: Colors.black),
  ),
  home: const HomePage(),
));

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final _native = NativeService();
  bool _enabled = false;
  bool _listening = false;
  bool _loading = true;
  String? _error;
  Map<String, bool> _features = {};
  bool _dialogOpen = false;

  Future<void> _askAccessibility() async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    final open = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Accessibility is off'),
        content: const Text(
            'Voice commands need it. In the next screen, find "turnoff" '
                '(it may be under "Installed apps") and switch it on.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Later')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Open settings')),
        ],
      ),
    );
    _dialogOpen = false;
    if (open == true) await _openAccessibility();
  }

  static const _labels = {
    'open': ['Open apps', 'jarvis open <app>'],
    'close': ['Close to home', 'jarvis close'],
    'back': ['Go back', 'jarvis go back'],
    'lock': ['Lock screen', 'jarvis lock screen'],
    'flash': ['Flashlight', 'jarvis flashlight on / off'],
    'data': ['Mobile data (opens panel)', 'jarvis mobile data'],
    'call': ['Make a call', 'jarvis call <name or number>'],
  };

  Widget _panel(Widget child) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
        border: Border.all(color: neon.withAlpha(120)),
        borderRadius: BorderRadius.circular(4)),
    child: Material(color: const Color(0xFF07130C), child: child),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _refresh();
  }

  String _describe(Object e) =>
      e is PlatformException ? (e.message ?? e.code) : e.toString();

  Future<void> _refresh() async {
    try {
      final e = await _native.isEnabled();
      var l = false;
      var f = <String, bool>{};
      if (e) {
        l = await _native.isListening();
        f = await _native.getFeatures();
      }
      if (!mounted) return;
      setState(() {
        _enabled = e;
        _listening = l;
        _features = f;
        _error = null;
        _loading = false;
      });
      if (!e) _askAccessibility();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _describe(e);
        _loading = false;
      });
    }
  }

  Future<void> _retry() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await _refresh();
  }

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _openAccessibility() async {
    try {
      await _native.openAccessibility();
    } catch (e) {
      if (mounted) _message('Could not open settings: ${_describe(e)}');
    }
  }

  Future<void> _openBattery() async {
    try {
      await _native.openBatterySettings();
    } catch (e) {
      if (mounted) _message('Could not open settings: ${_describe(e)}');
    }
  }

  Future<void> _toggle(bool on) async {
    try {
      if (on) {
        final mic = await Permission.microphone.request();
        await Permission.notification.request();
        if (!mic.isGranted) {
          if (mounted) _message('Allow microphone access in app settings');
          return;
        }
        await _native.startListening();
      } else {
        await _native.stopListening();
      }
    } catch (e) {
      if (mounted) _message('Could not change listening: ${_describe(e)}');
    }
    await _refresh();
  }

  Future<void> _setFeature(String key, bool on) async {
    try {
      if (on && key == 'call') {
        final phone = await Permission.phone.request();
        final contacts = await Permission.contacts.request();
        if (mounted && (!phone.isGranted || !contacts.isGranted)) {
          _message([
            if (!phone.isGranted) 'No phone permission: calls open the dialer',
            if (!contacts.isGranted) 'No contacts permission: only numbers work',
          ].join('. '));
        }
      }
      await _native.setFeature(key, on);
    } catch (e) {
      if (mounted) _message('Could not save: ${_describe(e)}');
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('> VOICE_CONTROL')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_loading) const LinearProgressIndicator(),
        Text(
          _listening ? '[ ONLINE ] listening' : '[ OFFLINE ] standby',
          style: TextStyle(
              fontSize: 20, color: _listening ? neon : Colors.redAccent),
        ),
        const SizedBox(height: 16),
        if (_error != null)
          _panel(ListTile(
            title: const Text('Something went wrong'),
            subtitle: Text(_error!),
            trailing: FilledButton(
                onPressed: _retry, child: const Text('Retry')),
          )),
        if (!_enabled && _error == null && !_loading)
          _panel(ListTile(
            title: const Text('Accessibility is off'),
            trailing: FilledButton(
                onPressed: _openAccessibility, child: const Text('Open')),
          )),
        _panel(SwitchListTile(
          title: const Text('Master: listen in background'),
          value: _listening,
          onChanged: _enabled ? _toggle : null,
        )),
        for (final item in _labels.entries)
          _panel(SwitchListTile(
            title: Text(item.value[0]),
            subtitle: Text('\$ ${item.value[1]}'),
            value: _features[item.key] ?? true,
            onChanged: _enabled ? (on) => _setFeature(item.key, on) : null,
          )),
        _panel(ListTile(
          title: const Text('Battery settings'),
          subtitle: const Text('Set this app to "Unrestricted"'),
          onTap: _openBattery,
        )),
      ],
    ),
  );
}