import 'package:flutter/material.dart';

import 'data/app_store.dart';
import 'services/api_client.dart';
import 'services/session_store.dart';
import 'theme/app_theme.dart';
import 'ui/app_shell.dart';
import 'ui/screens/login_page.dart';

class MomentApp extends StatefulWidget {
  const MomentApp({super.key, this.store});

  final AppStore? store;

  @override
  State<MomentApp> createState() => _MomentAppState();
}

class _MomentAppState extends State<MomentApp> with WidgetsBindingObserver {
  AppStore? _store;
  late final SessionStore _sessionStore;
  late final ApiClient _apiClient;
  UserSession? _session;
  bool _checkingSession = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionStore = SessionStore();
    _apiClient = ApiClient(_sessionStore);
    _store = widget.store;
    if (_store == null) {
      _restoreSession();
    } else {
      _checkingSession = false;
    }
  }

  Future<void> _restoreSession() async {
    final session = await _sessionStore.read();
    if (!mounted) return;
    if (session == null) {
      setState(() => _checkingSession = false);
      return;
    }
    await _openStore(session);
  }

  Future<void> _openStore(UserSession session) async {
    setState(() {
      _session = session;
      _checkingSession = true;
    });
    final store = await AppStore.load(
      apiClient: _apiClient,
      userId: session.userId,
      username: session.username,
      seedIfEmpty: false,
    );
    if (!mounted) {
      store.dispose();
      return;
    }
    setState(() {
      _store = store;
      _checkingSession = false;
    });
  }

  Future<void> _logout() async {
    await _apiClient.logout();
    final store = _store;
    setState(() {
      _store = null;
      _session = null;
      _checkingSession = false;
    });
    store?.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _store?.sync();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.store == null) _store?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '拾光',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: _buildHome(),
    );
  }

  Widget _buildHome() {
    final store = _store;
    if (_checkingSession) return const _LoadingView();
    if (_session == null && widget.store == null) {
      return LoginPage(apiClient: _apiClient, onLoggedIn: _openStore);
    }
    if (store == null) return const _LoadingView();
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) => AppShell(
        store: store,
        onLogout: widget.store == null ? _logout : null,
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '拾',
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 16),
            SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      ),
    );
  }
}
