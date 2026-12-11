import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/intruder_service.dart';
import '../services/settings_service.dart';

/// First-run setup (real PIN + fake PIN) and normal unlock (PIN or password).
class LockScreen extends StatefulWidget {
  final AuthService auth;
  final AppSettings settings;
  final Future<void> Function(UnlockResult) onUnlocked;
  const LockScreen({
    super.key,
    required this.auth,
    required this.settings,
    required this.onUnlocked,
  });

  @override
  State<LockScreen> createState() => _LockScreenState();
}

enum _Step { loading, createPin, confirmPin, createDecoy, unlock }

class _LockScreenState extends State<LockScreen> {
  _Step _step = _Step.loading;
  String _entered = '';
  String _firstPin = '';
  String _realPin = '';
  String _message = '';
  bool _busy = false;
  final TextEditingController _pw = TextEditingController();

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final done = await widget.auth.isSetup();
    if (!mounted) return;
    setState(() => _step = done ? _Step.unlock : _Step.createPin);
    if (done && widget.settings.biometric) _tryBiometrics();
  }

  Future<void> _tryBiometrics() async {
    final r = await widget.auth.unlockWithBiometrics();
    if (r.ok) await widget.onUnlocked(r);
  }

  bool get _usePasswordUi =>
      _step == _Step.unlock && widget.settings.lockType == 'password';

  String get _title => switch (_step) {
        _Step.createPin => 'Naya PIN banayein (6 digit)',
        _Step.confirmPin => 'PIN dobara daalein',
        _Step.createDecoy => 'Fake PIN banayein (khaali vault kholega)',
        _Step.unlock =>
          widget.settings.lockType == 'password' ? 'Password daalein' : 'PIN daalein',
        _Step.loading => '',
      };

  void _tap(String d) {
    if (_busy || _entered.length >= 6) return;
    setState(() {
      _entered += d;
      _message = '';
    });
    if (_entered.length == 6) _submit(_entered);
  }

  void _back() {
    if (_entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  void _submitPassword() {
    final p = _pw.text;
    if (p.isEmpty || _busy) return;
    _pw.clear();
    _submit(p);
  }

  Future<void> _submit(String value) async {
    setState(() => _busy = true);
    switch (_step) {
      case _Step.createPin:
        _firstPin = value;
        _go(_Step.confirmPin);
      case _Step.confirmPin:
        if (value != _firstPin) {
          _go(_Step.createPin, msg: 'PIN match nahi hua, dobara try karein');
        } else {
          _realPin = value;
          _go(_Step.createDecoy);
        }
      case _Step.createDecoy:
        if (value == _realPin) {
          _go(_Step.createDecoy, msg: 'Fake PIN asli PIN se alag hona chahiye');
        } else {
          await widget.auth.setup(real: _realPin, decoy: value);
          await widget.settings.update(() => widget.settings.lockType = 'pin');
          _go(_Step.unlock);
        }
      case _Step.unlock:
        final r = await widget.auth.unlockWith(value);
        if (r.ok) {
          await widget.onUnlocked(r);
        } else {
          if (r.wrong && widget.settings.intruderSelfie) {
            // Fire and forget: the photo is taken while the error shows.
            widget.auth.realKey().then(IntruderService.capture);
          }
          if (r.lockedFor != null) {
            _go(_Step.unlock,
                msg: 'Bahut zyada galat try. ${r.lockedFor!.inSeconds}s baad try karein');
          } else {
            _go(_Step.unlock, msg: 'Galat ${widget.settings.lockType == 'password' ? 'password' : 'PIN'}');
          }
        }
      case _Step.loading:
        break;
    }
  }

  void _go(_Step s, {String msg = ''}) {
    if (!mounted) return;
    setState(() {
      _step = s;
      _entered = '';
      _message = msg;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_step == _Step.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            const Icon(Icons.lock_outline, size: 56),
            const SizedBox(height: 16),
            Text(_title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 20),
            if (_usePasswordUi)
              _passwordBody()
            else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  6,
                  (i) => Container(
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _entered.length ? primary : Colors.transparent,
                      border: Border.all(color: primary),
                    ),
                  ),
                ),
              ),
            ],
            SizedBox(
              height: 40,
              child: Center(
                child: Text(
                  _message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
            if (!_usePasswordUi) _keypad(),
            const Spacer(),
          ],
        ),
      ),
    );
  }

  Widget _passwordBody() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _pw,
              obscureText: true,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submitPassword(),
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Fingerprint',
            onPressed: widget.settings.biometric ? _tryBiometrics : null,
            icon: const Icon(Icons.fingerprint),
          ),
          FilledButton(
            onPressed: _busy ? null : _submitPassword,
            child: const Text('Open'),
          ),
        ],
      ),
    );
  }

  Widget _keypad() {
    Widget key(String label, {VoidCallback? onTap, IconData? icon}) {
      return Padding(
        padding: const EdgeInsets.all(6),
        child: SizedBox(
          width: 72,
          height: 72,
          child: TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(shape: const CircleBorder()),
            child: icon != null
                ? Icon(icon)
                : Text(label, style: const TextStyle(fontSize: 26)),
          ),
        ),
      );
    }

    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];
    final showFinger = _step == _Step.unlock && widget.settings.biometric;
    return Column(
      children: [
        for (final r in rows)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [for (final d in r) key(d, onTap: () => _tap(d))],
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            showFinger
                ? key('', icon: Icons.fingerprint, onTap: _tryBiometrics)
                : key(''),
            key('0', onTap: () => _tap('0')),
            key('', icon: Icons.backspace_outlined, onTap: _back),
          ],
        ),
      ],
    );
  }
}
