import 'package:flutter/material.dart';

import '../services/auth_service.dart';

/// First-run setup (real PIN + decoy PIN) and normal unlock, in one screen.
class LockScreen extends StatefulWidget {
  final AuthService auth;
  final Future<void> Function(UnlockResult) onUnlocked;
  const LockScreen({super.key, required this.auth, required this.onUnlocked});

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

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final done = await widget.auth.isSetup();
    if (!mounted) return;
    setState(() => _step = done ? _Step.unlock : _Step.createPin);
    if (done) _tryBiometrics();
  }

  Future<void> _tryBiometrics() async {
    final r = await widget.auth.unlockWithBiometrics();
    if (r.ok) await widget.onUnlocked(r);
  }

  String get _title => switch (_step) {
        _Step.createPin => 'Naya PIN banayein (6 digit)',
        _Step.confirmPin => 'PIN dobara daalein',
        _Step.createDecoy => 'Fake PIN banayein (khaali vault kholega)',
        _Step.unlock => 'PIN daalein',
        _Step.loading => '',
      };

  void _tap(String d) {
    if (_busy || _entered.length >= 6) return;
    setState(() {
      _entered += d;
      _message = '';
    });
    if (_entered.length == 6) _submit();
  }

  void _back() {
    if (_entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  Future<void> _submit() async {
    final pin = _entered;
    setState(() => _busy = true);
    switch (_step) {
      case _Step.createPin:
        _firstPin = pin;
        _go(_Step.confirmPin);
      case _Step.confirmPin:
        if (pin != _firstPin) {
          _go(_Step.createPin, msg: 'PIN match nahi hua, dobara try karein');
        } else {
          _realPin = pin;
          _go(_Step.createDecoy);
        }
      case _Step.createDecoy:
        if (pin == _realPin) {
          _go(_Step.createDecoy, msg: 'Fake PIN asli PIN se alag hona chahiye');
        } else {
          await widget.auth.setup(pin: _realPin, decoyPin: pin);
          _go(_Step.unlock);
        }
      case _Step.unlock:
        final r = await widget.auth.unlockWithPin(pin);
        if (r.ok) {
          await widget.onUnlocked(r);
        } else if (r.lockedFor != null) {
          _go(_Step.unlock,
              msg: 'Bahut zyada galat try. ${r.lockedFor!.inSeconds}s baad try karein');
        } else {
          _go(_Step.unlock, msg: 'Galat PIN');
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
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            const Icon(Icons.lock_outline, size: 56),
            const SizedBox(height: 16),
            Text(_title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 20),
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
                    color: i < _entered.length
                        ? Theme.of(context).colorScheme.primary
                        : Colors.transparent,
                    border: Border.all(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: Center(
                child: Text(
                  _message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
            _keypad(),
            const Spacer(),
          ],
        ),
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
            _step == _Step.unlock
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
