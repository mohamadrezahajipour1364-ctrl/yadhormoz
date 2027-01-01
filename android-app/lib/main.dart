import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const YadHormozApp());

class YadHormozApp extends StatelessWidget {
  const YadHormozApp({super.key});

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFB58A45);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'یاد هرمز',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF101010),
        colorScheme: ColorScheme.fromSeed(
          seedColor: gold,
          brightness: Brightness.dark,
          surface: const Color(0xFF191919),
        ),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const siteUrl = 'https://yadhormoz.ir';
  static const gold = Color(0xFFB58A45);

  bool loading = true;
  String error = '';
  Map<String, dynamic> home = {};

  @override
  void initState() {
    super.initState();
    loadHome();
  }

  Future<void> loadHome() async {
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final response = await http
          .get(Uri.parse('$siteUrl/wp-json/yadhormoz-mobile/v1/home'))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic> || data['ok'] != true) {
        throw Exception('Invalid API response');
      }
      if (mounted) setState(() => home = data);
    } catch (_) {
      if (mounted) {
        setState(() {
          error =
              'اطلاعات سایت دریافت نشد. افزونه اتصال باید روی وردپرس نصب و فعال شود.';
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  List<Map<String, dynamic>> items(String key) {
    final value = home[key];
    if (value is! List) return [];
    return value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Widget section(String title, String key) {
    final data = items(key);
    if (data.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  color: gold, fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          ...data.map((item) => Card(
                color: const Color(0xFF1D1D1D),
                child: ListTile(
                  leading: item['image'] is String && (item['image'] as String).isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            item['image'],
                            width: 54,
                            height: 54,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                                Icons.photo_outlined,
                                color: gold),
                          ),
                        )
                      : const Icon(Icons.favorite_border, color: gold),
                  title: Text((item['title'] ?? '').toString()),
                  subtitle: Text(
                    (item['excerpt'] ?? '').toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_left, color: gold),
                  onTap: () {
                    final url = item['url']?.toString() ?? '';
                    if (url.isNotEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('نمایش جزئیات این بخش در مرحله بعد اضافه می‌شود.'),
                        ),
                      );
                    }
                  },
                ),
              )),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hero = home['hero'] is Map
        ? Map<String, dynamic>.from(home['hero'] as Map)
        : <String, dynamic>{};
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('یاد هرمز'),
          centerTitle: true,
          backgroundColor: const Color(0xFF191919),
          foregroundColor: gold,
          actions: [
            IconButton(
              tooltip: 'تازه‌سازی',
              onPressed: loading ? null : loadHome,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          child: loading
              ? const Center(child: CircularProgressIndicator(color: gold))
              : error.isNotEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.cloud_off, size: 48, color: gold),
                            const SizedBox(height: 16),
                            Text(error, textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: loadHome,
                              child: const Text('تلاش دوباره'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(18),
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 22, vertical: 34),
                          decoration: BoxDecoration(
                            color: const Color(0xFF202020),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                                color: gold.withValues(alpha: 0.55)),
                          ),
                          child: Column(
                            children: [
                              const Icon(Icons.local_florist_outlined,
                                  size: 54, color: gold),
                              const SizedBox(height: 14),
                              Text(
                                (hero['title'] ?? 'یادشان همیشه جاودان').toString(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: gold,
                                  fontSize: 25,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                (hero['text'] ??
                                        'به یاد درگذشتگان عزیز؛ با احترام و مهر')
                                    .toString(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Colors.white70, height: 1.8),
                              ),
                            ],
                          ),
                        ),
                        section('جدیدترین صفحات یادبود', 'memorials'),
                        section('چهره‌های ماندگار', 'people'),
                        section('جدیدترین اعلامیه‌ها', 'announcements'),
                        section('تبلیغات', 'advertisements'),
                        section('جدیدترین مقالات', 'articles'),
                        const SizedBox(height: 28),
                        const Center(
                          child: Text(
                            'یاد هرمز | یاد و خاطره عزیزان، همیشه ماندگار است',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white54),
                          ),
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}
