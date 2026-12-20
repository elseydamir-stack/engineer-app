import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// غيّر القيمتين دول بعد ما ترفع السيرفر
const serverUrl = 'https://YOUR-SERVER.onrender.com';
const appToken = 'change-me';

const _tips = [
  'اشرح الفرق بين التوصيل على التوالي والتوازي',
  'ساعدني أحل مسألة في الميكانيكا',
  'إزاي أحسب حمل كمرة خرسانية بسيطة',
  'حوّل وحدات القياس بين النظام المتري والإنجليزي',
];

void main() => runApp(const EngineerApp());

class EngineerApp extends StatefulWidget {
  const EngineerApp({super.key});
  @override
  State<EngineerApp> createState() => _EngineerAppState();
}

class _EngineerAppState extends State<EngineerApp> {
  ThemeMode mode = ThemeMode.system;

  ThemeData _theme(Brightness b) {
    final dark = b == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      scaffoldBackgroundColor:
          dark ? const Color(0xFF0C1522) : const Color(0xFFF3F5F8),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFB45309),
        brightness: b,
      ).copyWith(
        primary: dark ? const Color(0xFFF2B84B) : const Color(0xFFB45309),
        onPrimary: dark ? const Color(0xFF1A1304) : Colors.white,
        surface: dark ? const Color(0xFF132033) : Colors.white,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: dark ? const Color(0xFFE6EDF5) : const Color(0xFF14202E),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مساعد الهندسة',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      builder: (c, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: ChatPage(
        onToggleTheme: (isDark) => setState(
            () => mode = isDark ? ThemeMode.light : ThemeMode.dark),
      ),
    );
  }
}

class Msg {
  final String role; // user | assistant | error
  final String text;
  Msg(this.role, this.text);
}

class ChatPage extends StatefulWidget {
  final void Function(bool isDark) onToggleTheme;
  const ChatPage({super.key, required this.onToggleTheme});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _msgs = <Msg>[];
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _ctrl.text).trim();
    if (text.isEmpty || _busy) return;
    _ctrl.clear();
    setState(() {
      _msgs.add(Msg('user', text));
      _busy = true;
    });
    _toBottom();
    try {
      final res = await http
          .post(
            Uri.parse('$serverUrl/chat'),
            headers: {
              'Content-Type': 'application/json',
              'X-App-Token': appToken,
            },
            body: jsonEncode({
              'messages': _msgs
                  .where((m) => m.role != 'error')
                  .map((m) => {'role': m.role, 'content': m.text})
                  .toList(),
            }),
          )
          .timeout(const Duration(seconds: 90));
      if (res.statusCode != 200) throw Exception(res.statusCode);
      final reply = jsonDecode(utf8.decode(res.bodyBytes))['reply'] as String;
      setState(() => _msgs.add(Msg('assistant', reply)));
    } catch (_) {
      setState(() => _msgs.add(Msg('error',
          'حصلت مشكلة في الاتصال. اتأكد من النت وابعت السؤال تاني.')));
    } finally {
      setState(() => _busy = false);
      _toBottom();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: const Text('مساعد الهندسة'),
        actions: [
          IconButton(
            tooltip: 'محادثة جديدة',
            icon: const Icon(Icons.add),
            onPressed: () => setState(_msgs.clear),
          ),
          IconButton(
            tooltip: 'تغيير الوضع',
            icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: () => widget.onToggleTheme(isDark),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: cs.outlineVariant),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _msgs.isEmpty ? _empty(cs) : _list(cs, isDark)),
            _composer(cs),
          ],
        ),
      ),
    );
  }

  Widget _empty(ColorScheme cs) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
      children: [
        const Text('أهلًا، أنا مساعدك الهندسي',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text('اكتب سؤالك وأنا أشرحه لك خطوة بخطوة.',
            style: TextStyle(color: cs.onSurface.withOpacity(.65))),
        const SizedBox(height: 28),
        Divider(height: 1, color: cs.outlineVariant),
        for (final t in _tips) ...[
          InkWell(
            onTap: () => _send(t),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
              child: SizedBox(width: double.infinity, child: Text(t)),
            ),
          ),
          Divider(height: 1, color: cs.outlineVariant),
        ],
      ],
    );
  }

  Widget _list(ColorScheme cs, bool isDark) {
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(16),
      itemCount: _msgs.length + (_busy ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == _msgs.length) {
          return Padding(
            padding: const EdgeInsetsDirectional.only(start: 17, bottom: 16),
            child: Text('بفكر...',
                style: TextStyle(color: cs.onSurface.withOpacity(.6))),
          );
        }
        final m = _msgs[i];
        if (m.role == 'user') {
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * .85),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1B2C45) : const Color(0xFFE3EAF4),
                borderRadius: const BorderRadiusDirectional.only(
                  topStart: Radius.circular(14),
                  topEnd: Radius.circular(14),
                  bottomEnd: Radius.circular(14),
                  bottomStart: Radius.circular(4),
                ),
              ),
              child: SelectableText(m.text,
                  style: const TextStyle(fontSize: 16, height: 1.6)),
            ),
          );
        }
        final isErr = m.role == 'error';
        return Container(
          margin: const EdgeInsets.only(bottom: 22),
          padding: const EdgeInsetsDirectional.only(start: 14),
          decoration: BoxDecoration(
            border: BorderDirectional(
                start: BorderSide(color: cs.primary, width: 3)),
          ),
          child: SelectableText(m.text,
              style: TextStyle(
                  fontSize: 16, height: 1.7, color: isErr ? cs.primary : null)),
        );
      },
    );
  }

  Widget _composer(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 6, 4),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.newline,
                decoration: const InputDecoration(
                  hintText: 'اكتب سؤالك الهندسي',
                  border: InputBorder.none,
                ),
              ),
            ),
            IconButton.filled(
              onPressed: _busy ? null : _send,
              icon: const Icon(Icons.arrow_upward),
              style: IconButton.styleFrom(
                backgroundColor: cs.primary,
                foregroundColor: cs.onPrimary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
