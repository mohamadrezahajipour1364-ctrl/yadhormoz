import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const YadHormozApp());
}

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
        fontFamily: 'Vazirmatn',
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
  String connectionMessage = 'برای بررسی ارتباط، دکمه زیر را بزنید.';
  bool checking = false;

  Future<void> checkConnection() async {
    setState(() {
      checking = true;
      connectionMessage = 'در حال بررسی ارتباط با سایت...';
    });
    try {
      final response = await http
          .get(Uri.parse('$siteUrl/wp-json/yadhormoz-mobile/v1/status'))
          .timeout(const Duration(seconds: 15));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && body['ok'] == true) {
        connectionMessage = 'ارتباط با یاد هرمز برقرار است.';
      } else {
        connectionMessage = 'پاسخ سرور معتبر نیست. ابتدا افزونه اتصال باید نصب شود.';
      }
    } catch (_) {
      connectionMessage =
          'ارتباط برقرار نشد. ممکن است افزونه اتصال هنوز روی سایت نصب نشده باشد.';
    }
    if (mounted) {
      setState(() => checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFB58A45);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('یاد هرمز'),
          centerTitle: true,
          backgroundColor: const Color(0xFF191919),
          foregroundColor: gold,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 34,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF202020),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: gold.withValues(alpha: 0.55)),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.local_florist_outlined, size: 54, color: gold),
                    SizedBox(height: 14),
                    Text(
                      'یاد هرمز',
                      style: TextStyle(
                        color: gold,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'یاد و خاطره عزیزان، همیشه ماندگار است',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'به یاد عزیزان',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'نسخه پایه اپلیکیشن آماده شده است. پس از تکمیل اتصال امن به وردپرس، بخش‌های واقعی سایت در این صفحه نمایش داده می‌شوند.',
                style: TextStyle(color: Colors.white70, height: 1.8),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: checking ? null : checkConnection,
                icon: checking
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cloud_outlined),
                label: const Text('بررسی اتصال به سایت'),
                style: FilledButton.styleFrom(
                  backgroundColor: gold,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                connectionMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
