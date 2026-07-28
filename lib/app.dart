import 'package:flutter/material.dart';

import 'data/app_store.dart';
import 'theme/app_theme.dart';
import 'ui/app_shell.dart';

class MomentApp extends StatefulWidget {
  const MomentApp({super.key, this.store});

  final AppStore? store;

  @override
  State<MomentApp> createState() => _MomentAppState();
}

class _MomentAppState extends State<MomentApp> {
  AppStore? _store;

  @override
  void initState() {
    super.initState();
    _store = widget.store;
    if (_store == null) _loadStore();
  }

  Future<void> _loadStore() async {
    final store = await AppStore.load();
    if (mounted) setState(() => _store = store);
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    return MaterialApp(
      title: '拾光',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: store == null
          ? const _LoadingView()
          : AnimatedBuilder(
              animation: store,
              builder: (context, _) => AppShell(store: store),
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
