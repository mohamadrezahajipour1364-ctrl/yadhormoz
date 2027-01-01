import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<_HomePageState> homePageKey = GlobalKey<_HomePageState>();

Color _themeColor(dynamic value, Color fallback) {
  final raw = value?.toString().replaceFirst('#', '') ?? '';
  if (!RegExp(r'^[0-9a-fA-F]{6}

void main() => runApp(const YadHormozApp());

class YadHormozApp extends StatelessWidget {
  const YadHormozApp({super.key});

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFC9953F);
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      builder: (context, child) => AppShell(child: child ?? const SizedBox.shrink()),
      debugShowCheckedModeBanner: false,
      title: 'یاد هرمز',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF10131B),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB58A45),
          brightness: Brightness.dark,
          surface: const Color(0xFF1A1F2B),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF10131B),
          foregroundColor: Color(0xFFF5F1E8),
          centerTitle: true,
        ),
      ),
      home: HomePage(key: homePageKey),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.child});
  final Widget child;
  @override
  State<AppShell> createState() => _AppShellState();
}
class _AppShellState extends State<AppShell> {
  int selectedIndex = 0;
  Future<void> selectDestination(int index) async {
    setState(() => selectedIndex = index);
    final navigator = appNavigatorKey.currentState;
    final home = homePageKey.currentState;
    switch (index) {
      case 0:
        navigator?.popUntil((route) => route.isFirst);
        await home?.loadHome();
        break;
      case 1:
        await home?.showSearchDialog();
        if (mounted) setState(() => selectedIndex = 0);
        break;
      case 2:
        navigator?.popUntil((route) => route.isFirst);
        await navigator?.push(MaterialPageRoute(builder: (_) => ArchivePage(section: 'memorials', title: 'یادبودها')));
        break;
      case 3:
        navigator?.popUntil((route) => route.isFirst);
        await navigator?.push(MaterialPageRoute(builder: (_) => ArchivePage(section: 'announcements', title: 'اعلامیه‌ها')));
        break;
      case 4:
        await home?.showAccountDialog();
        if (mounted) setState(() => selectedIndex = 0);
        break;
    }
  }
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Column(children: [
      Expanded(child: widget.child),
      SafeArea(top: false, child: NavigationBar(
        height: 66,
        backgroundColor: const Color(0xFF1A1F2B),
        indicatorColor: const Color(0xFF3A2A16),
        selectedIndex: selectedIndex,
        onDestinationSelected: selectDestination,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'خانه'),
          NavigationDestination(icon: Icon(Icons.search), selectedIcon: Icon(Icons.search), label: 'جستجو'),
          NavigationDestination(icon: Icon(Icons.local_florist_outlined), selectedIcon: Icon(Icons.local_florist), label: 'یادبودها'),
          NavigationDestination(icon: Icon(Icons.campaign_outlined), selectedIcon: Icon(Icons.campaign), label: 'اعلامیه‌ها'),
          NavigationDestination(icon: Icon(Icons.account_circle_outlined), selectedIcon: Icon(Icons.account_circle), label: 'حساب'),
        ],
      )),
    ]),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const siteUrl = 'https://yadhormoz.ir';
  static const gold = Color(0xFFC9953F);
  static const secureStorage = FlutterSecureStorage();
  bool loading = true;
  String error = '';
  Map<String, dynamic> home = {};
  bool searching = false;
  String? authToken;
  Map<String, dynamic>? account;
  bool authBusy = false;
  int selectedBottomIndex = 0;
  final AudioPlayer musicPlayer = AudioPlayer();
  bool musicPlaying = false;
  String? loadedMusicUrl;
  String searchError = '';
  List<Map<String, dynamic>> searchMemorials = [];
  List<Map<String, dynamic>> searchPeople = [];

  @override
  void initState() {
    super.initState();
    loadHome();
    restoreSession();
  }


  Future<void> restoreSession() async {
    try {
      final saved = await secureStorage.read(key: 'yhm_mobile_token');
      if (saved == null || saved.isEmpty) return;
      final response = await http.get(
        Uri.parse('$siteUrl/wp-json/yadhormoz-mobile/v1/auth/me'),
        headers: {'Authorization': 'Bearer $saved'},
      ).timeout(const Duration(seconds: 15));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode == 200 && data is Map && data['ok'] == true && data['user'] is Map) {
        if (mounted) setState(() { authToken = saved; account = Map<String, dynamic>.from(data['user']); });
      } else {
        await secureStorage.delete(key: 'yhm_mobile_token');
      }
    } catch (_) {
      // Keep the encrypted token if the server is temporarily unreachable.
    }
  }

  Future<void> authenticate({required bool register, required String login,
    required String password, String name = '', String phone = ''}) async {
    setState(() { authBusy = true; });
    try {
      final uri = Uri.parse('$siteUrl/wp-json/yadhormoz-mobile/v1/auth/${register ? 'register' : 'login'}');
      final payload = register
          ? <String, dynamic>{'display_name': name, 'phone': phone, 'username': login, 'password': password}
          : <String, dynamic>{'login': login, 'password': password};
      final response = await http.post(uri,
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode(payload)).timeout(const Duration(seconds: 25));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode < 200 || response.statusCode >= 300 || data is! Map || data['ok'] != true) {
        final message = data is Map && data['message'] != null
            ? data['message'].toString() : 'ورود یا ثبت‌نام انجام نشد.';
        throw Exception(message);
      }
      if (!mounted) return;
      setState(() {
        authToken = data['token']?.toString();
        account = data['user'] is Map ? Map<String, dynamic>.from(data['user']) : null;
      });
      if (authToken != null) await secureStorage.write(key: 'yhm_mobile_token', value: authToken);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() { authBusy = false; });
    }
  }

  Future<void> logout() async {
    final token = authToken;
    if (token != null) {
      try {
        await http.post(Uri.parse('$siteUrl/wp-json/yadhormoz-mobile/v1/auth/logout'),
          headers: {'Authorization': 'Bearer $token'});
      } catch (_) {}
    }
    await secureStorage.delete(key: 'yhm_mobile_token');
    if (mounted) setState(() { authToken = null; account = null; });
  }

  Future<void> showAccountDialog() async {
    if (account != null) {
      await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF191713),
        title: const Text('حساب کاربری'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(account?['name']?.toString() ?? ''),
          const SizedBox(height: 6),
          Text(account?['email']?.toString() ?? ''),
          const SizedBox(height: 6),
          Text(account?['phone']?.toString() ?? ''),
        ]),
        actions: [
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberProfilePage(token: authToken ?? '', initial: Map<String, dynamic>.from(account ?? {}), onSaved: (user) { if (mounted) setState(() => account = user); }, onPasswordChanged: () async { await secureStorage.delete(key: 'yhm_mobile_token'); if (mounted) setState(() { authToken = null; account = null; }); }))); }, child: const Text('ویرایش اطلاعات حساب')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreateMemorialPage(token: authToken ?? ''))); }, child: const Text('ایجاد صفحه یادبود')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberMemorialsPage(token: authToken ?? ''))); }, child: const Text('صفحات ایجادشده')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupportTicketsPage(token: authToken ?? ''))); }, child: const Text('تیکت‌های پشتیبانی')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberAdsPage(token: authToken ?? ''))); }, child: const Text('تبلیغات من')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberPeoplePage(token: authToken ?? ''))); }, child: const Text('معرفی‌های چهره من')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberAnnouncementsPage(token: authToken ?? ''))); }, child: const Text('اعلامیه‌های من')),
          TextButton(onPressed: () { Navigator.pop(ctx); logout(); }, child: const Text('خروج از حساب')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('بستن')),
        ],
      ));
      return;
    }
    bool register = false;
    final login = TextEditingController();
    final password = TextEditingController();
    final name = TextEditingController();
    final phone = TextEditingController();
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        backgroundColor: const Color(0xFF191713),
        title: Text(register ? 'ایجاد حساب کاربری' : 'ورود به حساب'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (register) _searchField(name, 'نام و نام خانوادگی'),
          if (register) _searchField(phone, 'شماره موبایل (مثلاً 09123456789)'),
          _searchField(login, register ? 'نام کاربری دلخواه' : 'نام کاربری یا شماره موبایل'),
          Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'رمز عبور', filled: true, fillColor: Color(0xFF0D0C0A), border: OutlineInputBorder()))),
          if (register) const Text('رمز عبور باید حداقل ۸ نویسه باشد.', style: TextStyle(color: Colors.white60)),
        ])),
        actions: [
          TextButton(onPressed: () => refresh(() => register = !register),
            child: Text(register ? 'قبلاً حساب دارم' : 'ثبت‌نام')),
          FilledButton(
            onPressed: authBusy ? null : () => authenticate(
              register: register, login: login.text, password: password.text,
              name: name.text, phone: phone.text),
            child: authBusy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(register ? 'ثبت‌نام' : 'ورود')),
        ],
      ),
    ));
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
          error = 'اطلاعات سایت دریافت نشد. اتصال API وردپرس هنوز فعال نیست.';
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

  Map<String, dynamic> mapValue(String key) {
    final value = home[key];
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  bool enabled(String key) => mapValue('settings')[key] != false;

  String heading(String key, String fallback) =>
      mapValue('headings')[key]?.toString() ?? fallback;

  Future<void> openUrl(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.hasScheme) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> search(String first, String last, String father, String mother) async {
    final params = <String, String>{
      if (first.trim().isNotEmpty) 'first': first.trim(),
      if (last.trim().isNotEmpty) 'last': last.trim(),
      if (father.trim().isNotEmpty) 'father': father.trim(),
      if (mother.trim().isNotEmpty) 'mother': mother.trim(),
    };
    if (params.isEmpty) {
      setState(() => searchError = 'حداقل یکی از مشخصات را وارد کنید.');
      return;
    }
    setState(() {
      searching = true;
      searchError = '';
      searchMemorials = [];
      searchPeople = [];
    });
    try {
      final uri = Uri.parse('$siteUrl/wp-json/yadhormoz-mobile/v1/search')
          .replace(queryParameters: params);
      final response = await http.get(uri).timeout(const Duration(seconds: 25));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
        throw Exception('Search failed');
      }
      if (!mounted) return;
      setState(() {
        searchMemorials = _toItems(data['memorials']);
        searchPeople = _toItems(data['people']);
      });
    } catch (_) {
      if (mounted) setState(() => searchError = 'جستجو انجام نشد؛ دوباره تلاش کنید.');
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  List<Map<String, dynamic>> _toItems(dynamic value) {
    if (value is! List) return [];
    return value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> showSearchDialog() async {
    final first = TextEditingController();
    final last = TextEditingController();
    final father = TextEditingController();
    final mother = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191713),
        title: const Text('جستجوی متوفیان', textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _searchField(first, 'نام متوفی'),
              _searchField(last, 'نام خانوادگی'),
              _searchField(father, 'نام پدر'),
              _searchField(mother, 'نام مادر'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              search(first.text, last.text, father.text, mother.text);
            },
            child: const Text('جستجو'),
          ),
        ],
      ),
    );
  }

  Widget _searchField(TextEditingController controller, String label) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: label,
            filled: true,
            fillColor: const Color(0xFF0D0C0A),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      );

  Future<void> openItem(Map<String, dynamic> item) async {
    if ((item['post_type'] == 'vcm_memorial' || item['post_type'] == 'vcmmp_person') && item['id'] != null) {
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => MemorialDetailPage(id: int.tryParse(item['id'].toString()) ?? 0, token: authToken),
      ));
      return;
    }
    if ((item['post_type'] == 'post' || item['post_type'] == 'page') && item['id'] != null) {
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ContentDetailPage(id: int.tryParse(item['id'].toString()) ?? 0),
      ));
      return;
    }
    await openUrl(item['url']?.toString() ?? '');
  }

  Future<void> openArchive(String sectionKey, String title) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ArchivePage(section: sectionKey, title: title)));
  }

  Widget section(String title, String key) {
    final settingKey = key == 'advertisements' ? 'show_advertisements' : 'show_$key';
    if (!enabled(settingKey)) return const SizedBox.shrink();
    final data = items(key);
    final intro = mapValue('section_texts')[key]?.toString() ?? '';
    if (data.isEmpty) {
      if (key == 'people') {
        return Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(color: Color(0xFFF1C979), fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(intro.isNotEmpty ? intro : 'هنوز چهره‌ای در آرشیو منتشر نشده است. شما هم می‌توانید یک چهره ماندگار را معرفی کنید.', style: const TextStyle(color: Colors.white70, height: 1.7)),
          ]),
        );
      }
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 4, height: 25, decoration: BoxDecoration(color: gold, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 9),
          Expanded(child: Text(title, style: const TextStyle(color: Color(0xFFF1C979), fontSize: 19, fontWeight: FontWeight.bold))),
          TextButton(onPressed: () => openArchive(key, title), child: const Text('همه موارد')),
        ]),
        if (intro.isNotEmpty) Padding(
          padding: const EdgeInsets.only(top: 5, bottom: 8),
          child: Text(intro, style: const TextStyle(color: Colors.white70, height: 1.6)),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: data.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, crossAxisSpacing: 11, mainAxisSpacing: 12, childAspectRatio: .78,
          ),
          itemBuilder: (context, index) {
            final item = data[index];
            final image = item['image']?.toString() ?? '';
            return Material(
              color: const Color(0xFF151410),
              borderRadius: BorderRadius.circular(15),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => openItem(item),
                child: Container(
                  decoration: BoxDecoration(border: Border.all(color: gold.withValues(alpha: .32)), borderRadius: BorderRadius.circular(15)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(flex: 5, child: image.isEmpty
                      ? const DecoratedBox(decoration: BoxDecoration(color: Color(0xFF211D15)), child: Center(child: Icon(Icons.local_florist_outlined, color: gold, size: 38)))
                      : Image.network(image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF211D15), child: Center(child: Icon(Icons.broken_image_outlined, color: gold, size: 34))))),
                    Expanded(flex: 3, child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(item['title']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, height: 1.4)),
                        if ((item['ceremony_label'] ?? '').toString().isNotEmpty)
                          Text(item['ceremony_label'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFF1C979), fontSize: 11)),
                        if ((item['ceremony_date'] ?? '').toString().isNotEmpty)
                          Text('تاریخ: ${item['ceremony_date']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 10)),
                        if ((item['person_badge_text'] ?? '').toString().isNotEmpty)
                          Text(item['person_badge_text'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFF1C979), fontSize: 11, fontWeight: FontWeight.bold)),
                        if ((item['person_category'] ?? '').toString().isNotEmpty)
                          Text(item['person_category'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 10)),
                        const Spacer(),
                        const Row(children: [Text('مشاهده', style: TextStyle(color: Color(0xFFF1C979), fontSize: 12)), Spacer(), Icon(Icons.arrow_back_ios_new, size: 12, color: Color(0xFFF1C979))]),
                      ]),
                    )),
                  ]),
                ),
              ),
            );
          },
        ),
      ]),
    );
  }

  Widget searchResults() {
    if (searching) {
      return const Padding(
        padding: EdgeInsets.all(18),
        child: Center(child: CircularProgressIndicator(color: gold)),
      );
    }
    if (searchError.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text(searchError, style: const TextStyle(color: Colors.orangeAccent)),
      );
    }
    if (searchMemorials.isEmpty && searchPeople.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        const Text('نتایج جستجو', style: TextStyle(color: Color(0xFFF1C979), fontSize: 19)),
        ...searchMemorials.map((item) => _resultTile(item, 'صفحه یادبود')),
        ...searchPeople.map((item) => _resultTile(item, 'چهره ماندگار')),
      ],
    );
  }

  Widget _resultTile(Map<String, dynamic> item, String kind) => Card(
    color: const Color(0xFF151410),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: gold.withValues(alpha: .28))),
    child: ListTile(
      leading: const CircleAvatar(backgroundColor: Color(0xFF2A2114), child: Icon(Icons.person_outline, color: Color(0xFFF1C979))),
      title: Text(item['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(kind),
      trailing: const Icon(Icons.chevron_left, color: gold),
      onTap: () => openItem(item),
    ),
  );

  Future<void> toggleMusic() async {
    final music = mapValue('music');
    final url = music['url']?.toString() ?? '';
    if (url.isEmpty || music['enabled'] != true) return;
    try {
      if (musicPlaying) {
        await musicPlayer.pause();
        if (mounted) setState(() => musicPlaying = false);
        return;
      }
      if (loadedMusicUrl != url) {
        await musicPlayer.stop();
        await musicPlayer.setReleaseMode(ReleaseMode.loop);
        final volume = (int.tryParse(music['volume']?.toString() ?? '25') ?? 25).clamp(0, 100);
        await musicPlayer.setVolume(volume / 100);
        await musicPlayer.play(UrlSource(url));
        loadedMusicUrl = url;
      } else {
        await musicPlayer.resume();
      }
      if (mounted) setState(() => musicPlaying = true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('پخش موسیقی انجام نشد: ${e.toString()}')));
    }
  }

  @override
  void dispose() {
    musicPlayer.dispose();
    super.dispose();
  }

  Widget _statsSection() {
    final stats = mapValue('stats');
    if (stats['enabled'] != true) return const SizedBox.shrink();
    final entries = [
      ('users', 'اعضای ثبت‌نام‌شده', Icons.people_outline),
      ('memorials', 'صفحات یادبود', Icons.favorite_border),
      ('visitors', 'بازدید امروز', Icons.visibility_outlined),
      ('online', 'افراد آنلاین', Icons.circle),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFF11110F), borderRadius: BorderRadius.circular(16), border: Border.all(color: gold.withValues(alpha: .32))),
        child: Column(children: [
          const Text('آمار یاد هرمز', style: TextStyle(color: Color(0xFFF1C979), fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.2, crossAxisSpacing: 8, mainAxisSpacing: 8,
            children: entries.map((entry) => Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: const Color(0xFF1A1915), borderRadius: BorderRadius.circular(11), border: Border.all(color: gold.withValues(alpha: .18))),
              child: Row(children: [
                Icon(entry.$3, color: const Color(0xFFF1C979), size: 21),
                const SizedBox(width: 8),
                Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((stats[entry.$1] ?? 0).toString(), style: const TextStyle(color: Color(0xFFF1C979), fontWeight: FontWeight.bold, fontSize: 17)),
                  Text(entry.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Colors.white70)),
                ])),
              ]),
            )).toList(),
          ),
        ]),
      ),
    );
  }

  Widget _homeFooter() {
    final footer = mapValue('footer');
    final social = footer['social'] is Map ? Map<String, dynamic>.from(footer['social']) : <String, dynamic>{};
    final brandVisible = footer['brand_visible'] != false;
    final contactVisible = footer['contact_visible'] != false;
    final linksVisible = footer['links_visible'] != false;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: const Color(0xFF11110F), borderRadius: BorderRadius.circular(18), border: Border.all(color: gold.withValues(alpha: .35))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (brandVisible) ...[
          const Text('❖ یاد هرمز', style: TextStyle(color: Color(0xFFF1C979), fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 7),
          Text(footer['about']?.toString() ?? 'یاد و نام عزیزانمان در دل‌ها زنده و جاودان است.', style: const TextStyle(color: Colors.white70, height: 1.7)),
        ],
        if (contactVisible) ...[
          const SizedBox(height: 16),
          const Text('موقعیت و تماس', style: TextStyle(color: Color(0xFFF1C979), fontWeight: FontWeight.bold)),
          if ((footer['address'] ?? '').toString().isNotEmpty) Text('⌖ ${footer['address']}'),
          if ((footer['phone'] ?? '').toString().isNotEmpty)
            TextButton.icon(onPressed: () => launchUrl(Uri.parse('tel:${footer['phone']}')), icon: const Icon(Icons.call, size: 17), label: Text(footer['phone'].toString()), style: TextButton.styleFrom(alignment: Alignment.centerRight, padding: EdgeInsets.zero)),
        ],
        if (linksVisible && social.values.any((v) => v.toString().trim().isNotEmpty)) ...[
          const SizedBox(height: 10),
          const Text('ما را دنبال کنید', style: TextStyle(color: Color(0xFFF1C979), fontWeight: FontWeight.bold)),
          Wrap(spacing: 8, children: social.entries.where((e) => e.value.toString().trim().isNotEmpty).map((e) => OutlinedButton(onPressed: () => openUrl(e.value.toString()), child: Text(e.key))).toList()),
        ],
        if ((footer['copyright'] ?? '').toString().isNotEmpty) ...[
          const Divider(color: Color(0xFF4A3A22), height: 24),
          Text(footer['copyright'].toString(), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 11)),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hero = mapValue('hero');
    final branding = mapValue('branding');
    final searchSection = mapValue('search');
    final heroImage = hero['image']?.toString() ?? '';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Row(mainAxisSize: MainAxisSize.min, children: [
            if ((branding['logo'] ?? '').toString().isNotEmpty)
              Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: Image.network(
                branding['logo'].toString(), width: 30, height: 30, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              )),
            Text((branding['name'] ?? 'یاد هرمز').toString()),
          ]),
          actions: [
            IconButton(
              tooltip: 'حساب کاربری',
              onPressed: showAccountDialog,
              icon: Icon(account == null ? Icons.account_circle_outlined : Icons.account_circle, color: gold),
            ),
            IconButton(
              tooltip: 'تازه‌سازی',
              onPressed: loading ? null : loadHome,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        floatingActionButton: mapValue('music')['enabled'] == true
          ? FloatingActionButton.small(
              tooltip: musicPlaying ? 'توقف موسیقی' : (mapValue('music')['label']?.toString() ?? 'پخش موسیقی'),
              onPressed: toggleMusic,
              backgroundColor: const Color(0xFF3A2A16),
              foregroundColor: const Color(0xFFF1C979),
              child: Icon(musicPlaying ? Icons.pause : Icons.music_note),
            )
          : null,
        body: SafeArea(
          child: loading
              ? const Center(child: CircularProgressIndicator(color: gold))
              : error.isNotEmpty
                  ? Center(child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.cloud_off, size: 48, color: gold),
                        const SizedBox(height: 14),
                        Text(error, textAlign: TextAlign.center),
                        const SizedBox(height: 14),
                        FilledButton(onPressed: loadHome, child: const Text('تلاش دوباره')),
                      ]),
                    ))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      children: [
                        if (enabled('show_hero'))
                          Container(
                            height: 210,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: gold.withValues(alpha: .6)),
                              image: heroImage.isNotEmpty
                                  ? DecorationImage(image: NetworkImage(heroImage), fit: BoxFit.cover,
                                      colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: .58), BlendMode.darken))
                                  : null,
                              color: const Color(0xFF191713),
                            ),
                            padding: const EdgeInsets.all(22),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              const Icon(Icons.local_florist_outlined, size: 42, color: Color(0xFFF1C979)),
                              const SizedBox(height: 10),
                              Text(hero['title']?.toString() ?? 'یادشان همیشه جاودان',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Color(0xFFF1C979), fontSize: 24, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              Text(hero['text']?.toString() ?? 'به یاد درگذشتگان عزیز؛ با احترام و مهر',
                                textAlign: TextAlign.center, style: const TextStyle(height: 1.7)),
                            ]),
                          ),
                        const SizedBox(height: 20),
                        Text(searchSection['title']?.toString() ?? 'جستجوی متوفیان',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFFF1C979), fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 5),
                        Text(searchSection['text']?.toString() ?? 'برای یافتن صفحه یادبود، مشخصات موردنظر را وارد کنید',
                          textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.6)),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: showSearchDialog,
                          icon: const Icon(Icons.search),
                          label: const Text('جستجوی متوفیان'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFF1C979),
                            side: const BorderSide(color: gold),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                        searchResults(),
                        section(heading('memorials', 'جدیدترین متوفیان ثبت شده'), 'memorials'),
                        section(heading('people', 'چهره‌های ماندگار رامهرمز'), 'people'),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PersonSuggestionPage(token: authToken))),
                          icon: const Icon(Icons.person_add_alt_1),
                          label: const Text('معرفی چهره ماندگار جدید'),
                          style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFF1C979), side: const BorderSide(color: gold)),
                        ),
                        section(heading('announcements', 'جدیدترین اعلامیه‌ها'), 'announcements'),
                        section(heading('advertisements', 'تبلیغات'), 'advertisements'),
                        section(heading('articles', 'جدیدترین مقالات'), 'articles'),
                        _statsSection(),
                        const SizedBox(height: 30),
                        _homeFooter(),
                      ],
                    ),
        ),
      ),
    );
  }
}


class ArchivePage extends StatefulWidget {
  const ArchivePage({super.key, required this.section, required this.title});
  final String section;
  final String title;
  @override
  State<ArchivePage> createState() => _ArchivePageState();
}

class _ArchivePageState extends State<ArchivePage> {
  final List<Map<String, dynamic>> items = [];
  int page = 1;
  int totalPages = 1;
  bool loading = true;
  bool loadingMore = false;
  String error = '';

  @override
  void initState() { super.initState(); load(); }

  Future<void> load({bool more = false}) async {
    if (more && (loadingMore || page >= totalPages)) return;
    if (more) setState(() => loadingMore = true); else setState(() { loading = true; error = ''; page = 1; items.clear(); });
    try {
      final nextPage = more ? page + 1 : 1;
      final uri = Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/archive')
        .replace(queryParameters: {'section': widget.section, 'page': nextPage.toString(), 'per_page': '20'});
      final response = await http.get(uri).timeout(const Duration(seconds: 25));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'دریافت فهرست ناموفق بود.' : 'دریافت فهرست ناموفق بود.');
      final results = (data['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      if (!mounted) return;
      setState(() {
        items.addAll(results);
        page = nextPage;
        totalPages = int.tryParse(data['total_pages']?.toString() ?? '1') ?? 1;
      });
    } catch (e) {
      if (mounted && !more) setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      else if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() { loading = false; loadingMore = false; });
    }
  }

  void openItem(Map<String, dynamic> item) {
    final id = int.tryParse(item['id']?.toString() ?? '') ?? 0;
    if (id <= 0) return;
    if (item['post_type'] == 'vcm_memorial' || item['post_type'] == 'vcmmp_person') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialDetailPage(id: id)));
    } else {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ContentDetailPage(id: id)));
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: loading ? const Center(child: CircularProgressIndicator()) : error.isNotEmpty
        ? Center(child: Text(error))
        : items.isEmpty ? const Center(child: Text('موردی برای نمایش وجود ندارد.'))
        : RefreshIndicator(
            onRefresh: () => load(),
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: items.length + (page < totalPages ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == items.length) {
                  return Padding(padding: const EdgeInsets.all(14), child: Center(child: loadingMore
                    ? const CircularProgressIndicator()
                    : OutlinedButton(onPressed: () => load(more: true), child: const Text('موارد بیشتر'))));
                }
                final item = items[index];
                final image = item['image']?.toString() ?? '';
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: image.isEmpty ? const CircleAvatar(child: Icon(Icons.article_outlined)) : ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(image, width: 58, height: 58, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined))),
                    title: Text(item['title']?.toString() ?? ''),
                    subtitle: Text(item['excerpt']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.chevron_left, color: Color(0xFFC9953F)),
                    onTap: () => openItem(item),
                  ),
                );
              },
            ),
          ),
    ),
  );
}

class ContentDetailPage extends StatefulWidget {
  const ContentDetailPage({super.key, required this.id});
  final int id;
  @override
  State<ContentDetailPage> createState() => _ContentDetailPageState();
}

class _ContentDetailPageState extends State<ContentDetailPage> {
  late Future<Map<String, dynamic>> request;
  @override
  void initState() { super.initState(); request = load(); }
  Future<Map<String, dynamic>> load() async {
    final response = await http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/content/${widget.id}')).timeout(const Duration(seconds: 20));
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? data['message'] ?? 'مطلب دریافت نشد.' : 'مطلب دریافت نشد.');
    }
    return Map<String, dynamic>.from(data);
  }
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('مطالب یاد هرمز')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: request,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError || !snapshot.hasData) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(snapshot.error?.toString().replaceFirst('Exception: ', '') ?? 'خطا در دریافت مطلب')));
          final data = snapshot.data!;
          final image = data['image']?.toString() ?? '';
          final categories = (data['categories'] as List? ?? []).map((e) => e.toString()).join('، ');
          return ListView(padding: const EdgeInsets.all(16), children: [
            if (image.isNotEmpty) ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 460),
                color: const Color(0xFF1A1F2B),
                padding: const EdgeInsets.all(8),
                child: Image.network(image, width: double.infinity, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox(height: 80, child: Center(child: Icon(Icons.broken_image_outlined)))),
              ),
            ),
            const SizedBox(height: 16),
            Text(data['title']?.toString() ?? '', style: const TextStyle(color: Color(0xFFF1C979), fontSize: 23, fontWeight: FontWeight.bold)),
            if (categories.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 7), child: Text(categories, style: const TextStyle(color: Colors.white60))),
            if ((data['ceremony_label'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(data['ceremony_label'].toString(), style: const TextStyle(color: Color(0xFFF1C979), fontWeight: FontWeight.bold))),
            if ((data['ceremony_date'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('تاریخ مراسم: ${data['ceremony_date']}')),
            const Divider(height: 28, color: Color(0xFF5A4526)),
            SelectableText(data['content']?.toString() ?? data['excerpt']?.toString() ?? '', style: const TextStyle(fontSize: 15, height: 1.9)),
          ]);
        },
      ),
    ),
  );
}

class MemorialAudioSection extends StatefulWidget {
  const MemorialAudioSection({super.key, required this.files});
  final List<Map<String, dynamic>> files;
  @override
  State<MemorialAudioSection> createState() => _MemorialAudioSectionState();
}
class _MemorialAudioSectionState extends State<MemorialAudioSection> {
  final AudioPlayer player = AudioPlayer();
  String? selectedUrl;
  String? selectedCategory;
  String? loadedUrl;
  bool playing = false;
  @override
  void dispose() { player.dispose(); super.dispose(); }
  Future<void> play(String url) async {
    if (url.isEmpty) return;
    try {
      if (selectedUrl == url && playing) {
        await player.pause();
        if (mounted) setState(() => playing = false);
        return;
      }
      if (loadedUrl != url) {
        await player.stop();
        await player.play(UrlSource(url));
        loadedUrl = url;
      } else {
        await player.resume();
      }
      if (mounted) setState(() { selectedUrl = url; playing = true; });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('پخش فایل صوتی انجام نشد: ${e.toString()}')),
      );
    }
  }
  @override
  Widget build(BuildContext context) {
    final quran = widget.files.where((f) => (f['category'] ?? 'quran') != 'music').toList();
    final music = widget.files.where((f) => f['category'] == 'music').toList();
    Widget section(String title, List<Map<String,dynamic>> files, String category) {
      if (files.isEmpty) return const SizedBox.shrink();
      final url = files.any((f) => f['url']?.toString() == selectedUrl && selectedCategory == category)
          ? selectedUrl! : files.first['url']?.toString() ?? '';
      final active = selectedCategory == category && playing;
      return Card(color: Theme.of(context).colorScheme.surface, child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: const TextStyle(color: Color(0xFFF1C979), fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: url, decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
          items: files.map((f) => DropdownMenuItem<String>(value: f['url']?.toString() ?? '', child: Text(f['title']?.toString() ?? 'فایل صوتی', overflow: TextOverflow.ellipsis))).toList(),
          onChanged: (v) { if (v == null) return; setState(() { selectedUrl = v; selectedCategory = category; playing = false; }); play(v); },
        ),
        Align(alignment: Alignment.center, child: IconButton.filled(onPressed: () { setState(() { selectedUrl = url; selectedCategory = category; }); play(url); }, icon: Icon(active ? Icons.pause : Icons.play_arrow))),
      ])));
    }
    if (quran.isEmpty && music.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [section('قرآن و ادعیه', quran, 'quran'), section('موسیقی', music, 'music')]);
  }
}

class MemorialDetailPage extends StatefulWidget {
  const MemorialDetailPage({super.key, required this.id, this.token});
  final int id;
  final String? token;

  @override
  State<MemorialDetailPage> createState() => _MemorialDetailPageState();
}

class _MemorialDetailPageState extends State<MemorialDetailPage> {
  static const gold = Color(0xFFC9953F);
  late Future<Map<String, dynamic>> request;
  Map<String, dynamic>? loadedData;

  @override
  void initState() {
    super.initState();
    request = load();
  }

  Future<Map<String, dynamic>> load() async {
    final headers = widget.token == null ? <String, String>{} : {'Authorization': 'Bearer ${widget.token}'};
    final response = await http.get(
      Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/memorial/${widget.id}'),
      headers: headers,
    ).timeout(const Duration(seconds: 25));
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? (data['message'] ?? 'صفحه یادبود دریافت نشد.') : 'خطا در دریافت اطلاعات');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<void> shareToWhatsApp() async {
    final link = loadedData?['url']?.toString() ?? '';
    if (link.isEmpty) return;
    final message = 'یاد هرمز | ${loadedData?['title'] ?? ''}\n$link';
    final uri = Uri.https('wa.me', '/', {'text': message});
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
  Future<void> giveFatiha() async {
    try {
      final response = await http.post(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/memorial/${widget.id}/fatiha'));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ثبت فاتحه انجام نشد.' : 'ثبت فاتحه انجام نشد.');
      if (mounted) { setState(() { request = load(); }); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('فاتحه شما ثبت شد؛ سپاسگزاریم.'))); }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ','')))); }
  }

  Future<void> replyToNote(Map note) async {
    if (widget.token == null) return;
    final controller = TextEditingController(text: note['reply']?.toString() ?? '');
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('پاسخ به دل‌نوشته'),
      content: TextField(controller: controller, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'متن پاسخ')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبت پاسخ')),
      ],
    ));
    if (accepted != true || controller.text.trim().isEmpty) return;
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/notes/${note['id']}/reply'),
        headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json'},
        body: jsonEncode({'reply': controller.text.trim()}),
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ثبت پاسخ ناموفق بود.' : 'ثبت پاسخ ناموفق بود.');
      if (mounted) setState(() => request = load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> deleteNote(Map note) async {
    if (widget.token == null) return;
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('حذف دل‌نوشته'),
      content: const Text('این دل‌نوشته از صفحه حذف شود؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
      ],
    ));
    if (confirm != true) return;
    try {
      final response = await http.delete(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/notes/${note['id']}'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'حذف ناموفق بود.' : 'حذف ناموفق بود.');
      if (mounted) setState(() => request = load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> writeNote() async {
    final name = TextEditingController();
    final relation = TextEditingController();
    final body = TextEditingController();
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('ثبت دل‌نوشته'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'نام شما')),
        TextField(controller: relation, decoration: const InputDecoration(labelText: 'نسبت با متوفی (اختیاری)')),
        TextField(controller: body, minLines: 4, maxLines: 7, maxLength: 3000, decoration: const InputDecoration(labelText: 'متن دل‌نوشته')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('انصراف')), FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('ارسال'))],
    ));
    if (accepted != true || name.text.trim().isEmpty || body.text.trim().isEmpty) return;
    try {
      final response = await http.post(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/memorial/${widget.id}/notes'),
        headers: {'Content-Type':'application/json; charset=utf-8'},
        body: jsonEncode({'name':name.text.trim(),'relation':relation.text.trim(),'body':body.text.trim()}));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ثبت دل‌نوشته انجام نشد.' : 'ثبت دل‌نوشته انجام نشد.');
      if (mounted) { setState(() { request = load(); }); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('دل‌نوشته شما ثبت شد.'))); }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ','')))); }
  }

  Widget photo(String? url, String label, Color accent, Color surface) {
    if (url == null || url.isEmpty) return const SizedBox.shrink();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 310),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(label, textAlign: TextAlign.center, style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Container(
                constraints: const BoxConstraints(maxHeight: 520),
                width: double.infinity,
                color: surface,
                padding: const EdgeInsets.all(9),
                child: Image.network(url, width: double.infinity, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox(height: 100, child: Center(child: Icon(Icons.broken_image_outlined)))),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('صفحه یادبود'), actions: [
        IconButton(tooltip: 'اشتراک‌گذاری در واتساپ', onPressed: shareToWhatsApp, icon: const Icon(Icons.share_outlined)),
      ]),
      body: FutureBuilder<Map<String, dynamic>>(
        future: request,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator(color: gold));
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(
              snapshot.error?.toString().replaceFirst('Exception: ', '') ?? 'خطا در دریافت اطلاعات',
              textAlign: TextAlign.center,
            )));
          }
          final data = snapshot.data!;
          loadedData = data;
          final appearance = data['appearance'] is Map
              ? Map<String, dynamic>.from(data['appearance'])
              : <String, dynamic>{};
          final accent = _themeColor(appearance['accent'], const Color(0xFFB58A45));
          final background = _themeColor(appearance['background'], const Color(0xFF10131B));
          final surface = _themeColor(appearance['surface'], const Color(0xFF1A1F2B));
          final pageText = _themeColor(appearance['text'], const Color(0xFFF5F1E8));
          final coverColor = _themeColor(appearance['cover_color'], const Color(0xFF111827));
          final coverImage = appearance['cover_image']?.toString() ?? '';
          final fields = data['fields'] is Map ? Map<String, dynamic>.from(data['fields']) : <String, dynamic>{};
          final fieldLabels = data['field_labels'] is Map ? Map<String, dynamic>.from(data['field_labels']) : <String, dynamic>{};
          final notes = data['notes'] is List ? (data['notes'] as List).whereType<Map>().toList() : <Map>[];
          final familyRelations = data['family_relations'] is List ? (data['family_relations'] as List).whereType<Map>().toList() : <Map>[];
          final audioFiles = data['audio'] is List
              ? (data['audio'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
              : <Map<String, dynamic>>[];
          final lat = double.tryParse(data['burial_lat']?.toString() ?? '');
          final lng = double.tryParse(data['burial_lng']?.toString() ?? '');
          final biography = data['bio']?.toString().trim().isNotEmpty == true
              ? data['bio'].toString()
              : data['content']?.toString() ?? '';
          return Container(
            color: background,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 190,
                    child: Stack(fit: StackFit.expand, children: [
                      if (coverImage.isNotEmpty)
                        Image.network(coverImage, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => ColoredBox(color: coverColor)),
                      if (coverImage.isEmpty) ColoredBox(color: coverColor),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x3310131B), Color(0xE610131B)],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(appearance['brand']?.toString() ?? 'یادبود جاودانه',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 14)),
                          const SizedBox(height: 10),
                          Text(data['title']?.toString() ?? '',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: pageText, fontSize: 24, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          Text(appearance['subtitle']?.toString() ?? 'یاد و خاطره عزیزانمان همیشه زنده است',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: pageText.withValues(alpha: .82), height: 1.6)),
                        ]),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 22),
                photo(data['portrait']?.toString(), 'تصویر متوفی', accent, surface),
                photo(data['gravestone']?.toString(), 'تصویر سنگ مزار', accent, surface),
                if (fields.isNotEmpty)
                  Card(
                    color: surface,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: accent.withValues(alpha: .22))),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('مشخصات', style: TextStyle(color: accent, fontSize: 19, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        ...fields.entries.where((e) => e.value.toString().trim().isNotEmpty).map((e) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(flex: 2, child: Text(fieldLabels[e.key]?.toString() ?? e.key, style: TextStyle(color: pageText.withValues(alpha: .65)))),
                            const SizedBox(width: 8),
                            Expanded(flex: 3, child: Text(e.value.toString(), style: TextStyle(color: pageText, fontWeight: FontWeight.w600))),
                          ]),
                        )),
                      ]),
                    ),
                  ),
                if (biography.trim().isNotEmpty)
                  Card(
                    color: surface,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: accent.withValues(alpha: .18))),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('زندگی‌نامه', style: TextStyle(color: accent, fontSize: 19, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        Text(biography, style: TextStyle(color: pageText, height: 2)),
                      ]),
                    ),
                  ),
                if (lat != null && lng != null)
                  Card(
                    color: surface,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: OutlinedButton.icon(
                        onPressed: () => launchUrl(Uri.parse('https://balad.ir/location?latitude=$lat&longitude=$lng&zoom=16'), mode: LaunchMode.externalApplication),
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('نمایش موقعیت مزار در بلد'),
                      ),
                    ),
                  ),
                if (audioFiles.isNotEmpty) MemorialAudioSection(files: audioFiles),
                Card(
                  color: surface,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      Text('یادش گرامی و نامش جاودان', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text('با قرائت فاتحه، یاد و خاطره این عزیز را گرامی بداریم.', textAlign: TextAlign.center, style: TextStyle(color: pageText.withValues(alpha: .82))),
                      const SizedBox(height: 10),
                      Text('تعداد فاتحه‌های ثبت‌شده: ${data['fatiha_count'] ?? 0}', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      FilledButton.icon(onPressed: giveFatiha, icon: const Icon(Icons.volunteer_activism), label: const Text('قرائت فاتحه')),
                    ]),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: writeNote, icon: const Icon(Icons.edit_note), label: const Text('ثبت دل‌نوشته')),
                if (notes.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 18, bottom: 8),
                    child: Text('دل‌نوشته‌ها', style: TextStyle(color: accent, fontSize: 20, fontWeight: FontWeight.bold)),
                  ),
                  ...notes.map((n) => Card(
                    color: surface,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n['name']?.toString() ?? '', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
                        if ((n['relation'] ?? '').toString().isNotEmpty) Text('نسبت: ${n['relation']}', style: TextStyle(color: pageText.withValues(alpha: .7))),
                        const SizedBox(height: 6),
                        Text(n['body']?.toString() ?? '', style: TextStyle(color: pageText, height: 1.8)),
                        if ((n['reply'] ?? '').toString().isNotEmpty)
                          Padding(padding: const EdgeInsets.only(top: 8), child: Text('پاسخ صاحب صفحه: ${n['reply']}', style: TextStyle(color: pageText))),
                        if (data['is_owner'] == true)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(children: [
                              TextButton.icon(onPressed: () => replyToNote(n), icon: const Icon(Icons.reply, size: 17), label: const Text('پاسخ')),
                              TextButton.icon(onPressed: () => deleteNote(n), icon: const Icon(Icons.delete_outline, size: 17), label: const Text('حذف')),
                            ]),
                          ),
                      ]),
                    ),
                  )),
                ],
                if (familyRelations.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 18, bottom: 8),
                    child: Text('نسبت‌های خانوادگی', style: TextStyle(color: accent, fontSize: 20, fontWeight: FontWeight.bold)),
                  ),
                  ...familyRelations.map((relation) {
                    final relatedId = int.tryParse(relation['id']?.toString() ?? '') ?? 0;
                    final image = relation['image']?.toString() ?? '';
                    return Card(
                      color: surface,
                      child: ListTile(
                        leading: image.isEmpty
                            ? const CircleAvatar(child: Icon(Icons.person_outline))
                            : ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(image, width: 44, height: 44, fit: BoxFit.cover)),
                        title: Text(relation['title']?.toString() ?? '', style: TextStyle(color: pageText)),
                        subtitle: Text(relation['relationship']?.toString() ?? '', style: TextStyle(color: pageText.withValues(alpha: .7))),
                        trailing: Icon(Icons.chevron_left, color: accent),
                        onTap: relatedId > 0
                            ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialDetailPage(id: relatedId, token: widget.token)))
                            : null,
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 18),
                Center(child: Text('یادشان گرامی، نامشان ماندگار ♥', style: TextStyle(color: accent, fontWeight: FontWeight.bold))),
              ],
            ),
          );
        },
      ),
    ),
  );
}


class PersonSuggestionPage extends StatefulWidget {
  const PersonSuggestionPage({super.key, this.token});
  final String? token;
  @override
  State<PersonSuggestionPage> createState() => _PersonSuggestionPageState();
}

class _PersonSuggestionPageState extends State<PersonSuggestionPage> {
  final name = TextEditingController();
  final prefix = TextEditingController();
  final source = TextEditingController();
  final submitter = TextEditingController();
  final contact = TextEditingController();
  final Map<String, TextEditingController> fields = {};
  late Future<Map<String, dynamic>> schemaRequest;
  int? category;
  bool permission = true;
  bool sending = false;
  XFile? portraitImage;
  XFile? gravestoneImage;

  @override
  void initState() { super.initState(); schemaRequest = loadSchema(); }

  Future<Map<String, dynamic>> loadSchema() async {
    final response = await http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/people/form')).timeout(const Duration(seconds: 20));
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? data['message'] ?? 'فرم معرفی دریافت نشد.' : 'فرم معرفی دریافت نشد.');
    }
    final result = Map<String, dynamic>.from(data);
    for (final raw in (data['fields'] as List? ?? []).whereType<Map>()) {
      final key = raw['key']?.toString() ?? '';
      if (key.isNotEmpty) fields[key] = TextEditingController();
    }
    return result;
  }

  Future<void> submit() async {
    if (name.text.trim().isEmpty || category == null || !permission || (widget.token == null && submitter.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نام، دسته‌بندی، نام معرفی‌کننده و تأیید صحت اطلاعات الزامی است.')));
      return;
    }
    setState(() => sending = true);
    try {
      final request = http.MultipartRequest('POST', Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/people'));
      if (widget.token != null && widget.token!.isNotEmpty) request.headers['Authorization'] = 'Bearer ${widget.token}';
      request.fields.addAll({
        'person_name': name.text.trim(),
        'person_category': category.toString(),
        'title_prefix': prefix.text,
        'custom_fields': jsonEncode(fields.map((key, controller) => MapEntry(key, controller.text.trim()))),
        'person_source': source.text.trim(),
        'submitter_name': submitter.text.trim(),
        'submitter_contact': contact.text.trim(),
        'person_permission': permission ? '1' : '0',
        'website': '',
      });
      if (portraitImage != null) request.files.add(await http.MultipartFile.fromPath('portrait', portraitImage!.path));
      if (gravestoneImage != null) request.files.add(await http.MultipartFile.fromPath('gravestone', gravestoneImage!.path));
      final streamed = await request.send().timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? data['message'] ?? 'ثبت معرفی انجام نشد.' : 'ثبت معرفی انجام نشد.');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'معرفی ثبت شد.')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  void dispose() {
    name.dispose(); prefix.dispose(); source.dispose(); submitter.dispose(); contact.dispose();
    for (final controller in fields.values) { controller.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('معرفی چهره ماندگار')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: schemaRequest,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError || !snapshot.hasData) return Center(child: Text(snapshot.error?.toString() ?? 'فرم در دسترس نیست.'));
          final schema = snapshot.data!;
          final categories = (schema['categories'] as List? ?? []).whereType<Map>().toList();
          final titles = (schema['memorial_titles'] as List? ?? []).map((e) => e.toString()).toList();
          final configured = (schema['fields'] as List? ?? []).whereType<Map>().toList();
          return ListView(padding: const EdgeInsets.all(16), children: [
            const Text('اطلاعات چهره', style: TextStyle(color: Color(0xFFF1C979), fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'نام و نام خانوادگی *', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            if (titles.isNotEmpty) DropdownButtonFormField<String>(
              value: prefix.text.isEmpty ? '' : prefix.text,
              decoration: const InputDecoration(labelText: 'عنوان', border: OutlineInputBorder()),
              items: [const DropdownMenuItem(value: '', child: Text('بدون عنوان')), ...titles.map((v) => DropdownMenuItem(value: v, child: Text(v)))],
              onChanged: (v) => prefix.text = v ?? '',
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              value: category,
              decoration: const InputDecoration(labelText: 'دسته‌بندی چهره *', border: OutlineInputBorder()),
              items: categories.map((item) => DropdownMenuItem(value: int.tryParse(item['id'].toString()), child: Text(item['name'].toString()))).toList(),
              onChanged: (value) => setState(() => category = value),
            ),
            const SizedBox(height: 12),
            ...configured.map((field) {
              final key = field['key'].toString();
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: fields[key],
                  maxLines: field['type'] == 'textarea' ? 4 : 1,
                  keyboardType: field['type'] == 'number' ? TextInputType.number : TextInputType.text,
                  decoration: InputDecoration(labelText: '${field['label']}${field['required'] == true ? ' *' : ''}', border: const OutlineInputBorder()),
                ),
              );
            }),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: sending ? null : () async {
                final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
                if (picked != null) setState(() => portraitImage = picked);
              },
              icon: const Icon(Icons.person_outline),
              label: Text(portraitImage == null ? 'انتخاب تصویر چهره (اختیاری)' : portraitImage!.name),
            ),
            OutlinedButton.icon(
              onPressed: sending ? null : () async {
                final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
                if (picked != null) setState(() => gravestoneImage = picked);
              },
              icon: const Icon(Icons.image_outlined),
              label: Text(gravestoneImage == null ? 'انتخاب تصویر سنگ مزار (اختیاری)' : gravestoneImage!.name),
            ),
            const SizedBox(height: 6),
            TextField(controller: source, decoration: const InputDecoration(labelText: 'منبع یا مستندات اطلاعات (اختیاری)', border: OutlineInputBorder())),
            if (widget.token == null) ...[
              const SizedBox(height: 10),
              TextField(controller: submitter, decoration: const InputDecoration(labelText: 'نام معرفی‌کننده *', border: OutlineInputBorder())),
            ],
            const SizedBox(height: 10),
            TextField(controller: contact, decoration: const InputDecoration(labelText: 'راه ارتباطی (اختیاری)', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            CheckboxListTile(
              value: permission,
              onChanged: (value) => setState(() => permission = value ?? false),
              contentPadding: EdgeInsets.zero,
              title: const Text('تأیید می‌کنم اطلاعات واردشده صحیح است و اجازه انتشار آن را دارم.'),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: sending ? null : submit,
              icon: sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
              label: const Text('ارسال برای بررسی مدیریت'),
            ),
            const SizedBox(height: 8),
            const Text('معرفی پس از بررسی و تأیید مدیریت در بخش چهره‌های ماندگار نمایش داده می‌شود.', style: TextStyle(color: Colors.white60, height: 1.6)),
          ]);
        },
      ),
    ),
  );
}

class MemberMemorialsPage extends StatefulWidget {
  const MemberMemorialsPage({super.key, required this.token});
  final String token;
  @override
  State<MemberMemorialsPage> createState() => _MemberMemorialsPageState();
}

class _MemberMemorialsPageState extends State<MemberMemorialsPage> {
  late Future<List<Map<String, dynamic>>> request;
  @override
  void initState() { super.initState(); request = load(); }
  Future<List<Map<String, dynamic>>> load() async {
    final response = await http.get(
      Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials'),
      headers: {'Authorization': 'Bearer ${widget.token}'},
    ).timeout(const Duration(seconds: 20));
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? (data['message'] ?? 'دریافت صفحات انجام نشد.') : 'خطا در دریافت اطلاعات');
    }
    return data['items'] is List ? (data['items'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
  }
  Future<void> deleteMemorial(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف صفحه یادبود'),
        content: Text('صفحه «${item['title'] ?? ''}» و اطلاعات وابسته آن حذف شود؟ این کار برگشت‌پذیر نیست.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف دائمی')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final response = await http.delete(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/${item['id']}'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? data['message'] ?? 'حذف صفحه انجام نشد.' : 'حذف صفحه انجام نشد.');
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'صفحه حذف شد.')));
      if (mounted) setState(() { request = load(); });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> openTransfer(Map<String, dynamic> item) async {
    try {
      if (item['payment_method'] == 'online') {
        final checkout = await http.post(
          Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/${item['id']}/checkout'),
          headers: {'Authorization': 'Bearer ${widget.token}'},
        );
        final checkoutData = jsonDecode(utf8.decode(checkout.bodyBytes));
        if (checkout.statusCode >= 300 || checkoutData is! Map || checkoutData['ok'] != true || (checkoutData['checkout_url'] ?? '').toString().isEmpty) {
          throw Exception(checkoutData is Map ? checkoutData['message'] ?? 'لینک پرداخت دریافت نشد.' : 'لینک پرداخت دریافت نشد.');
        }
        await launchUrl(Uri.parse(checkoutData['checkout_url'].toString()), mode: LaunchMode.externalApplication);
        return;
      }
      final response = await http.get(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorial-form'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? data['message'] ?? 'اطلاعات پرداخت دریافت نشد.' : 'اطلاعات پرداخت دریافت نشد.');
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialTransferPage(
        token: widget.token,
        memorialId: int.parse(item['id'].toString()),
        amount: item['fee_amount']?.toString() ?? '0',
        card: data['payment_card']?.toString() ?? '',
        owner: data['payment_owner']?.toString() ?? '',
      )));
      if (mounted) setState(() { request = load(); });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('صفحات یادبود من'), actions: [IconButton(tooltip: 'ثبت صفحه یادبود', icon: const Icon(Icons.add_circle_outline), onPressed: () async { await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreateMemorialPage(token: widget.token))); if (mounted) setState(() { request = load(); }); })]),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: request,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text(snapshot.error.toString().replaceFirst('Exception: ', '')));
          final items = snapshot.data ?? [];
          if (items.isEmpty) return const Center(child: Text('هنوز صفحه یادبودی ثبت نکرده‌اید.'));
          return ListView.builder(
            padding: const EdgeInsets.all(14), itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final payment = item['payment_status']?.toString() ?? '';
              final status = item['status'] == 'publish' ? 'منتشرشده' : (payment == 'unpaid' ? 'در انتظار پرداخت' : (payment == 'review' ? 'در انتظار تأیید پرداخت' : (item['status'] == 'pending' ? 'در انتظار بررسی' : 'پیش‌نویس')));
              return Card(color: const Color(0xFF151410), child: ListTile(
                leading: const Icon(Icons.favorite_outline, color: Color(0xFFC9953F)),
                title: Text(item['title']?.toString() ?? ''),
                subtitle: Text(status),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (payment == 'review')
                    const Icon(Icons.hourglass_top, color: Colors.orangeAccent)
                  else if (payment == 'unpaid' || payment == 'rejected')
                    IconButton(
                      tooltip: 'ثبت یا ارسال مجدد اطلاعات پرداخت',
                      icon: const Icon(Icons.payments_outlined, color: Color(0xFFF1C979)),
                      onPressed: () => openTransfer(item),
                    )
                  else
                    IconButton(
                      tooltip: 'ویرایش صفحه',
                      icon: const Icon(Icons.edit_outlined, color: Color(0xFFC9953F)),
                      onPressed: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => CreateMemorialPage(token: widget.token, memorialId: int.tryParse(item['id'].toString())),
                        ));
                        if (mounted) setState(() { request = load(); });
                      },
                    ),
                  IconButton(
                    tooltip: 'حذف صفحه',
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    onPressed: () => deleteMemorial(item),
                  ),
                ]),
                onTap: item['status'] == 'publish' ? () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => MemorialDetailPage(id: int.tryParse(item['id'].toString()) ?? 0, token: widget.token),
                )) : null,
              ));
            },
          );
        },
      ),
    ),
  );
}

class MapPickerPage extends StatefulWidget {
  const MapPickerPage({super.key, required this.baladKey, this.initialLatitude, this.initialLongitude});
  final String baladKey;
  final double? initialLatitude;
  final double? initialLongitude;
  @override
  State<MapPickerPage> createState() => _MapPickerPageState();
}
class _MapPickerPageState extends State<MapPickerPage> {
  late LatLng selected;
  MapLibreMapController? controller;
  Circle? marker;
  static const LatLng defaultCenter = LatLng(31.2800, 49.6035);
  @override
  void initState() {
    super.initState();
    selected = widget.initialLatitude != null && widget.initialLongitude != null
        ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
        : defaultCenter;
  }
  Future<void> updateMarker(LatLng point) async {
    final map = controller;
    if (map == null) return;
    final options = CircleOptions(
      geometry: point, circleRadius: 9, circleColor: '#B58A45',
      circleStrokeColor: '#FFFFFF', circleStrokeWidth: 3,
    );
    try {
      if (marker == null) {
        marker = await map.addCircle(options);
      } else {
        await map.updateCircle(marker!, options);
      }
    } catch (_) {}
  }
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('انتخاب موقعیت مزار با نقشه بلد')),
      body: widget.baladKey.trim().isEmpty
          ? const Center(child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('کلید عمومی نقشه بلد در تنظیمات افزونه یادبود وارد نشده است. ابتدا کلید بلد را در سایت ذخیره کنید.', textAlign: TextAlign.center),
            ))
          : Stack(children: [
              MapLibreMap(
                styleString: 'https://tile-vector.services.balad.ir/styles/vector.json?api_key=${Uri.encodeQueryComponent(widget.baladKey.trim())}',
                initialCameraPosition: CameraPosition(target: selected, zoom: widget.initialLatitude != null ? 18 : 12),
                minMaxZoomPreference: const MinMaxZoomPreference(3, 20),
                rotateGesturesEnabled: false,
                onMapCreated: (mapController) => controller = mapController,
                onStyleLoadedCallback: () => updateMarker(selected),
                onMapClick: (point, coordinates) {
                  setState(() => selected = coordinates);
                  updateMarker(coordinates);
                },
              ),
              Positioned(
                top: 12, right: 12, left: 12,
                child: Card(
                  color: const Color(0xEE1A1F2B),
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Text('نقشه بلد را جابه‌جا کنید و برای انتخاب محل دقیق مزار، روی نقطه موردنظر بزنید.', style: TextStyle(height: 1.6)),
                  ),
                ),
              ),
              Positioned(
                left: 12, right: 12, bottom: 18,
                child: SafeArea(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(context, selected),
                    icon: const Icon(Icons.check),
                    label: const Text('تأیید موقعیت مزار'),
                  ),
                ),
              ),
            ]),
    ),
  );
}

class CreateMemorialPage extends StatefulWidget {
  const CreateMemorialPage({super.key, required this.token, this.memorialId});
  final String token;
  final int? memorialId;
  @override
  State<CreateMemorialPage> createState() => _CreateMemorialPageState();
}
class _CreateMemorialPageState extends State<CreateMemorialPage> {
  final name = TextEditingController();
  final prefix = TextEditingController();
  LatLng? selectedLocation;
  final Map<String, TextEditingController> fields = {};
  XFile? portraitImage;
  XFile? gravestoneImage;
  String imagePackage = 'free';
  String paymentMethod = 'card';
  late Future<Map<String, dynamic>> schemaRequest;
  bool saving = false;
  @override
  void initState() { super.initState(); schemaRequest = loadSchema(); }
  Future<Map<String, dynamic>> loadSchema() async {
    final r = await http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorial-form'), headers: {'Authorization': 'Bearer ${widget.token}'});
    final d = jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode != 200 || d is! Map || d['ok'] != true) throw Exception(d is Map ? d['message'] : 'فرم دریافت نشد');
    final schema = Map<String, dynamic>.from(d);
    if (schema['card_payment_enabled'] != true && schema['online_payment_enabled'] == true) paymentMethod = 'online';
    if (widget.memorialId != null) {
      final detailResponse = await http.get(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/${widget.memorialId}'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final detail = jsonDecode(utf8.decode(detailResponse.bodyBytes));
      if (detailResponse.statusCode != 200 || detail is! Map || detail['ok'] != true) {
        throw Exception(detail is Map ? detail['message'] ?? 'اطلاعات صفحه دریافت نشد.' : 'اطلاعات صفحه دریافت نشد.');
      }
      name.text = detail['title']?.toString() ?? '';
      prefix.text = detail['title_prefix']?.toString() ?? '';
      imagePackage = detail['image_package']?.toString() == 'paid' ? 'paid' : 'free';
      final savedLat = double.tryParse(detail['burial_lat']?.toString() ?? '');
      final savedLng = double.tryParse(detail['burial_lng']?.toString() ?? '');
      if (savedLat != null && savedLng != null) selectedLocation = LatLng(savedLat, savedLng);
      if (detail['fields'] is Map) {
        (detail['fields'] as Map).forEach((key, value) {
          fields[key.toString()] = TextEditingController(text: value?.toString() ?? '');
        });
      }
      schema['existing'] = detail;
    }
    return schema;
  }
  Future<void> uploadImages(int memorialId) async {
    if (portraitImage == null && gravestoneImage == null) return;
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/$memorialId/images'),
    );
    request.headers['Authorization'] = 'Bearer ${widget.token}';
    if (portraitImage != null) {
      request.files.add(await http.MultipartFile.fromPath('portrait', portraitImage!.path));
    }
    if (gravestoneImage != null) {
      request.files.add(await http.MultipartFile.fromPath('gravestone', gravestoneImage!.path));
    }
    final streamed = await request.send().timeout(const Duration(seconds: 90));
    final response = await http.Response.fromStream(streamed);
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? (data['message'] ?? 'بارگذاری تصاویر انجام نشد.') : 'بارگذاری تصاویر انجام نشد.');
    }
  }
  Future<void> chooseImage(bool portrait) async {
    final image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
    if (image != null && mounted) setState(() { if (portrait) { portraitImage = image; } else { gravestoneImage = image; } });
  }
  Future<void> save() async {
    if (name.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نام متوفی الزامی است.'))); return; }
    setState(() => saving = true);
    try {
      final body = {'full_name': name.text.trim(), 'title_prefix': prefix.text, 'payment_method': paymentMethod, 'image_package': imagePackage, 'burial_lat': selectedLocation?.latitude.toStringAsFixed(7) ?? '', 'burial_lng': selectedLocation?.longitude.toStringAsFixed(7) ?? '', 'custom_fields': fields.map((k,v) => MapEntry(k,v.text))};
      final uri = Uri.parse(widget.memorialId == null
        ? 'https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials'
        : 'https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/${widget.memorialId}');
      final r = widget.memorialId == null
        ? await http.post(uri, headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json; charset=utf-8'}, body: jsonEncode(body))
        : await http.put(uri, headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json; charset=utf-8'}, body: jsonEncode(body));
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      if (r.statusCode == 409 && d is Map && d['data'] is Map && d['data']['duplicate'] == 1) {
        final duplicate = Map<String, dynamic>.from(d['data']);
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('احتمال ثبت تکراری'),
            content: Text('صفحه «${duplicate['title'] ?? ''}» با مشخصات مشابه پیدا شد. برای جلوگیری از ایجاد صفحه تکراری، ابتدا آن را بررسی کنید.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('بستن')),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialDetailPage(
                    id: int.tryParse(duplicate['memorial_id'].toString()) ?? 0,
                    token: widget.token,
                  )));
                },
                child: Text(duplicate['can_request'] == true ? 'مشاهده و درخواست همکاری' : 'مشاهده صفحه'),
              ),
            ],
          ),
        );
        return;
      }
      if (r.statusCode >= 300 || d is! Map || d['ok'] != true) throw Exception(d is Map ? d['message'] : 'ثبت انجام نشد');
      if (portraitImage != null || gravestoneImage != null) { await uploadImages(int.parse(d['id'].toString())); }
      if (mounted && d['requires_payment'] == true && (d['checkout_url']?.toString() ?? '').isNotEmpty) {
        await launchUrl(Uri.parse(d['checkout_url'].toString()), mode: LaunchMode.externalApplication);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('پس از پرداخت موفق، وضعیت صفحه در پنل به‌روزرسانی می‌شود.')));
          Navigator.pop(context);
        }
      } else if (mounted && d['requires_payment'] == true) {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialTransferPage(token: widget.token, memorialId: int.parse(d['id'].toString()), amount: d['fee_amount']?.toString() ?? '0', card: d['payment_card']?.toString() ?? '', owner: d['payment_owner']?.toString() ?? '')));
        if (mounted) Navigator.pop(context);
      } else if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message']?.toString() ?? 'ثبت شد'))); Navigator.pop(context); }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally { if (mounted) setState(() => saving = false); }
  }
  @override
  void dispose() { name.dispose(); prefix.dispose(); for (final c in fields.values) { c.dispose(); } super.dispose(); }
  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: Text(widget.memorialId == null ? 'ثبت صفحه یادبود' : 'ویرایش صفحه یادبود')),
    body: FutureBuilder<Map<String,dynamic>>(future: schemaRequest, builder: (context,s) {
      if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (s.hasError || !s.hasData) return Center(child: Text(s.error?.toString() ?? 'فرم در دسترس نیست'));
      final data=s.data!;
      final paid=data['fee_mode']=='paid';
      final titles=data['memorial_titles'] is List ? (data['memorial_titles'] as List).map((e)=>e.toString()).toList() : <String>[];
      final configured=data['fields'] is List ? (data['fields'] as List).whereType<Map>().toList() : <Map>[];
      for(final f in configured) { final k=f['key'].toString(); fields.putIfAbsent(k,()=>TextEditingController()); }
      return ListView(padding: const EdgeInsets.all(16), children: [
        if(paid && widget.memorialId == null) Card(
          color: const Color(0xFF211A10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('انتخاب طرح صفحه یادبود', style: TextStyle(color: Color(0xFFF1C979), fontWeight: FontWeight.bold, fontSize: 17)),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero, value: 'free', groupValue: imagePackage,
                onChanged: (value) => setState(() => imagePackage = value ?? 'free'),
                title: const Text('طرح رایگان'), subtitle: const Text('ثبت صفحه بدون امکان افزودن تصویر'),
              ),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero, value: 'paid', groupValue: imagePackage,
                onChanged: data['card_payment_enabled'] == true || data['online_payment_enabled'] == true
                  ? (value) => setState(() => imagePackage = value ?? 'free') : null,
                title: const Text('طرح ویژه همراه تصویر'),
                subtitle: Text(data['card_payment_enabled'] == true || data['online_payment_enabled'] == true
                  ? 'هزینه: ${data['image_package_fee'] ?? 200000} تومان'
                  : 'روش پرداختی برای طرح ویژه فعال نیست.'),
              ),
              if (imagePackage == 'paid') ...[
                const Divider(color: Color(0xFF6B512A)),
                if (data['card_payment_enabled'] == true)
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero, value: 'card', groupValue: paymentMethod,
                    onChanged: (value) => setState(() => paymentMethod = value ?? 'card'),
                    title: const Text('کارت‌به‌کارت و تأیید مدیر'),
                  ),
                if (data['online_payment_enabled'] == true)
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero, value: 'online', groupValue: paymentMethod,
                    onChanged: (value) => setState(() => paymentMethod = value ?? 'online'),
                    title: const Text('پرداخت آنلاین از طریق درگاه بانکی'),
                  ),
                if (paymentMethod == 'card' && data['card_payment_enabled'] == true) ...[
                  Text('شماره کارت: ${data['payment_card'] ?? ''}'),
                  Text('به نام: ${data['payment_owner'] ?? ''}'),
                  const Text('پس از ثبت صفحه، شماره پیگیری کارت‌به‌کارت را وارد کنید تا مدیر آن را بررسی کند.', style: TextStyle(height: 1.6)),
                ],
              ],
            ]),
          ),
        ),
        const Text('اطلاعات متوفی',style: TextStyle(color: Color(0xFFF1C979),fontSize:18,fontWeight:FontWeight.bold)),
        const SizedBox(height:10),
        TextField(controller:name,decoration:const InputDecoration(labelText:'نام متوفی *',border:OutlineInputBorder())),
        const SizedBox(height:10),
        if(titles.isNotEmpty) DropdownButtonFormField<String>(value:prefix.text.isEmpty?'':prefix.text,decoration:const InputDecoration(labelText:'عنوان',border:OutlineInputBorder()),items:[const DropdownMenuItem(value:'',child:Text('بدون عنوان')),...titles.map((v)=>DropdownMenuItem(value:v,child:Text(v)))],onChanged:(v)=>prefix.text=v??''),
        const SizedBox(height:10),
        ...configured.map((f) { final k=f['key'].toString(); return Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:fields[k],maxLines:f['type']=='textarea'?4:1,keyboardType:f['type']=='number'?TextInputType.number:TextInputType.text,decoration:InputDecoration(labelText:'${f['label']}${f['required']==true?' *':''}',border:const OutlineInputBorder()))); }),
        const Divider(),
        if (!paid || (widget.memorialId != null && imagePackage == 'paid' && (data['existing']?['payment_status'] == 'paid'))) ...[
          const Text('تصاویر صفحه یادبود',style:TextStyle(color:Color(0xFFF1C979),fontWeight:FontWeight.bold)),
          const SizedBox(height:8),
          OutlinedButton.icon(onPressed:saving?null:()=>chooseImage(true),icon:const Icon(Icons.person_outline),label:Text(portraitImage==null?'انتخاب تصویر متوفی': 'تصویر متوفی: ${portraitImage!.name}')),
          OutlinedButton.icon(onPressed:saving?null:()=>chooseImage(false),icon:const Icon(Icons.image_outlined),label:Text(gravestoneImage==null?'انتخاب تصویر سنگ مزار': 'تصویر سنگ مزار: ${gravestoneImage!.name}')),
        ] else
          const Text('بارگذاری تصاویر پس از تأیید پرداخت طرح ویژه فعال می‌شود.', style: TextStyle(color: Colors.white60)),
        const Divider(),
        const Text('موقعیت مزار (اختیاری)',style:TextStyle(color:Color(0xFFF1C979))),
        const SizedBox(height:8),
        OutlinedButton.icon(
          onPressed: saving ? null : () async {
            final picked = await Navigator.of(context).push<LatLng>(MaterialPageRoute(builder: (_) => MapPickerPage(
              baladKey: data['balad_public_key']?.toString() ?? '',
              initialLatitude: selectedLocation?.latitude,
              initialLongitude: selectedLocation?.longitude,
            )));
            if (picked != null && mounted) setState(() => selectedLocation = picked);
          },
          icon: const Icon(Icons.map_outlined),
          label: Text(selectedLocation == null ? 'انتخاب محل مزار روی نقشه بلد' : 'تغییر محل انتخاب‌شده روی نقشه بلد'),
        ),
        if (selectedLocation != null)
          const Text('موقعیت مزار روی نقشه بلد انتخاب شده است.', style: TextStyle(color: Colors.white70)),
        const SizedBox(height:16),
        FilledButton.icon(onPressed:saving?null:save,icon:saving?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.save_outlined),label:Text(widget.memorialId != null ? 'ذخیره تغییرات' : (paid?'ثبت صفحه و ادامه پرداخت':'ثبت صفحه یادبود'))),
      ]);
    }),
  ));
}


class MemberProfilePage extends StatefulWidget {
  const MemberProfilePage({super.key, required this.token, required this.initial, required this.onSaved, required this.onPasswordChanged});
  final String token;
  final Map<String, dynamic> initial;
  final ValueChanged<Map<String, dynamic>> onSaved;
  final Future<void> Function() onPasswordChanged;
  @override
  State<MemberProfilePage> createState() => _MemberProfilePageState();
}

class _MemberProfilePageState extends State<MemberProfilePage> {
  late final TextEditingController name;
  late final TextEditingController email;
  late final TextEditingController phone;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.initial['name']?.toString() ?? '');
    email = TextEditingController(text: widget.initial['email']?.toString() ?? '');
    phone = TextEditingController(text: widget.initial['phone']?.toString() ?? '');
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نام نمایشی الزامی است.')));
      return;
    }
    setState(() => saving = true);
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/profile'),
        headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json; charset=utf-8'},
        body: jsonEncode({'display_name': name.text.trim(), 'email': email.text.trim(), 'phone': phone.text.trim()}),
      ).timeout(const Duration(seconds: 20));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true || data['user'] is! Map) {
        throw Exception(data is Map ? (data['message'] ?? 'ذخیره اطلاعات انجام نشد.') : 'ذخیره اطلاعات انجام نشد.');
      }
      final user = Map<String, dynamic>.from(data['user']);
      widget.onSaved(user);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'ذخیره شد.')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() { name.dispose(); email.dispose(); phone.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('ویرایش اطلاعات حساب')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'نام و نام خانوادگی', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'ایمیل (اختیاری)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'شماره موبایل', border: OutlineInputBorder())),
        const SizedBox(height: 18),
        FilledButton(onPressed: saving ? null : save, child: saving ? const CircularProgressIndicator() : const Text('ذخیره تغییرات')),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberPasswordPage(token: widget.token, onChanged: widget.onPasswordChanged))), icon: const Icon(Icons.lock_reset), label: const Text('تغییر رمز عبور')),
      ]),
    ),
  );
}


class MemberPasswordPage extends StatefulWidget {
  const MemberPasswordPage({super.key, required this.token, required this.onChanged});
  final String token;
  final Future<void> Function() onChanged;
  @override
  State<MemberPasswordPage> createState() => _MemberPasswordPageState();
}

class _MemberPasswordPageState extends State<MemberPasswordPage> {
  final current = TextEditingController();
  final next = TextEditingController();
  final confirm = TextEditingController();
  bool saving = false;

  Future<void> save() async {
    if (next.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('رمز جدید باید حداقل ۸ نویسه باشد.')));
      return;
    }
    if (next.text != confirm.text) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تکرار رمز جدید یکسان نیست.')));
      return;
    }
    setState(() => saving = true);
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/password'),
        headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json; charset=utf-8'},
        body: jsonEncode({'current_password': current.text, 'new_password': next.text, 'confirm_password': confirm.text}),
      ).timeout(const Duration(seconds: 20));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? (data['message'] ?? 'تغییر رمز عبور انجام نشد.') : 'تغییر رمز عبور انجام نشد.');
      }
      await widget.onChanged();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'رمز عبور تغییر کرد.')));
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() { current.dispose(); next.dispose(); confirm.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('تغییر رمز عبور')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: current, obscureText: true, decoration: const InputDecoration(labelText: 'رمز عبور فعلی', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: next, obscureText: true, decoration: const InputDecoration(labelText: 'رمز عبور جدید (حداقل ۸ نویسه)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: confirm, obscureText: true, decoration: const InputDecoration(labelText: 'تکرار رمز عبور جدید', border: OutlineInputBorder())),
        const SizedBox(height: 18),
        FilledButton(onPressed: saving ? null : save, child: saving ? const CircularProgressIndicator() : const Text('تغییر رمز عبور')),
      ]),
    ),
  );
}

class MemorialTransferPage extends StatefulWidget {
  const MemorialTransferPage({super.key,required this.token,required this.memorialId,required this.amount,required this.card,required this.owner});
  final String token; final int memorialId; final String amount; final String card; final String owner;
  @override State<MemorialTransferPage> createState()=>_MemorialTransferPageState();
}
class _MemorialTransferPageState extends State<MemorialTransferPage>{
  final tracking=TextEditingController(); final note=TextEditingController(); bool sending=false;
  Future<void> submit() async {
    if(tracking.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('شماره پیگیری را وارد کنید.')));return;}
    setState(()=>sending=true);
    try{
      final r=await http.post(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/${widget.memorialId}/transfer'),headers:{'Authorization':'Bearer ${widget.token}','Content-Type':'application/json; charset=utf-8'},body:jsonEncode({'tracking':tracking.text.trim(),'transfer_note':note.text.trim()}));
      final d=jsonDecode(utf8.decode(r.bodyBytes));
      if(r.statusCode!=200||d is! Map||d['ok']!=true)throw Exception(d is Map?d['message']:'ارسال اطلاعات پرداخت ناموفق بود');
      if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(d['message']?.toString()??'ارسال شد')));Navigator.pop(context);}
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}
    finally{if(mounted)setState(()=>sending=false);}
  }
  @override void dispose(){tracking.dispose();note.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Directionality(textDirection:TextDirection.rtl,child:Scaffold(
    appBar:AppBar(title:const Text('اطلاعات پرداخت')),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      Card(color:const Color(0xFF201A10),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('کارت‌به‌کارت',style:TextStyle(color:Color(0xFFF1C979),fontSize:18,fontWeight:FontWeight.bold)),
        const SizedBox(height:8),Text('مبلغ: ${widget.amount} تومان'),Text('شماره کارت: ${widget.card}'),Text('به نام: ${widget.owner}'),
      ]))),
      const SizedBox(height:14),
      TextField(controller:tracking,decoration:const InputDecoration(labelText:'شماره پیگیری تراکنش *',border:OutlineInputBorder())),
      const SizedBox(height:12),
      TextField(controller:note,maxLines:3,decoration:const InputDecoration(labelText:'توضیحات (اختیاری)',border:OutlineInputBorder())),
      const SizedBox(height:18),
      FilledButton(onPressed:sending?null:submit,child:sending?const CircularProgressIndicator():const Text('ارسال برای تأیید مدیر')),
    ]),
  ));
}


class SupportTicketsPage extends StatefulWidget {
  final String token;
  const SupportTicketsPage({super.key, required this.token});
  @override
  State<SupportTicketsPage> createState() => _SupportTicketsPageState();
}
class _SupportTicketsPageState extends State<SupportTicketsPage> {
  static const base = 'https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/tickets';
  bool loading = true;
  String error = '';
  List<Map<String,dynamic>> items = [];
  Map<String,dynamic> ticketForm = {};
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() { loading=true; error=''; });
    try {
      final formResponse=await http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ticket-form'),headers:{'Authorization':'Bearer ${widget.token}'});
      final formData=jsonDecode(utf8.decode(formResponse.bodyBytes));
      if(formResponse.statusCode==200 && formData is Map && formData['ok']==true) ticketForm=Map<String,dynamic>.from(formData);
      final r=await http.get(Uri.parse(base),headers:{'Authorization':'Bearer ${widget.token}'}).timeout(const Duration(seconds:20));
      final d=jsonDecode(utf8.decode(r.bodyBytes));
      if(r.statusCode!=200 || d is! Map || d['ok']!=true) throw Exception(d is Map ? d['message']??'خطا در دریافت تیکت‌ها' : 'خطا');
      if(mounted) setState(()=>items=(d['items'] as List? ?? []).map((e)=>Map<String,dynamic>.from(e)).toList());
    } catch(e) { if(mounted) setState(()=>error=e.toString().replaceFirst('Exception: ','')); }
    finally { if(mounted) setState(()=>loading=false); }
  }
  Future<void> create() async {
    final subject=TextEditingController(), message=TextEditingController();
    final custom=(ticketForm['fields'] as List? ?? []).whereType<Map>().map((f)=>MapEntry(f['id'].toString(),TextEditingController())).toList();
    final departments=(ticketForm['departments'] as List? ?? []).whereType<Map>().toList();
    String department=departments.isNotEmpty?departments.first['id'].toString():'support';
    String priority='normal';
    XFile? attachment;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(
      builder:(ctx,refresh)=>AlertDialog(
        title:const Text('ثبت تیکت پشتیبانی'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          TextField(controller:subject,decoration:const InputDecoration(labelText:'موضوع')),
          if(departments.isNotEmpty) DropdownButtonFormField<String>(value:department,decoration:const InputDecoration(labelText:'دپارتمان'),items:departments.map((d)=>DropdownMenuItem(value:d['id'].toString(),child:Text(d['name'].toString()))).toList(),onChanged:(v)=>refresh(()=>department=v??department)),
          DropdownButtonFormField<String>(value:priority,decoration:const InputDecoration(labelText:'اولویت'),items:const [DropdownMenuItem(value:'low',child:Text('کم')),DropdownMenuItem(value:'normal',child:Text('عادی')),DropdownMenuItem(value:'high',child:Text('زیاد')),DropdownMenuItem(value:'urgent',child:Text('فوری'))],onChanged:(v)=>refresh(()=>priority=v??priority)),
          ...custom.map((entry){final field=(ticketForm['fields'] as List).firstWhere((f)=>f['id'].toString()==entry.key);return TextField(controller:entry.value,decoration:InputDecoration(labelText:'${field['label']}${field['required']==true?' *':''}'));}),
          TextField(controller:message,minLines:4,maxLines:7,decoration:const InputDecoration(labelText:'شرح درخواست')),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf']);
              final path = picked.isNotEmpty ? picked.single.path : null;
              if (path != null) refresh(() => attachment = XFile(path));
            },
            icon: const Icon(Icons.attach_file),
            label: Text(attachment == null ? 'پیوست تصویر (اختیاری)' : attachment!.name),
          ),
        ])),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('ثبت'))],
      )));
    if(ok!=true || subject.text.trim().isEmpty || message.text.trim().isEmpty) return;
    final customValues=<String,String>{for(final entry in custom) entry.key:entry.value.text.trim()};
    try {
      final request = http.MultipartRequest('POST', Uri.parse(base));
      request.headers['Authorization'] = 'Bearer ${widget.token}';
      request.fields.addAll({
        'subject': subject.text.trim(),
        'message': message.text.trim(),
        'department': department,
        'priority': priority,
        'custom_fields': jsonEncode(customValues),
      });
      if (attachment != null) request.files.add(await http.MultipartFile.fromPath('attachment', attachment!.path));
      final streamed = await request.send().timeout(const Duration(seconds: 60));
      final r = await http.Response.fromStream(streamed);
      final d=jsonDecode(utf8.decode(r.bodyBytes));
      if(r.statusCode>=300 || d is! Map || d['ok']!=true) throw Exception(d is Map?d['message']??'ثبت نشد':'ثبت نشد');
      await load();
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تیکت ثبت شد.')));
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ','')))); }
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('تیکت‌های پشتیبانی'),actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),
    floatingActionButton:FloatingActionButton.extended(onPressed:create,icon:const Icon(Icons.add),label:const Text('تیکت جدید')),
    body:loading?const Center(child:CircularProgressIndicator()):error.isNotEmpty?Center(child:Text(error)):items.isEmpty?const Center(child:Text('هنوز تیکتی ثبت نکرده‌اید.')):RefreshIndicator(onRefresh:load,child:ListView.builder(itemCount:items.length,itemBuilder:(ctx,i){final x=items[i];return Card(child:ListTile(title:Text(x['subject']?.toString()??''),subtitle:Text('${x['ticket_number']??''} • ${x['department']??''}'),trailing:Text(x['status']?.toString()??''),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>TicketDetailPage(token:widget.token,id:int.parse(x['id'].toString())))).then((_)=>load())));})));
}

class TicketDetailPage extends StatefulWidget {
  final String token; final int id;
  const TicketDetailPage({super.key,required this.token,required this.id});
  @override
  State<TicketDetailPage> createState()=>_TicketDetailPageState();
}
class _TicketDetailPageState extends State<TicketDetailPage>{
  Map<String,dynamic>? data; bool loading=true; final reply=TextEditingController(); XFile? replyAttachment;
  Future<void> load() async { try {final r=await http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/tickets/${widget.id}'),headers:{'Authorization':'Bearer ${widget.token}'});final d=jsonDecode(utf8.decode(r.bodyBytes));if(r.statusCode!=200||d is! Map||d['ok']!=true)throw Exception(d is Map?d['message']??'خطا':'خطا');if(mounted)setState(()=>data=Map<String,dynamic>.from(d));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>loading=false);} }
  @override void initState(){super.initState();load();}
  Future<void> send() async {
    if (reply.text.trim().isEmpty) return;
    try {
      final request = http.MultipartRequest('POST', Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/tickets/${widget.id}/reply'));
      request.headers['Authorization'] = 'Bearer ${widget.token}';
      request.fields['message'] = reply.text.trim();
      if (replyAttachment != null) request.files.add(await http.MultipartFile.fromPath('attachment', replyAttachment!.path));
      final streamed = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamed);
      final result = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || result is! Map || result['ok'] != true) throw Exception(result is Map ? result['message'] ?? 'ارسال نشد' : 'ارسال نشد');
      reply.clear();
      if (mounted) setState(() { loading = true; replyAttachment = null; });
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }
  Future<void> toggleStatus() async {
    final current = data?['ticket']?['status']?.toString() ?? '';
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/tickets/${widget.id}/toggle'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final result = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || result is! Map || result['ok'] != true) {
        throw Exception(result is Map ? result['message'] ?? 'تغییر وضعیت انجام نشد.' : 'تغییر وضعیت انجام نشد.');
      }
      await load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(current == 'closed' ? 'تیکت دوباره باز شد.' : 'تیکت بسته شد.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('گفت‌وگوی پشتیبانی'),actions:[if(data!=null) IconButton(tooltip:(data!['ticket']?['status']?.toString()=='closed')?'بازگشایی تیکت':'بستن تیکت',onPressed:toggleStatus,icon:Icon(data!['ticket']?['status']?.toString()=='closed'?Icons.lock_open_outlined:Icons.lock_outline))]),body:loading?const Center(child:CircularProgressIndicator()):data==null?const Center(child:Text('تیکت در دسترس نیست')):Column(children:[Expanded(child:ListView(padding:const EdgeInsets.all(14),children:[Text(data!['ticket']?['subject']?.toString()??'',style:Theme.of(context).textTheme.titleLarge),...(data!['messages'] as List? ?? []).map((m)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(m['sender_role']=='admin'?'پشتیبانی':'شما',style:const TextStyle(color:Color(0xFFF1C979))),const SizedBox(height:6),Text(m['message']?.toString()??''),if((m['attachment_url']??'').toString().isNotEmpty)TextButton.icon(onPressed:()=>launchUrl(Uri.parse(m['attachment_url'].toString()),mode:LaunchMode.externalApplication),icon:const Icon(Icons.attach_file),label:const Text('مشاهده پیوست'))]))))])),Padding(padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:TextField(controller:reply,decoration:InputDecoration(hintText:replyAttachment==null?'پاسخ شما':'پاسخ شما • ${replyAttachment!.name}'))),IconButton(tooltip:'افزودن پیوست',onPressed:()async{final picked=await FilePicker.pickFiles(type:FileType.custom,allowedExtensions:['jpg','jpeg','png','webp','pdf']);final path=picked.isNotEmpty?picked.single.path:null;if(path!=null&&mounted)setState(()=>replyAttachment=XFile(path));},icon:const Icon(Icons.attach_file,color:Color(0xFFF1C979))),IconButton(onPressed:send,icon:const Icon(Icons.send,color:Color(0xFFF1C979)))]))]));
}

class MemberAnnouncementsPage extends StatefulWidget {
  const MemberAnnouncementsPage({super.key, required this.token});
  final String token;
  @override
  State<MemberAnnouncementsPage> createState() => _MemberAnnouncementsPageState();
}

class _MemberAnnouncementsPageState extends State<MemberAnnouncementsPage> {
  bool loading = true;
  String error = '';
  Map<String, dynamic> form = {};
  List<Map<String, dynamic>> items = [];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = ''; });
    try {
      final results = await Future.wait([
        http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/announcements/form'), headers: {'Authorization': 'Bearer ${widget.token}'}),
        http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/announcements'), headers: {'Authorization': 'Bearer ${widget.token}'}),
      ]);
      final formData = jsonDecode(utf8.decode(results[0].bodyBytes));
      final listData = jsonDecode(utf8.decode(results[1].bodyBytes));
      if (results[0].statusCode != 200 || formData is! Map || formData['ok'] != true ||
          results[1].statusCode != 200 || listData is! Map || listData['ok'] != true) throw Exception('دریافت اطلاعات اعلامیه‌ها ناموفق بود.');
      form = Map<String, dynamic>.from(formData);
      items = (listData['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> createAnnouncement() async {
    final title = TextEditingController();
    final date = TextEditingController();
    String? type;
    XFile? image;
    final types = form['ceremony_types'] is Map ? Map<String, dynamic>.from(form['ceremony_types']) : <String, dynamic>{};
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: const Text('ثبت اعلامیه مراسم'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان اعلامیه *')),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: type,
            decoration: const InputDecoration(labelText: 'نوع مراسم *'),
            items: types.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value.toString()))).toList(),
            onChanged: (value) => refresh(() => type = value),
          ),
          const SizedBox(height: 8),
          TextField(controller: date, decoration: const InputDecoration(labelText: 'تاریخ شمسی (مثلاً ۱۴۰۵/۰۱/۱۵) *')),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
              if (picked != null) refresh(() => image = picked);
            },
            icon: const Icon(Icons.image_outlined),
            label: Text(image == null ? 'انتخاب تصویر اعلامیه *' : image!.name),
          ),
          if (form['mode'] == 'paid') Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('هزینه: ${form['price'] ?? 0} تومان\nشماره کارت: ${form['card_number'] ?? ''}\nبه نام: ${form['card_owner'] ?? ''}', style: const TextStyle(color: Color(0xFFF1C979), height: 1.6)),
          ),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبت اعلامیه')),
        ],
      ),
    ));
    if (accepted != true || title.text.trim().isEmpty || type == null || date.text.trim().isEmpty || image == null) return;
    try {
      final request = http.MultipartRequest('POST', Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/announcements'));
      request.headers['Authorization'] = 'Bearer ${widget.token}';
      request.fields.addAll({'title': title.text.trim(), 'ceremony_type': type!, 'ceremony_date': date.text.trim()});
      request.files.add(await http.MultipartFile.fromPath('image_file', image!.path));
      final streamed = await request.send().timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ثبت اعلامیه انجام نشد.' : 'ثبت اعلامیه انجام نشد.');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'اعلامیه ثبت شد.')));
      if (data['state'] == 'awaiting_payment') {
        await submitTracking(int.parse(data['id'].toString()), data['price']?.toString() ?? '0', data['card_number']?.toString() ?? '', data['card_owner']?.toString() ?? '');
      }
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> submitTracking(int id, String price, String card, String owner) async {
    final code = TextEditingController();
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('ثبت شماره پیگیری پرداخت'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('مبلغ: $price تومان\nشماره کارت: $card\nبه نام: $owner'),
        TextField(controller: code, decoration: const InputDecoration(labelText: 'شماره پیگیری تراکنش')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('بعداً')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ارسال برای بررسی')),
      ],
    ));
    if (accepted != true || code.text.trim().isEmpty) return;
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/announcements/$id/tracking'),
        headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json'},
        body: jsonEncode({'tracking_code': code.text.trim()}),
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ارسال پیگیری انجام نشد.' : 'ارسال پیگیری انجام نشد.');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'ارسال شد.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('اعلامیه‌های من'), actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))]),
      floatingActionButton: FloatingActionButton.extended(onPressed: createAnnouncement, icon: const Icon(Icons.add), label: const Text('ثبت اعلامیه')),
      body: loading ? const Center(child: CircularProgressIndicator()) : error.isNotEmpty
        ? Center(child: Text(error))
        : items.isEmpty ? const Center(child: Text('هنوز اعلامیه‌ای ثبت نکرده‌اید.'))
        : RefreshIndicator(onRefresh: load, child: ListView.builder(
            padding: const EdgeInsets.all(12), itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final state = item['state']?.toString() ?? '';
              final image = item['image']?.toString() ?? '';
              return Card(child: ListTile(
                leading: image.isEmpty ? const Icon(Icons.campaign_outlined) : Image.network(image, width: 52, height: 52, fit: BoxFit.cover),
                title: Text(item['title']?.toString() ?? ''),
                subtitle: Text('${item['ceremony_label'] ?? ''} • ${item['ceremony_date'] ?? ''}\n${state == 'published' ? 'منتشر شده' : state == 'pending_review' ? 'در انتظار بررسی پرداخت' : state}'),
                isThreeLine: true,
                trailing: state == 'awaiting_payment'
                  ? IconButton(tooltip: 'ثبت شماره پیگیری', onPressed: () => submitTracking(int.parse(item['id'].toString()), form['price']?.toString() ?? '0', form['card_number']?.toString() ?? '', form['card_owner']?.toString() ?? ''), icon: const Icon(Icons.payments_outlined, color: Color(0xFFF1C979)))
                  : const Icon(Icons.hourglass_top, color: Colors.orangeAccent),
                onTap: (item['published_url'] ?? '').toString().isNotEmpty ? () => launchUrl(Uri.parse(item['published_url'].toString()), mode: LaunchMode.externalApplication) : null,
              ));
            },
          )),
    ),
  );
}

class MemberPeoplePage extends StatefulWidget {
  const MemberPeoplePage({super.key, required this.token});
  final String token;
  @override
  State<MemberPeoplePage> createState() => _MemberPeoplePageState();
}

class _MemberPeoplePageState extends State<MemberPeoplePage> {
  bool loading = true;
  String error = '';
  List<Map<String, dynamic>> items = [];
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() { loading = true; error = ''; });
    try {
      final response = await http.get(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/people'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'دریافت معرفی‌ها ناموفق بود.' : 'دریافت معرفی‌ها ناموفق بود.');
      items = (data['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }
  String statusLabel(String status) => switch (status) {
    'publish' => 'تأیید و منتشر شده',
    'pending' => 'در انتظار بررسی مدیر',
    'draft' => 'پیش‌نویس',
    'private' => 'خصوصی',
    _ => status,
  };
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('معرفی‌های چهره من'), actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))]),
      body: loading ? const Center(child: CircularProgressIndicator()) : error.isNotEmpty
        ? Center(child: Text(error))
        : items.isEmpty ? const Center(child: Text('هنوز معرفی چهره‌ای ارسال نکرده‌اید.'))
        : RefreshIndicator(onRefresh: load, child: ListView.builder(
            padding: const EdgeInsets.all(12), itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Card(child: ListTile(
                title: Text(item['title']?.toString() ?? ''),
                subtitle: Text('${item['category'] ?? ''} • ${statusLabel(item['status']?.toString() ?? '')}'),
                trailing: item['status'] == 'publish' ? const Icon(Icons.chevron_left) : const Icon(Icons.hourglass_top, color: Colors.orangeAccent),
                onTap: item['status'] == 'publish' ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialDetailPage(id: int.parse(item['id'].toString()), token: widget.token))) : null,
              ));
            },
          )),
    ),
  );
}

class MemberAdsPage extends StatefulWidget {
  const MemberAdsPage({super.key, required this.token});
  final String token;
  @override
  State<MemberAdsPage> createState() => _MemberAdsPageState();
}

class _MemberAdsPageState extends State<MemberAdsPage> {
  bool loading = true;
  String error = '';
  Map<String, dynamic> form = {};
  List<Map<String, dynamic>> ads = [];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = ''; });
    try {
      final results = await Future.wait([
        http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ads/form'), headers: {'Authorization': 'Bearer ${widget.token}'}),
        http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ads'), headers: {'Authorization': 'Bearer ${widget.token}'}),
      ]);
      final formData = jsonDecode(utf8.decode(results[0].bodyBytes));
      final adsData = jsonDecode(utf8.decode(results[1].bodyBytes));
      if (results[0].statusCode != 200 || formData is! Map || formData['ok'] != true ||
          results[1].statusCode != 200 || adsData is! Map || adsData['ok'] != true) {
        throw Exception('دریافت اطلاعات تبلیغات ناموفق بود.');
      }
      form = Map<String, dynamic>.from(formData);
      ads = (adsData['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> createAd() async {
    final title = TextEditingController();
    final subtitle = TextEditingController();
    final description = TextEditingController();
    final phone = TextEditingController();
    final address = TextEditingController();
    XFile? image;
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: const Text('ثبت تبلیغ جدید'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان تبلیغ *')),
          TextField(controller: subtitle, decoration: const InputDecoration(labelText: 'زیرعنوان')),
          TextField(controller: description, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'متن تبلیغ')),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'شماره تماس')),
          TextField(controller: address, decoration: const InputDecoration(labelText: 'نشانی')),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
              if (picked != null) refresh(() => image = picked);
            },
            icon: const Icon(Icons.image_outlined),
            label: Text(image == null ? 'انتخاب تصویر تبلیغ' : image!.name),
          ),
          if (form['mode'] == 'paid') Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('هزینه ثبت تبلیغ: ${form['price'] ?? 0} تومان\nشماره کارت: ${form['card_number'] ?? ''}\nبه نام: ${form['card_owner'] ?? ''}', style: const TextStyle(color: Color(0xFFF1C979), height: 1.6)),
          ),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبت تبلیغ')),
        ],
      ),
    ));
    if (accepted != true || title.text.trim().isEmpty) return;
    try {
      final request = http.MultipartRequest('POST', Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ads'));
      request.headers['Authorization'] = 'Bearer ${widget.token}';
      request.fields.addAll({
        'title': title.text.trim(), 'subtitle': subtitle.text.trim(), 'ad_text': description.text.trim(),
        'phone': phone.text.trim(), 'address': address.text.trim(),
      });
      if (image != null) request.files.add(await http.MultipartFile.fromPath('image_file', image!.path));
      final streamed = await request.send().timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? data['message'] ?? 'ثبت تبلیغ انجام نشد.' : 'ثبت تبلیغ انجام نشد.');
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'تبلیغ ثبت شد.')));
      if (data['state'] == 'awaiting_payment' && data['id'] != null) {
        await submitTracking(int.parse(data['id'].toString()), 'awaiting_payment');
      }
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> submitTracking(int id, String state) async {
    final code = TextEditingController();
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(state == 'awaiting_renewal_payment' ? 'پیگیری پرداخت تمدید' : 'ثبت شماره پیگیری تبلیغ'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('مبلغ: ${form['price'] ?? 0} تومان\nکارت: ${form['card_number'] ?? ''}\nبه نام: ${form['card_owner'] ?? ''}'),
        TextField(controller: code, decoration: const InputDecoration(labelText: 'شماره پیگیری تراکنش')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('بعداً')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ارسال برای بررسی')),
      ],
    ));
    if (accepted != true || code.text.trim().isEmpty) return;
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ads/$id/tracking'),
        headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json'},
        body: jsonEncode({'tracking_code': code.text.trim()}),
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ارسال پیگیری انجام نشد.' : 'ارسال پیگیری انجام نشد.');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'ارسال شد.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> renew(Map<String, dynamic> item) async {
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ads/${item['id']}/renew'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'تمدید انجام نشد.' : 'تمدید انجام نشد.');
      if (data['state'] == 'awaiting_renewal_payment') await submitTracking(int.parse(item['id'].toString()), 'awaiting_renewal_payment');
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('تبلیغات من'), actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))]),
      floatingActionButton: FloatingActionButton.extended(onPressed: createAd, icon: const Icon(Icons.add), label: const Text('ثبت تبلیغ')),
      body: loading ? const Center(child: CircularProgressIndicator()) : error.isNotEmpty
        ? Center(child: Text(error))
        : ads.isEmpty ? const Center(child: Text('هنوز تبلیغی ثبت نکرده‌اید.'))
        : RefreshIndicator(onRefresh: load, child: ListView.builder(
            padding: const EdgeInsets.all(12), itemCount: ads.length,
            itemBuilder: (context, index) {
              final item = ads[index];
              final state = item['state']?.toString() ?? '';
              return Card(child: ListTile(
                title: Text(item['title']?.toString() ?? ''),
                subtitle: Text(item['state_label']?.toString() ?? ''),
                isThreeLine: true,
                trailing: state == 'awaiting_payment' || state == 'awaiting_renewal_payment'
                  ? IconButton(tooltip: 'ثبت شماره پیگیری', onPressed: () => submitTracking(int.parse(item['id'].toString()), state), icon: const Icon(Icons.payments_outlined, color: Color(0xFFF1C979)))
                  : state == 'published' || state == 'expired'
                    ? IconButton(tooltip: 'تمدید تبلیغ', onPressed: () => renew(item), icon: const Icon(Icons.autorenew, color: Color(0xFFF1C979)))
                    : const Icon(Icons.hourglass_top, color: Colors.orangeAccent),
                onTap: (item['published_url'] ?? '').toString().isNotEmpty ? () => launchUrl(Uri.parse(item['published_url'].toString()), mode: LaunchMode.externalApplication) : null,
              ));
            },
          )),
    ),
  );
}
).hasMatch(raw)) return fallback;
  return Color(int.parse('FF$raw', radix: 16));
}

void main() => runApp(const YadHormozApp());

class YadHormozApp extends StatelessWidget {
  const YadHormozApp({super.key});

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFC9953F);
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      builder: (context, child) => AppShell(child: child ?? const SizedBox.shrink()),
      debugShowCheckedModeBanner: false,
      title: 'یاد هرمز',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF080807),
        colorScheme: ColorScheme.fromSeed(
          seedColor: gold,
          brightness: Brightness.dark,
          surface: const Color(0xFF11110F),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF090908),
          foregroundColor: Color(0xFFF1C979),
          centerTitle: true,
        ),
      ),
      home: HomePage(key: homePageKey),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.child});
  final Widget child;
  @override
  State<AppShell> createState() => _AppShellState();
}
class _AppShellState extends State<AppShell> {
  int selectedIndex = 0;
  Future<void> selectDestination(int index) async {
    setState(() => selectedIndex = index);
    final navigator = appNavigatorKey.currentState;
    final home = homePageKey.currentState;
    switch (index) {
      case 0:
        navigator?.popUntil((route) => route.isFirst);
        await home?.loadHome();
        break;
      case 1:
        await home?.showSearchDialog();
        if (mounted) setState(() => selectedIndex = 0);
        break;
      case 2:
        await navigator?.push(MaterialPageRoute(builder: (_) => ArchivePage(section: 'memorials', title: 'یادبودها')));
        break;
      case 3:
        await navigator?.push(MaterialPageRoute(builder: (_) => ArchivePage(section: 'announcements', title: 'اعلامیه‌ها')));
        break;
      case 4:
        await home?.showAccountDialog();
        if (mounted) setState(() => selectedIndex = 0);
        break;
    }
  }
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Column(children: [
      Expanded(child: widget.child),
      SafeArea(top: false, child: NavigationBar(
        height: 66,
        backgroundColor: const Color(0xFF1A1F2B),
        indicatorColor: const Color(0xFF3A2A16),
        selectedIndex: selectedIndex,
        onDestinationSelected: selectDestination,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'خانه'),
          NavigationDestination(icon: Icon(Icons.search), selectedIcon: Icon(Icons.search), label: 'جستجو'),
          NavigationDestination(icon: Icon(Icons.local_florist_outlined), selectedIcon: Icon(Icons.local_florist), label: 'یادبودها'),
          NavigationDestination(icon: Icon(Icons.campaign_outlined), selectedIcon: Icon(Icons.campaign), label: 'اعلامیه‌ها'),
          NavigationDestination(icon: Icon(Icons.account_circle_outlined), selectedIcon: Icon(Icons.account_circle), label: 'حساب'),
        ],
      )),
    ]),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const siteUrl = 'https://yadhormoz.ir';
  static const gold = Color(0xFFC9953F);
  static const secureStorage = FlutterSecureStorage();
  bool loading = true;
  String error = '';
  Map<String, dynamic> home = {};
  bool searching = false;
  String? authToken;
  Map<String, dynamic>? account;
  bool authBusy = false;
  int selectedBottomIndex = 0;
  final AudioPlayer musicPlayer = AudioPlayer();
  bool musicPlaying = false;
  String? loadedMusicUrl;
  String searchError = '';
  List<Map<String, dynamic>> searchMemorials = [];
  List<Map<String, dynamic>> searchPeople = [];

  @override
  void initState() {
    super.initState();
    loadHome();
    restoreSession();
  }


  Future<void> restoreSession() async {
    try {
      final saved = await secureStorage.read(key: 'yhm_mobile_token');
      if (saved == null || saved.isEmpty) return;
      final response = await http.get(
        Uri.parse('$siteUrl/wp-json/yadhormoz-mobile/v1/auth/me'),
        headers: {'Authorization': 'Bearer $saved'},
      ).timeout(const Duration(seconds: 15));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode == 200 && data is Map && data['ok'] == true && data['user'] is Map) {
        if (mounted) setState(() { authToken = saved; account = Map<String, dynamic>.from(data['user']); });
      } else {
        await secureStorage.delete(key: 'yhm_mobile_token');
      }
    } catch (_) {
      // Keep the encrypted token if the server is temporarily unreachable.
    }
  }

  Future<void> authenticate({required bool register, required String login,
    required String password, String name = '', String phone = ''}) async {
    setState(() { authBusy = true; });
    try {
      final uri = Uri.parse('$siteUrl/wp-json/yadhormoz-mobile/v1/auth/${register ? 'register' : 'login'}');
      final payload = register
          ? <String, dynamic>{'display_name': name, 'phone': phone, 'username': login, 'password': password}
          : <String, dynamic>{'login': login, 'password': password};
      final response = await http.post(uri,
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode(payload)).timeout(const Duration(seconds: 25));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode < 200 || response.statusCode >= 300 || data is! Map || data['ok'] != true) {
        final message = data is Map && data['message'] != null
            ? data['message'].toString() : 'ورود یا ثبت‌نام انجام نشد.';
        throw Exception(message);
      }
      if (!mounted) return;
      setState(() {
        authToken = data['token']?.toString();
        account = data['user'] is Map ? Map<String, dynamic>.from(data['user']) : null;
      });
      if (authToken != null) await secureStorage.write(key: 'yhm_mobile_token', value: authToken);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() { authBusy = false; });
    }
  }

  Future<void> logout() async {
    final token = authToken;
    if (token != null) {
      try {
        await http.post(Uri.parse('$siteUrl/wp-json/yadhormoz-mobile/v1/auth/logout'),
          headers: {'Authorization': 'Bearer $token'});
      } catch (_) {}
    }
    await secureStorage.delete(key: 'yhm_mobile_token');
    if (mounted) setState(() { authToken = null; account = null; });
  }

  Future<void> showAccountDialog() async {
    if (account != null) {
      await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF191713),
        title: const Text('حساب کاربری'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(account?['name']?.toString() ?? ''),
          const SizedBox(height: 6),
          Text(account?['email']?.toString() ?? ''),
          const SizedBox(height: 6),
          Text(account?['phone']?.toString() ?? ''),
        ]),
        actions: [
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberProfilePage(token: authToken ?? '', initial: Map<String, dynamic>.from(account ?? {}), onSaved: (user) { if (mounted) setState(() => account = user); }, onPasswordChanged: () async { await secureStorage.delete(key: 'yhm_mobile_token'); if (mounted) setState(() { authToken = null; account = null; }); }))); }, child: const Text('ویرایش اطلاعات حساب')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreateMemorialPage(token: authToken ?? ''))); }, child: const Text('ایجاد صفحه یادبود')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberMemorialsPage(token: authToken ?? ''))); }, child: const Text('صفحات ایجادشده')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupportTicketsPage(token: authToken ?? ''))); }, child: const Text('تیکت‌های پشتیبانی')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberAdsPage(token: authToken ?? ''))); }, child: const Text('تبلیغات من')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberPeoplePage(token: authToken ?? ''))); }, child: const Text('معرفی‌های چهره من')),
          TextButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberAnnouncementsPage(token: authToken ?? ''))); }, child: const Text('اعلامیه‌های من')),
          TextButton(onPressed: () { Navigator.pop(ctx); logout(); }, child: const Text('خروج از حساب')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('بستن')),
        ],
      ));
      return;
    }
    bool register = false;
    final login = TextEditingController();
    final password = TextEditingController();
    final name = TextEditingController();
    final phone = TextEditingController();
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        backgroundColor: const Color(0xFF191713),
        title: Text(register ? 'ایجاد حساب کاربری' : 'ورود به حساب'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (register) _searchField(name, 'نام و نام خانوادگی'),
          if (register) _searchField(phone, 'شماره موبایل (مثلاً 09123456789)'),
          _searchField(login, register ? 'نام کاربری دلخواه' : 'نام کاربری یا شماره موبایل'),
          Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'رمز عبور', filled: true, fillColor: Color(0xFF0D0C0A), border: OutlineInputBorder()))),
          if (register) const Text('رمز عبور باید حداقل ۸ نویسه باشد.', style: TextStyle(color: Colors.white60)),
        ])),
        actions: [
          TextButton(onPressed: () => refresh(() => register = !register),
            child: Text(register ? 'قبلاً حساب دارم' : 'ثبت‌نام')),
          FilledButton(
            onPressed: authBusy ? null : () => authenticate(
              register: register, login: login.text, password: password.text,
              name: name.text, phone: phone.text),
            child: authBusy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(register ? 'ثبت‌نام' : 'ورود')),
        ],
      ),
    ));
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
          error = 'اطلاعات سایت دریافت نشد. اتصال API وردپرس هنوز فعال نیست.';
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

  Map<String, dynamic> mapValue(String key) {
    final value = home[key];
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  bool enabled(String key) => mapValue('settings')[key] != false;

  String heading(String key, String fallback) =>
      mapValue('headings')[key]?.toString() ?? fallback;

  Future<void> openUrl(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.hasScheme) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> search(String first, String last, String father, String mother) async {
    final params = <String, String>{
      if (first.trim().isNotEmpty) 'first': first.trim(),
      if (last.trim().isNotEmpty) 'last': last.trim(),
      if (father.trim().isNotEmpty) 'father': father.trim(),
      if (mother.trim().isNotEmpty) 'mother': mother.trim(),
    };
    if (params.isEmpty) {
      setState(() => searchError = 'حداقل یکی از مشخصات را وارد کنید.');
      return;
    }
    setState(() {
      searching = true;
      searchError = '';
      searchMemorials = [];
      searchPeople = [];
    });
    try {
      final uri = Uri.parse('$siteUrl/wp-json/yadhormoz-mobile/v1/search')
          .replace(queryParameters: params);
      final response = await http.get(uri).timeout(const Duration(seconds: 25));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
        throw Exception('Search failed');
      }
      if (!mounted) return;
      setState(() {
        searchMemorials = _toItems(data['memorials']);
        searchPeople = _toItems(data['people']);
      });
    } catch (_) {
      if (mounted) setState(() => searchError = 'جستجو انجام نشد؛ دوباره تلاش کنید.');
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  List<Map<String, dynamic>> _toItems(dynamic value) {
    if (value is! List) return [];
    return value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> showSearchDialog() async {
    final first = TextEditingController();
    final last = TextEditingController();
    final father = TextEditingController();
    final mother = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191713),
        title: const Text('جستجوی متوفیان', textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _searchField(first, 'نام متوفی'),
              _searchField(last, 'نام خانوادگی'),
              _searchField(father, 'نام پدر'),
              _searchField(mother, 'نام مادر'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              search(first.text, last.text, father.text, mother.text);
            },
            child: const Text('جستجو'),
          ),
        ],
      ),
    );
  }

  Widget _searchField(TextEditingController controller, String label) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: label,
            filled: true,
            fillColor: const Color(0xFF0D0C0A),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      );

  Future<void> openItem(Map<String, dynamic> item) async {
    if ((item['post_type'] == 'vcm_memorial' || item['post_type'] == 'vcmmp_person') && item['id'] != null) {
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => MemorialDetailPage(id: int.tryParse(item['id'].toString()) ?? 0, token: authToken),
      ));
      return;
    }
    if ((item['post_type'] == 'post' || item['post_type'] == 'page') && item['id'] != null) {
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ContentDetailPage(id: int.tryParse(item['id'].toString()) ?? 0),
      ));
      return;
    }
    await openUrl(item['url']?.toString() ?? '');
  }

  Future<void> openArchive(String sectionKey, String title) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ArchivePage(section: sectionKey, title: title)));
  }

  Widget section(String title, String key) {
    final settingKey = key == 'advertisements' ? 'show_advertisements' : 'show_$key';
    if (!enabled(settingKey)) return const SizedBox.shrink();
    final data = items(key);
    final intro = mapValue('section_texts')[key]?.toString() ?? '';
    if (data.isEmpty) {
      if (key == 'people') {
        return Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(color: Color(0xFFF1C979), fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(intro.isNotEmpty ? intro : 'هنوز چهره‌ای در آرشیو منتشر نشده است. شما هم می‌توانید یک چهره ماندگار را معرفی کنید.', style: const TextStyle(color: Colors.white70, height: 1.7)),
          ]),
        );
      }
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 4, height: 25, decoration: BoxDecoration(color: gold, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 9),
          Expanded(child: Text(title, style: const TextStyle(color: Color(0xFFF1C979), fontSize: 19, fontWeight: FontWeight.bold))),
          TextButton(onPressed: () => openArchive(key, title), child: const Text('همه موارد')),
        ]),
        if (intro.isNotEmpty) Padding(
          padding: const EdgeInsets.only(top: 5, bottom: 8),
          child: Text(intro, style: const TextStyle(color: Colors.white70, height: 1.6)),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: data.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, crossAxisSpacing: 11, mainAxisSpacing: 12, childAspectRatio: .78,
          ),
          itemBuilder: (context, index) {
            final item = data[index];
            final image = item['image']?.toString() ?? '';
            return Material(
              color: const Color(0xFF151410),
              borderRadius: BorderRadius.circular(15),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => openItem(item),
                child: Container(
                  decoration: BoxDecoration(border: Border.all(color: gold.withValues(alpha: .32)), borderRadius: BorderRadius.circular(15)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(flex: 5, child: image.isEmpty
                      ? const DecoratedBox(decoration: BoxDecoration(color: Color(0xFF211D15)), child: Center(child: Icon(Icons.local_florist_outlined, color: gold, size: 38)))
                      : Image.network(image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF211D15), child: Center(child: Icon(Icons.broken_image_outlined, color: gold, size: 34))))),
                    Expanded(flex: 3, child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(item['title']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, height: 1.4)),
                        if ((item['ceremony_label'] ?? '').toString().isNotEmpty)
                          Text(item['ceremony_label'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFF1C979), fontSize: 11)),
                        if ((item['ceremony_date'] ?? '').toString().isNotEmpty)
                          Text('تاریخ: ${item['ceremony_date']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 10)),
                        if ((item['person_badge_text'] ?? '').toString().isNotEmpty)
                          Text(item['person_badge_text'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFF1C979), fontSize: 11, fontWeight: FontWeight.bold)),
                        if ((item['person_category'] ?? '').toString().isNotEmpty)
                          Text(item['person_category'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 10)),
                        const Spacer(),
                        const Row(children: [Text('مشاهده', style: TextStyle(color: Color(0xFFF1C979), fontSize: 12)), Spacer(), Icon(Icons.arrow_back_ios_new, size: 12, color: Color(0xFFF1C979))]),
                      ]),
                    )),
                  ]),
                ),
              ),
            );
          },
        ),
      ]),
    );
  }

  Widget searchResults() {
    if (searching) {
      return const Padding(
        padding: EdgeInsets.all(18),
        child: Center(child: CircularProgressIndicator(color: gold)),
      );
    }
    if (searchError.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text(searchError, style: const TextStyle(color: Colors.orangeAccent)),
      );
    }
    if (searchMemorials.isEmpty && searchPeople.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        const Text('نتایج جستجو', style: TextStyle(color: Color(0xFFF1C979), fontSize: 19)),
        ...searchMemorials.map((item) => _resultTile(item, 'صفحه یادبود')),
        ...searchPeople.map((item) => _resultTile(item, 'چهره ماندگار')),
      ],
    );
  }

  Widget _resultTile(Map<String, dynamic> item, String kind) => Card(
    color: const Color(0xFF151410),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: gold.withValues(alpha: .28))),
    child: ListTile(
      leading: const CircleAvatar(backgroundColor: Color(0xFF2A2114), child: Icon(Icons.person_outline, color: Color(0xFFF1C979))),
      title: Text(item['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(kind),
      trailing: const Icon(Icons.chevron_left, color: gold),
      onTap: () => openItem(item),
    ),
  );

  Future<void> toggleMusic() async {
    final music = mapValue('music');
    final url = music['url']?.toString() ?? '';
    if (url.isEmpty || music['enabled'] != true) return;
    try {
      if (musicPlaying) {
        await musicPlayer.pause();
        if (mounted) setState(() => musicPlaying = false);
        return;
      }
      if (loadedMusicUrl != url) {
        await musicPlayer.stop();
        await musicPlayer.setReleaseMode(ReleaseMode.loop);
        final volume = (int.tryParse(music['volume']?.toString() ?? '25') ?? 25).clamp(0, 100);
        await musicPlayer.setVolume(volume / 100);
        await musicPlayer.play(UrlSource(url));
        loadedMusicUrl = url;
      } else {
        await musicPlayer.resume();
      }
      if (mounted) setState(() => musicPlaying = true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('پخش موسیقی انجام نشد: ${e.toString()}')));
    }
  }

  @override
  void dispose() {
    musicPlayer.dispose();
    super.dispose();
  }

  Widget _statsSection() {
    final stats = mapValue('stats');
    if (stats['enabled'] != true) return const SizedBox.shrink();
    final entries = [
      ('users', 'اعضای ثبت‌نام‌شده', Icons.people_outline),
      ('memorials', 'صفحات یادبود', Icons.favorite_border),
      ('visitors', 'بازدید امروز', Icons.visibility_outlined),
      ('online', 'افراد آنلاین', Icons.circle),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFF11110F), borderRadius: BorderRadius.circular(16), border: Border.all(color: gold.withValues(alpha: .32))),
        child: Column(children: [
          const Text('آمار یاد هرمز', style: TextStyle(color: Color(0xFFF1C979), fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.2, crossAxisSpacing: 8, mainAxisSpacing: 8,
            children: entries.map((entry) => Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: const Color(0xFF1A1915), borderRadius: BorderRadius.circular(11), border: Border.all(color: gold.withValues(alpha: .18))),
              child: Row(children: [
                Icon(entry.$3, color: const Color(0xFFF1C979), size: 21),
                const SizedBox(width: 8),
                Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((stats[entry.$1] ?? 0).toString(), style: const TextStyle(color: Color(0xFFF1C979), fontWeight: FontWeight.bold, fontSize: 17)),
                  Text(entry.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Colors.white70)),
                ])),
              ]),
            )).toList(),
          ),
        ]),
      ),
    );
  }

  Widget _homeFooter() {
    final footer = mapValue('footer');
    final social = footer['social'] is Map ? Map<String, dynamic>.from(footer['social']) : <String, dynamic>{};
    final brandVisible = footer['brand_visible'] != false;
    final contactVisible = footer['contact_visible'] != false;
    final linksVisible = footer['links_visible'] != false;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: const Color(0xFF11110F), borderRadius: BorderRadius.circular(18), border: Border.all(color: gold.withValues(alpha: .35))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (brandVisible) ...[
          const Text('❖ یاد هرمز', style: TextStyle(color: Color(0xFFF1C979), fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 7),
          Text(footer['about']?.toString() ?? 'یاد و نام عزیزانمان در دل‌ها زنده و جاودان است.', style: const TextStyle(color: Colors.white70, height: 1.7)),
        ],
        if (contactVisible) ...[
          const SizedBox(height: 16),
          const Text('موقعیت و تماس', style: TextStyle(color: Color(0xFFF1C979), fontWeight: FontWeight.bold)),
          if ((footer['address'] ?? '').toString().isNotEmpty) Text('⌖ ${footer['address']}'),
          if ((footer['phone'] ?? '').toString().isNotEmpty)
            TextButton.icon(onPressed: () => launchUrl(Uri.parse('tel:${footer['phone']}')), icon: const Icon(Icons.call, size: 17), label: Text(footer['phone'].toString()), style: TextButton.styleFrom(alignment: Alignment.centerRight, padding: EdgeInsets.zero)),
        ],
        if (linksVisible && social.values.any((v) => v.toString().trim().isNotEmpty)) ...[
          const SizedBox(height: 10),
          const Text('ما را دنبال کنید', style: TextStyle(color: Color(0xFFF1C979), fontWeight: FontWeight.bold)),
          Wrap(spacing: 8, children: social.entries.where((e) => e.value.toString().trim().isNotEmpty).map((e) => OutlinedButton(onPressed: () => openUrl(e.value.toString()), child: Text(e.key))).toList()),
        ],
        if ((footer['copyright'] ?? '').toString().isNotEmpty) ...[
          const Divider(color: Color(0xFF4A3A22), height: 24),
          Text(footer['copyright'].toString(), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 11)),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hero = mapValue('hero');
    final branding = mapValue('branding');
    final searchSection = mapValue('search');
    final heroImage = hero['image']?.toString() ?? '';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Row(mainAxisSize: MainAxisSize.min, children: [
            if ((branding['logo'] ?? '').toString().isNotEmpty)
              Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: Image.network(
                branding['logo'].toString(), width: 30, height: 30, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              )),
            Text((branding['name'] ?? 'یاد هرمز').toString()),
          ]),
          actions: [
            IconButton(
              tooltip: 'حساب کاربری',
              onPressed: showAccountDialog,
              icon: Icon(account == null ? Icons.account_circle_outlined : Icons.account_circle, color: gold),
            ),
            IconButton(
              tooltip: 'تازه‌سازی',
              onPressed: loading ? null : loadHome,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        floatingActionButton: mapValue('music')['enabled'] == true
          ? FloatingActionButton.small(
              tooltip: musicPlaying ? 'توقف موسیقی' : (mapValue('music')['label']?.toString() ?? 'پخش موسیقی'),
              onPressed: toggleMusic,
              backgroundColor: const Color(0xFF3A2A16),
              foregroundColor: const Color(0xFFF1C979),
              child: Icon(musicPlaying ? Icons.pause : Icons.music_note),
            )
          : null,
        body: SafeArea(
          child: loading
              ? const Center(child: CircularProgressIndicator(color: gold))
              : error.isNotEmpty
                  ? Center(child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.cloud_off, size: 48, color: gold),
                        const SizedBox(height: 14),
                        Text(error, textAlign: TextAlign.center),
                        const SizedBox(height: 14),
                        FilledButton(onPressed: loadHome, child: const Text('تلاش دوباره')),
                      ]),
                    ))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      children: [
                        if (enabled('show_hero'))
                          Container(
                            height: 210,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: gold.withValues(alpha: .6)),
                              image: heroImage.isNotEmpty
                                  ? DecorationImage(image: NetworkImage(heroImage), fit: BoxFit.cover,
                                      colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: .58), BlendMode.darken))
                                  : null,
                              color: const Color(0xFF191713),
                            ),
                            padding: const EdgeInsets.all(22),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              const Icon(Icons.local_florist_outlined, size: 42, color: Color(0xFFF1C979)),
                              const SizedBox(height: 10),
                              Text(hero['title']?.toString() ?? 'یادشان همیشه جاودان',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Color(0xFFF1C979), fontSize: 24, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              Text(hero['text']?.toString() ?? 'به یاد درگذشتگان عزیز؛ با احترام و مهر',
                                textAlign: TextAlign.center, style: const TextStyle(height: 1.7)),
                            ]),
                          ),
                        const SizedBox(height: 20),
                        Text(searchSection['title']?.toString() ?? 'جستجوی متوفیان',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFFF1C979), fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 5),
                        Text(searchSection['text']?.toString() ?? 'برای یافتن صفحه یادبود، مشخصات موردنظر را وارد کنید',
                          textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.6)),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: showSearchDialog,
                          icon: const Icon(Icons.search),
                          label: const Text('جستجوی متوفیان'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFF1C979),
                            side: const BorderSide(color: gold),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                        searchResults(),
                        section(heading('memorials', 'جدیدترین متوفیان ثبت شده'), 'memorials'),
                        section(heading('people', 'چهره‌های ماندگار رامهرمز'), 'people'),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PersonSuggestionPage(token: authToken))),
                          icon: const Icon(Icons.person_add_alt_1),
                          label: const Text('معرفی چهره ماندگار جدید'),
                          style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFF1C979), side: const BorderSide(color: gold)),
                        ),
                        section(heading('announcements', 'جدیدترین اعلامیه‌ها'), 'announcements'),
                        section(heading('advertisements', 'تبلیغات'), 'advertisements'),
                        section(heading('articles', 'جدیدترین مقالات'), 'articles'),
                        _statsSection(),
                        const SizedBox(height: 30),
                        _homeFooter(),
                      ],
                    ),
        ),
      ),
    );
  }
}


class ArchivePage extends StatefulWidget {
  const ArchivePage({super.key, required this.section, required this.title});
  final String section;
  final String title;
  @override
  State<ArchivePage> createState() => _ArchivePageState();
}

class _ArchivePageState extends State<ArchivePage> {
  final List<Map<String, dynamic>> items = [];
  int page = 1;
  int totalPages = 1;
  bool loading = true;
  bool loadingMore = false;
  String error = '';

  @override
  void initState() { super.initState(); load(); }

  Future<void> load({bool more = false}) async {
    if (more && (loadingMore || page >= totalPages)) return;
    if (more) setState(() => loadingMore = true); else setState(() { loading = true; error = ''; page = 1; items.clear(); });
    try {
      final nextPage = more ? page + 1 : 1;
      final uri = Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/archive')
        .replace(queryParameters: {'section': widget.section, 'page': nextPage.toString(), 'per_page': '20'});
      final response = await http.get(uri).timeout(const Duration(seconds: 25));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'دریافت فهرست ناموفق بود.' : 'دریافت فهرست ناموفق بود.');
      final results = (data['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      if (!mounted) return;
      setState(() {
        items.addAll(results);
        page = nextPage;
        totalPages = int.tryParse(data['total_pages']?.toString() ?? '1') ?? 1;
      });
    } catch (e) {
      if (mounted && !more) setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      else if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() { loading = false; loadingMore = false; });
    }
  }

  void openItem(Map<String, dynamic> item) {
    final id = int.tryParse(item['id']?.toString() ?? '') ?? 0;
    if (id <= 0) return;
    if (item['post_type'] == 'vcm_memorial' || item['post_type'] == 'vcmmp_person') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialDetailPage(id: id)));
    } else {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ContentDetailPage(id: id)));
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: loading ? const Center(child: CircularProgressIndicator()) : error.isNotEmpty
        ? Center(child: Text(error))
        : items.isEmpty ? const Center(child: Text('موردی برای نمایش وجود ندارد.'))
        : RefreshIndicator(
            onRefresh: () => load(),
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: items.length + (page < totalPages ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == items.length) {
                  return Padding(padding: const EdgeInsets.all(14), child: Center(child: loadingMore
                    ? const CircularProgressIndicator()
                    : OutlinedButton(onPressed: () => load(more: true), child: const Text('موارد بیشتر'))));
                }
                final item = items[index];
                final image = item['image']?.toString() ?? '';
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: image.isEmpty ? const CircleAvatar(child: Icon(Icons.article_outlined)) : ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(image, width: 58, height: 58, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined))),
                    title: Text(item['title']?.toString() ?? ''),
                    subtitle: Text(item['excerpt']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.chevron_left, color: Color(0xFFC9953F)),
                    onTap: () => openItem(item),
                  ),
                );
              },
            ),
          ),
    ),
  );
}

class ContentDetailPage extends StatefulWidget {
  const ContentDetailPage({super.key, required this.id});
  final int id;
  @override
  State<ContentDetailPage> createState() => _ContentDetailPageState();
}

class _ContentDetailPageState extends State<ContentDetailPage> {
  late Future<Map<String, dynamic>> request;
  @override
  void initState() { super.initState(); request = load(); }
  Future<Map<String, dynamic>> load() async {
    final response = await http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/content/${widget.id}')).timeout(const Duration(seconds: 20));
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? data['message'] ?? 'مطلب دریافت نشد.' : 'مطلب دریافت نشد.');
    }
    return Map<String, dynamic>.from(data);
  }
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('مطالب یاد هرمز')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: request,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError || !snapshot.hasData) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(snapshot.error?.toString().replaceFirst('Exception: ', '') ?? 'خطا در دریافت مطلب')));
          final data = snapshot.data!;
          final image = data['image']?.toString() ?? '';
          final categories = (data['categories'] as List? ?? []).map((e) => e.toString()).join('، ');
          return ListView(padding: const EdgeInsets.all(16), children: [
            if (image.isNotEmpty) ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 460),
                color: const Color(0xFF1A1F2B),
                padding: const EdgeInsets.all(8),
                child: Image.network(image, width: double.infinity, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox(height: 80, child: Center(child: Icon(Icons.broken_image_outlined)))),
              ),
            ),
            const SizedBox(height: 16),
            Text(data['title']?.toString() ?? '', style: const TextStyle(color: Color(0xFFF1C979), fontSize: 23, fontWeight: FontWeight.bold)),
            if (categories.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 7), child: Text(categories, style: const TextStyle(color: Colors.white60))),
            if ((data['ceremony_label'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(data['ceremony_label'].toString(), style: const TextStyle(color: Color(0xFFF1C979), fontWeight: FontWeight.bold))),
            if ((data['ceremony_date'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('تاریخ مراسم: ${data['ceremony_date']}')),
            const Divider(height: 28, color: Color(0xFF5A4526)),
            SelectableText(data['content']?.toString() ?? data['excerpt']?.toString() ?? '', style: const TextStyle(fontSize: 15, height: 1.9)),
          ]);
        },
      ),
    ),
  );
}

class MemorialAudioSection extends StatefulWidget {
  const MemorialAudioSection({super.key, required this.files});
  final List<Map<String, dynamic>> files;
  @override
  State<MemorialAudioSection> createState() => _MemorialAudioSectionState();
}
class _MemorialAudioSectionState extends State<MemorialAudioSection> {
  final AudioPlayer player = AudioPlayer();
  String? selectedUrl;
  String? selectedCategory;
  String? loadedUrl;
  bool playing = false;
  @override
  void dispose() { player.dispose(); super.dispose(); }
  Future<void> play(String url) async {
    if (url.isEmpty) return;
    try {
      if (selectedUrl == url && playing) {
        await player.pause();
        if (mounted) setState(() => playing = false);
        return;
      }
      if (loadedUrl != url) {
        await player.stop();
        await player.play(UrlSource(url));
        loadedUrl = url;
      } else {
        await player.resume();
      }
      if (mounted) setState(() { selectedUrl = url; playing = true; });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('پخش فایل صوتی انجام نشد: ${e.toString()}')),
      );
    }
  }
  @override
  Widget build(BuildContext context) {
    final quran = widget.files.where((f) => (f['category'] ?? 'quran') != 'music').toList();
    final music = widget.files.where((f) => f['category'] == 'music').toList();
    Widget section(String title, List<Map<String,dynamic>> files, String category) {
      if (files.isEmpty) return const SizedBox.shrink();
      final url = files.any((f) => f['url']?.toString() == selectedUrl && selectedCategory == category)
          ? selectedUrl! : files.first['url']?.toString() ?? '';
      final active = selectedCategory == category && playing;
      return Card(color: const Color(0xFF151410), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: const TextStyle(color: Color(0xFFF1C979), fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: url, decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
          items: files.map((f) => DropdownMenuItem<String>(value: f['url']?.toString() ?? '', child: Text(f['title']?.toString() ?? 'فایل صوتی', overflow: TextOverflow.ellipsis))).toList(),
          onChanged: (v) { if (v == null) return; setState(() { selectedUrl = v; selectedCategory = category; playing = false; }); play(v); },
        ),
        Align(alignment: Alignment.center, child: IconButton.filled(onPressed: () { setState(() { selectedUrl = url; selectedCategory = category; }); play(url); }, icon: Icon(active ? Icons.pause : Icons.play_arrow))),
      ])));
    }
    if (quran.isEmpty && music.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [section('قرآن و ادعیه', quran, 'quran'), section('موسیقی', music, 'music')]);
  }
}

class MemorialDetailPage extends StatefulWidget {
  const MemorialDetailPage({super.key, required this.id, this.token});
  final int id;
  final String? token;

  @override
  State<MemorialDetailPage> createState() => _MemorialDetailPageState();
}

class _MemorialDetailPageState extends State<MemorialDetailPage> {
  static const gold = Color(0xFFC9953F);
  late Future<Map<String, dynamic>> request;
  Map<String, dynamic>? loadedData;

  @override
  void initState() {
    super.initState();
    request = load();
  }

  Future<Map<String, dynamic>> load() async {
    final headers = widget.token == null ? <String, String>{} : {'Authorization': 'Bearer ${widget.token}'};
    final response = await http.get(
      Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/memorial/${widget.id}'),
      headers: headers,
    ).timeout(const Duration(seconds: 25));
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? (data['message'] ?? 'صفحه یادبود دریافت نشد.') : 'خطا در دریافت اطلاعات');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<void> shareToWhatsApp() async {
    final link = loadedData?['url']?.toString() ?? '';
    if (link.isEmpty) return;
    final message = 'یاد هرمز | ${loadedData?['title'] ?? ''}\n$link';
    final uri = Uri.https('wa.me', '/', {'text': message});
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
  Future<void> giveFatiha() async {
    try {
      final response = await http.post(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/memorial/${widget.id}/fatiha'));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ثبت فاتحه انجام نشد.' : 'ثبت فاتحه انجام نشد.');
      if (mounted) { setState(() { request = load(); }); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('فاتحه شما ثبت شد؛ سپاسگزاریم.'))); }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ','')))); }
  }

  Future<void> replyToNote(Map note) async {
    if (widget.token == null) return;
    final controller = TextEditingController(text: note['reply']?.toString() ?? '');
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('پاسخ به دل‌نوشته'),
      content: TextField(controller: controller, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'متن پاسخ')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبت پاسخ')),
      ],
    ));
    if (accepted != true || controller.text.trim().isEmpty) return;
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/notes/${note['id']}/reply'),
        headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json'},
        body: jsonEncode({'reply': controller.text.trim()}),
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ثبت پاسخ ناموفق بود.' : 'ثبت پاسخ ناموفق بود.');
      if (mounted) setState(() => request = load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> deleteNote(Map note) async {
    if (widget.token == null) return;
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('حذف دل‌نوشته'),
      content: const Text('این دل‌نوشته از صفحه حذف شود؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
      ],
    ));
    if (confirm != true) return;
    try {
      final response = await http.delete(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/notes/${note['id']}'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'حذف ناموفق بود.' : 'حذف ناموفق بود.');
      if (mounted) setState(() => request = load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> writeNote() async {
    final name = TextEditingController();
    final relation = TextEditingController();
    final body = TextEditingController();
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('ثبت دل‌نوشته'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'نام شما')),
        TextField(controller: relation, decoration: const InputDecoration(labelText: 'نسبت با متوفی (اختیاری)')),
        TextField(controller: body, minLines: 4, maxLines: 7, maxLength: 3000, decoration: const InputDecoration(labelText: 'متن دل‌نوشته')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('انصراف')), FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('ارسال'))],
    ));
    if (accepted != true || name.text.trim().isEmpty || body.text.trim().isEmpty) return;
    try {
      final response = await http.post(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/memorial/${widget.id}/notes'),
        headers: {'Content-Type':'application/json; charset=utf-8'},
        body: jsonEncode({'name':name.text.trim(),'relation':relation.text.trim(),'body':body.text.trim()}));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ثبت دل‌نوشته انجام نشد.' : 'ثبت دل‌نوشته انجام نشد.');
      if (mounted) { setState(() { request = load(); }); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('دل‌نوشته شما ثبت شد.'))); }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ','')))); }
  }

  Widget photo(String? url, String label) {
    if (url == null || url.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Color(0xFFF1C979), fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      ClipRRect(borderRadius: BorderRadius.circular(14), child: Container(
        width: double.infinity, constraints: const BoxConstraints(maxHeight: 420),
        color: const Color(0xFF11110F), padding: const EdgeInsets.all(8),
        child: Image.network(url, width: double.infinity, fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const SizedBox(height: 80, child: Center(child: Icon(Icons.broken_image_outlined)))),
      )),
      const SizedBox(height: 16),
    ]);
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('صفحه یادبود'), actions: [IconButton(tooltip: 'اشتراک‌گذاری در واتساپ', onPressed: shareToWhatsApp, icon: const Icon(Icons.share_outlined))]),
      body: FutureBuilder<Map<String, dynamic>>(
        future: request,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator(color: gold));
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(
              snapshot.error?.toString().replaceFirst('Exception: ', '') ?? 'خطا در دریافت اطلاعات', textAlign: TextAlign.center,
            )));
          }
          final data = snapshot.data!;
          loadedData = data;
          final fields = data['fields'] is Map ? Map<String, dynamic>.from(data['fields']) : <String, dynamic>{};
          final fieldLabels = data['field_labels'] is Map ? Map<String, dynamic>.from(data['field_labels']) : <String, dynamic>{};
          final notes = data['notes'] is List ? (data['notes'] as List).whereType<Map>().toList() : <Map>[];
          final familyRelations = data['family_relations'] is List ? (data['family_relations'] as List).whereType<Map>().toList() : <Map>[];
          final audioFiles = data['audio'] is List ? (data['audio'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
          final lat = double.tryParse(data['burial_lat']?.toString() ?? '');
          final lng = double.tryParse(data['burial_lng']?.toString() ?? '');
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(data['title']?.toString() ?? '', textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFFF1C979), fontSize: 23, fontWeight: FontWeight.bold)),
            const SizedBox(height: 18),
            photo(data['portrait']?.toString(), 'تصویر متوفی'),
            photo(data['gravestone']?.toString(), 'تصویر سنگ مزار'),
            if (audioFiles.isNotEmpty) MemorialAudioSection(files: audioFiles),
            if (fields.isNotEmpty) Card(color: const Color(0xFF151410), child: Padding(
              padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('مشخصات', style: TextStyle(color: Color(0xFFF1C979), fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...fields.entries.where((e) => e.value.toString().trim().isNotEmpty).map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5), child: Text('${fieldLabels[e.key] ?? e.key}: ${e.value}'),
                )),
              ]),
            )),
            if ((data['bio']?.toString().trim().isNotEmpty == true) || (data['content']?.toString().trim().isNotEmpty == true))
              Card(color: const Color(0xFF151410), child: Padding(
                padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(data['bio']?.toString().trim().isNotEmpty == true ? 'زندگی‌نامه' : 'درباره این چهره',
                    style: const TextStyle(color: Color(0xFFF1C979), fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(data['bio']?.toString().trim().isNotEmpty == true ? data['bio'].toString() : data['content'].toString()),
                ]),
              )),
            if (lat != null && lng != null) OutlinedButton.icon(
              onPressed: () => launchUrl(Uri.parse('https://balad.ir/location?latitude=$lat&longitude=$lng&zoom=16'), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.map_outlined), label: const Text('نمایش موقعیت مزار در بلد'),
            ),
            Card(color: const Color(0xFF151410), child: Padding(
              padding: const EdgeInsets.all(16), child: Text('تعداد فاتحه‌های ثبت‌شده: ${data['fatiha_count'] ?? 0}',
                style: const TextStyle(color: Color(0xFFF1C979))),
            )),
            FilledButton.icon(onPressed: giveFatiha, icon: const Icon(Icons.volunteer_activism), label: const Text('قرائت فاتحه')),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: writeNote, icon: const Icon(Icons.edit_note), label: const Text('ثبت دل‌نوشته')),
            if (notes.isNotEmpty) ...[
              const Padding(padding: EdgeInsets.only(top: 18, bottom: 8), child: Text('دل‌نوشته‌ها', style: TextStyle(color: Color(0xFFF1C979), fontSize: 19, fontWeight: FontWeight.bold))),
              ...notes.map((n) => Card(color: const Color(0xFF151410), child: Padding(
                padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(n['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                  if ((n['relation'] ?? '').toString().isNotEmpty) Text('نسبت: ${n['relation']}'),
                  const SizedBox(height: 6), Text(n['body']?.toString() ?? ''),
                  if ((n['reply'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('پاسخ صاحب صفحه: ${n['reply']}')),
                  if (data['is_owner'] == true) Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(children: [
                      TextButton.icon(onPressed: () => replyToNote(n), icon: const Icon(Icons.reply, size: 17), label: const Text('پاسخ')),
                      TextButton.icon(onPressed: () => deleteNote(n), icon: const Icon(Icons.delete_outline, size: 17), label: const Text('حذف')),
                    ]),
                  ),
                ]),
              ))),
            ],
            if (familyRelations.isNotEmpty) ...[
              const Padding(padding: EdgeInsets.only(top: 18, bottom: 8), child: Text('نسبت‌های خانوادگی', style: TextStyle(color: Color(0xFFF1C979), fontSize: 19, fontWeight: FontWeight.bold))),
              ...familyRelations.map((relation) {
                final relatedId = int.tryParse(relation['id']?.toString() ?? '') ?? 0;
                final image = relation['image']?.toString() ?? '';
                return Card(
                  color: const Color(0xFF151410),
                  child: ListTile(
                    leading: image.isEmpty ? const CircleAvatar(child: Icon(Icons.person_outline)) : ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(image, width: 44, height: 44, fit: BoxFit.cover)),
                    title: Text(relation['title']?.toString() ?? ''),
                    subtitle: Text(relation['relationship']?.toString() ?? ''),
                    trailing: const Icon(Icons.chevron_left, color: Color(0xFFC9953F)),
                    onTap: relatedId > 0 ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialDetailPage(id: relatedId, token: widget.token))) : null,
                  ),
                );
              }),
            ],
          ]);
        },
      ),
    ),
  );
}


class PersonSuggestionPage extends StatefulWidget {
  const PersonSuggestionPage({super.key, this.token});
  final String? token;
  @override
  State<PersonSuggestionPage> createState() => _PersonSuggestionPageState();
}

class _PersonSuggestionPageState extends State<PersonSuggestionPage> {
  final name = TextEditingController();
  final prefix = TextEditingController();
  final source = TextEditingController();
  final submitter = TextEditingController();
  final contact = TextEditingController();
  final Map<String, TextEditingController> fields = {};
  late Future<Map<String, dynamic>> schemaRequest;
  int? category;
  bool permission = true;
  bool sending = false;
  XFile? portraitImage;
  XFile? gravestoneImage;

  @override
  void initState() { super.initState(); schemaRequest = loadSchema(); }

  Future<Map<String, dynamic>> loadSchema() async {
    final response = await http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/people/form')).timeout(const Duration(seconds: 20));
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? data['message'] ?? 'فرم معرفی دریافت نشد.' : 'فرم معرفی دریافت نشد.');
    }
    final result = Map<String, dynamic>.from(data);
    for (final raw in (data['fields'] as List? ?? []).whereType<Map>()) {
      final key = raw['key']?.toString() ?? '';
      if (key.isNotEmpty) fields[key] = TextEditingController();
    }
    return result;
  }

  Future<void> submit() async {
    if (name.text.trim().isEmpty || category == null || !permission || (widget.token == null && submitter.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نام، دسته‌بندی، نام معرفی‌کننده و تأیید صحت اطلاعات الزامی است.')));
      return;
    }
    setState(() => sending = true);
    try {
      final request = http.MultipartRequest('POST', Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/people'));
      if (widget.token != null && widget.token!.isNotEmpty) request.headers['Authorization'] = 'Bearer ${widget.token}';
      request.fields.addAll({
        'person_name': name.text.trim(),
        'person_category': category.toString(),
        'title_prefix': prefix.text,
        'custom_fields': jsonEncode(fields.map((key, controller) => MapEntry(key, controller.text.trim()))),
        'person_source': source.text.trim(),
        'submitter_name': submitter.text.trim(),
        'submitter_contact': contact.text.trim(),
        'person_permission': permission ? '1' : '0',
        'website': '',
      });
      if (portraitImage != null) request.files.add(await http.MultipartFile.fromPath('portrait', portraitImage!.path));
      if (gravestoneImage != null) request.files.add(await http.MultipartFile.fromPath('gravestone', gravestoneImage!.path));
      final streamed = await request.send().timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? data['message'] ?? 'ثبت معرفی انجام نشد.' : 'ثبت معرفی انجام نشد.');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'معرفی ثبت شد.')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  void dispose() {
    name.dispose(); prefix.dispose(); source.dispose(); submitter.dispose(); contact.dispose();
    for (final controller in fields.values) { controller.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('معرفی چهره ماندگار')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: schemaRequest,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError || !snapshot.hasData) return Center(child: Text(snapshot.error?.toString() ?? 'فرم در دسترس نیست.'));
          final schema = snapshot.data!;
          final categories = (schema['categories'] as List? ?? []).whereType<Map>().toList();
          final titles = (schema['memorial_titles'] as List? ?? []).map((e) => e.toString()).toList();
          final configured = (schema['fields'] as List? ?? []).whereType<Map>().toList();
          return ListView(padding: const EdgeInsets.all(16), children: [
            const Text('اطلاعات چهره', style: TextStyle(color: Color(0xFFF1C979), fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'نام و نام خانوادگی *', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            if (titles.isNotEmpty) DropdownButtonFormField<String>(
              value: prefix.text.isEmpty ? '' : prefix.text,
              decoration: const InputDecoration(labelText: 'عنوان', border: OutlineInputBorder()),
              items: [const DropdownMenuItem(value: '', child: Text('بدون عنوان')), ...titles.map((v) => DropdownMenuItem(value: v, child: Text(v)))],
              onChanged: (v) => prefix.text = v ?? '',
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              value: category,
              decoration: const InputDecoration(labelText: 'دسته‌بندی چهره *', border: OutlineInputBorder()),
              items: categories.map((item) => DropdownMenuItem(value: int.tryParse(item['id'].toString()), child: Text(item['name'].toString()))).toList(),
              onChanged: (value) => setState(() => category = value),
            ),
            const SizedBox(height: 12),
            ...configured.map((field) {
              final key = field['key'].toString();
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: fields[key],
                  maxLines: field['type'] == 'textarea' ? 4 : 1,
                  keyboardType: field['type'] == 'number' ? TextInputType.number : TextInputType.text,
                  decoration: InputDecoration(labelText: '${field['label']}${field['required'] == true ? ' *' : ''}', border: const OutlineInputBorder()),
                ),
              );
            }),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: sending ? null : () async {
                final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
                if (picked != null) setState(() => portraitImage = picked);
              },
              icon: const Icon(Icons.person_outline),
              label: Text(portraitImage == null ? 'انتخاب تصویر چهره (اختیاری)' : portraitImage!.name),
            ),
            OutlinedButton.icon(
              onPressed: sending ? null : () async {
                final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
                if (picked != null) setState(() => gravestoneImage = picked);
              },
              icon: const Icon(Icons.image_outlined),
              label: Text(gravestoneImage == null ? 'انتخاب تصویر سنگ مزار (اختیاری)' : gravestoneImage!.name),
            ),
            const SizedBox(height: 6),
            TextField(controller: source, decoration: const InputDecoration(labelText: 'منبع یا مستندات اطلاعات (اختیاری)', border: OutlineInputBorder())),
            if (widget.token == null) ...[
              const SizedBox(height: 10),
              TextField(controller: submitter, decoration: const InputDecoration(labelText: 'نام معرفی‌کننده *', border: OutlineInputBorder())),
            ],
            const SizedBox(height: 10),
            TextField(controller: contact, decoration: const InputDecoration(labelText: 'راه ارتباطی (اختیاری)', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            CheckboxListTile(
              value: permission,
              onChanged: (value) => setState(() => permission = value ?? false),
              contentPadding: EdgeInsets.zero,
              title: const Text('تأیید می‌کنم اطلاعات واردشده صحیح است و اجازه انتشار آن را دارم.'),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: sending ? null : submit,
              icon: sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
              label: const Text('ارسال برای بررسی مدیریت'),
            ),
            const SizedBox(height: 8),
            const Text('معرفی پس از بررسی و تأیید مدیریت در بخش چهره‌های ماندگار نمایش داده می‌شود.', style: TextStyle(color: Colors.white60, height: 1.6)),
          ]);
        },
      ),
    ),
  );
}

class MemberMemorialsPage extends StatefulWidget {
  const MemberMemorialsPage({super.key, required this.token});
  final String token;
  @override
  State<MemberMemorialsPage> createState() => _MemberMemorialsPageState();
}

class _MemberMemorialsPageState extends State<MemberMemorialsPage> {
  late Future<List<Map<String, dynamic>>> request;
  @override
  void initState() { super.initState(); request = load(); }
  Future<List<Map<String, dynamic>>> load() async {
    final response = await http.get(
      Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials'),
      headers: {'Authorization': 'Bearer ${widget.token}'},
    ).timeout(const Duration(seconds: 20));
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? (data['message'] ?? 'دریافت صفحات انجام نشد.') : 'خطا در دریافت اطلاعات');
    }
    return data['items'] is List ? (data['items'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
  }
  Future<void> deleteMemorial(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف صفحه یادبود'),
        content: Text('صفحه «${item['title'] ?? ''}» و اطلاعات وابسته آن حذف شود؟ این کار برگشت‌پذیر نیست.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف دائمی')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final response = await http.delete(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/${item['id']}'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? data['message'] ?? 'حذف صفحه انجام نشد.' : 'حذف صفحه انجام نشد.');
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'صفحه حذف شد.')));
      if (mounted) setState(() { request = load(); });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> openTransfer(Map<String, dynamic> item) async {
    try {
      if (item['payment_method'] == 'online') {
        final checkout = await http.post(
          Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/${item['id']}/checkout'),
          headers: {'Authorization': 'Bearer ${widget.token}'},
        );
        final checkoutData = jsonDecode(utf8.decode(checkout.bodyBytes));
        if (checkout.statusCode >= 300 || checkoutData is! Map || checkoutData['ok'] != true || (checkoutData['checkout_url'] ?? '').toString().isEmpty) {
          throw Exception(checkoutData is Map ? checkoutData['message'] ?? 'لینک پرداخت دریافت نشد.' : 'لینک پرداخت دریافت نشد.');
        }
        await launchUrl(Uri.parse(checkoutData['checkout_url'].toString()), mode: LaunchMode.externalApplication);
        return;
      }
      final response = await http.get(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorial-form'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? data['message'] ?? 'اطلاعات پرداخت دریافت نشد.' : 'اطلاعات پرداخت دریافت نشد.');
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialTransferPage(
        token: widget.token,
        memorialId: int.parse(item['id'].toString()),
        amount: item['fee_amount']?.toString() ?? '0',
        card: data['payment_card']?.toString() ?? '',
        owner: data['payment_owner']?.toString() ?? '',
      )));
      if (mounted) setState(() { request = load(); });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('صفحات یادبود من'), actions: [IconButton(tooltip: 'ثبت صفحه یادبود', icon: const Icon(Icons.add_circle_outline), onPressed: () async { await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreateMemorialPage(token: widget.token))); if (mounted) setState(() { request = load(); }); })]),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: request,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text(snapshot.error.toString().replaceFirst('Exception: ', '')));
          final items = snapshot.data ?? [];
          if (items.isEmpty) return const Center(child: Text('هنوز صفحه یادبودی ثبت نکرده‌اید.'));
          return ListView.builder(
            padding: const EdgeInsets.all(14), itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final payment = item['payment_status']?.toString() ?? '';
              final status = item['status'] == 'publish' ? 'منتشرشده' : (payment == 'unpaid' ? 'در انتظار پرداخت' : (payment == 'review' ? 'در انتظار تأیید پرداخت' : (item['status'] == 'pending' ? 'در انتظار بررسی' : 'پیش‌نویس')));
              return Card(color: const Color(0xFF151410), child: ListTile(
                leading: const Icon(Icons.favorite_outline, color: Color(0xFFC9953F)),
                title: Text(item['title']?.toString() ?? ''),
                subtitle: Text(status),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (payment == 'review')
                    const Icon(Icons.hourglass_top, color: Colors.orangeAccent)
                  else if (payment == 'unpaid' || payment == 'rejected')
                    IconButton(
                      tooltip: 'ثبت یا ارسال مجدد اطلاعات پرداخت',
                      icon: const Icon(Icons.payments_outlined, color: Color(0xFFF1C979)),
                      onPressed: () => openTransfer(item),
                    )
                  else
                    IconButton(
                      tooltip: 'ویرایش صفحه',
                      icon: const Icon(Icons.edit_outlined, color: Color(0xFFC9953F)),
                      onPressed: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => CreateMemorialPage(token: widget.token, memorialId: int.tryParse(item['id'].toString())),
                        ));
                        if (mounted) setState(() { request = load(); });
                      },
                    ),
                  IconButton(
                    tooltip: 'حذف صفحه',
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    onPressed: () => deleteMemorial(item),
                  ),
                ]),
                onTap: item['status'] == 'publish' ? () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => MemorialDetailPage(id: int.tryParse(item['id'].toString()) ?? 0, token: widget.token),
                )) : null,
              ));
            },
          );
        },
      ),
    ),
  );
}

class MapPickerPage extends StatefulWidget {
  const MapPickerPage({super.key, required this.baladKey, this.initialLatitude, this.initialLongitude});
  final String baladKey;
  final double? initialLatitude;
  final double? initialLongitude;
  @override
  State<MapPickerPage> createState() => _MapPickerPageState();
}
class _MapPickerPageState extends State<MapPickerPage> {
  late LatLng selected;
  MapLibreMapController? controller;
  Circle? marker;
  static const LatLng defaultCenter = LatLng(31.2800, 49.6035);
  @override
  void initState() {
    super.initState();
    selected = widget.initialLatitude != null && widget.initialLongitude != null
        ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
        : defaultCenter;
  }
  Future<void> updateMarker(LatLng point) async {
    final map = controller;
    if (map == null) return;
    final options = CircleOptions(
      geometry: point, circleRadius: 9, circleColor: '#B58A45',
      circleStrokeColor: '#FFFFFF', circleStrokeWidth: 3,
    );
    try {
      if (marker == null) {
        marker = await map.addCircle(options);
      } else {
        await map.updateCircle(marker!, options);
      }
    } catch (_) {}
  }
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('انتخاب موقعیت مزار با نقشه بلد')),
      body: widget.baladKey.trim().isEmpty
          ? const Center(child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('کلید عمومی نقشه بلد در تنظیمات افزونه یادبود وارد نشده است. ابتدا کلید بلد را در سایت ذخیره کنید.', textAlign: TextAlign.center),
            ))
          : Stack(children: [
              MapLibreMap(
                styleString: 'https://tile-vector.services.balad.ir/styles/vector.json?api_key=${Uri.encodeQueryComponent(widget.baladKey.trim())}',
                initialCameraPosition: CameraPosition(target: selected, zoom: widget.initialLatitude != null ? 18 : 12),
                minMaxZoomPreference: const MinMaxZoomPreference(3, 20),
                rotateGesturesEnabled: false,
                onMapCreated: (mapController) => controller = mapController,
                onStyleLoadedCallback: () => updateMarker(selected),
                onMapClick: (point, coordinates) {
                  setState(() => selected = coordinates);
                  updateMarker(coordinates);
                },
              ),
              Positioned(
                top: 12, right: 12, left: 12,
                child: Card(
                  color: const Color(0xEE1A1F2B),
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Text('نقشه بلد را جابه‌جا کنید و برای انتخاب محل دقیق مزار، روی نقطه موردنظر بزنید.', style: TextStyle(height: 1.6)),
                  ),
                ),
              ),
              Positioned(
                left: 12, right: 12, bottom: 18,
                child: SafeArea(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(context, selected),
                    icon: const Icon(Icons.check),
                    label: const Text('تأیید موقعیت مزار'),
                  ),
                ),
              ),
            ]),
    ),
  );
}

class CreateMemorialPage extends StatefulWidget {
  const CreateMemorialPage({super.key, required this.token, this.memorialId});
  final String token;
  final int? memorialId;
  @override
  State<CreateMemorialPage> createState() => _CreateMemorialPageState();
}
class _CreateMemorialPageState extends State<CreateMemorialPage> {
  final name = TextEditingController();
  final prefix = TextEditingController();
  LatLng? selectedLocation;
  final Map<String, TextEditingController> fields = {};
  XFile? portraitImage;
  XFile? gravestoneImage;
  String imagePackage = 'free';
  String paymentMethod = 'card';
  late Future<Map<String, dynamic>> schemaRequest;
  bool saving = false;
  @override
  void initState() { super.initState(); schemaRequest = loadSchema(); }
  Future<Map<String, dynamic>> loadSchema() async {
    final r = await http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorial-form'), headers: {'Authorization': 'Bearer ${widget.token}'});
    final d = jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode != 200 || d is! Map || d['ok'] != true) throw Exception(d is Map ? d['message'] : 'فرم دریافت نشد');
    final schema = Map<String, dynamic>.from(d);
    if (schema['card_payment_enabled'] != true && schema['online_payment_enabled'] == true) paymentMethod = 'online';
    if (widget.memorialId != null) {
      final detailResponse = await http.get(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/${widget.memorialId}'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final detail = jsonDecode(utf8.decode(detailResponse.bodyBytes));
      if (detailResponse.statusCode != 200 || detail is! Map || detail['ok'] != true) {
        throw Exception(detail is Map ? detail['message'] ?? 'اطلاعات صفحه دریافت نشد.' : 'اطلاعات صفحه دریافت نشد.');
      }
      name.text = detail['title']?.toString() ?? '';
      prefix.text = detail['title_prefix']?.toString() ?? '';
      imagePackage = detail['image_package']?.toString() == 'paid' ? 'paid' : 'free';
      final savedLat = double.tryParse(detail['burial_lat']?.toString() ?? '');
      final savedLng = double.tryParse(detail['burial_lng']?.toString() ?? '');
      if (savedLat != null && savedLng != null) selectedLocation = LatLng(savedLat, savedLng);
      if (detail['fields'] is Map) {
        (detail['fields'] as Map).forEach((key, value) {
          fields[key.toString()] = TextEditingController(text: value?.toString() ?? '');
        });
      }
      schema['existing'] = detail;
    }
    return schema;
  }
  Future<void> uploadImages(int memorialId) async {
    if (portraitImage == null && gravestoneImage == null) return;
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/$memorialId/images'),
    );
    request.headers['Authorization'] = 'Bearer ${widget.token}';
    if (portraitImage != null) {
      request.files.add(await http.MultipartFile.fromPath('portrait', portraitImage!.path));
    }
    if (gravestoneImage != null) {
      request.files.add(await http.MultipartFile.fromPath('gravestone', gravestoneImage!.path));
    }
    final streamed = await request.send().timeout(const Duration(seconds: 90));
    final response = await http.Response.fromStream(streamed);
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? (data['message'] ?? 'بارگذاری تصاویر انجام نشد.') : 'بارگذاری تصاویر انجام نشد.');
    }
  }
  Future<void> chooseImage(bool portrait) async {
    final image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
    if (image != null && mounted) setState(() { if (portrait) { portraitImage = image; } else { gravestoneImage = image; } });
  }
  Future<void> save() async {
    if (name.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نام متوفی الزامی است.'))); return; }
    setState(() => saving = true);
    try {
      final body = {'full_name': name.text.trim(), 'title_prefix': prefix.text, 'payment_method': paymentMethod, 'image_package': imagePackage, 'burial_lat': selectedLocation?.latitude.toStringAsFixed(7) ?? '', 'burial_lng': selectedLocation?.longitude.toStringAsFixed(7) ?? '', 'custom_fields': fields.map((k,v) => MapEntry(k,v.text))};
      final uri = Uri.parse(widget.memorialId == null
        ? 'https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials'
        : 'https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/${widget.memorialId}');
      final r = widget.memorialId == null
        ? await http.post(uri, headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json; charset=utf-8'}, body: jsonEncode(body))
        : await http.put(uri, headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json; charset=utf-8'}, body: jsonEncode(body));
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      if (r.statusCode == 409 && d is Map && d['data'] is Map && d['data']['duplicate'] == 1) {
        final duplicate = Map<String, dynamic>.from(d['data']);
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('احتمال ثبت تکراری'),
            content: Text('صفحه «${duplicate['title'] ?? ''}» با مشخصات مشابه پیدا شد. برای جلوگیری از ایجاد صفحه تکراری، ابتدا آن را بررسی کنید.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('بستن')),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialDetailPage(
                    id: int.tryParse(duplicate['memorial_id'].toString()) ?? 0,
                    token: widget.token,
                  )));
                },
                child: Text(duplicate['can_request'] == true ? 'مشاهده و درخواست همکاری' : 'مشاهده صفحه'),
              ),
            ],
          ),
        );
        return;
      }
      if (r.statusCode >= 300 || d is! Map || d['ok'] != true) throw Exception(d is Map ? d['message'] : 'ثبت انجام نشد');
      if (portraitImage != null || gravestoneImage != null) { await uploadImages(int.parse(d['id'].toString())); }
      if (mounted && d['requires_payment'] == true && (d['checkout_url']?.toString() ?? '').isNotEmpty) {
        await launchUrl(Uri.parse(d['checkout_url'].toString()), mode: LaunchMode.externalApplication);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('پس از پرداخت موفق، وضعیت صفحه در پنل به‌روزرسانی می‌شود.')));
          Navigator.pop(context);
        }
      } else if (mounted && d['requires_payment'] == true) {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialTransferPage(token: widget.token, memorialId: int.parse(d['id'].toString()), amount: d['fee_amount']?.toString() ?? '0', card: d['payment_card']?.toString() ?? '', owner: d['payment_owner']?.toString() ?? '')));
        if (mounted) Navigator.pop(context);
      } else if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message']?.toString() ?? 'ثبت شد'))); Navigator.pop(context); }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally { if (mounted) setState(() => saving = false); }
  }
  @override
  void dispose() { name.dispose(); prefix.dispose(); for (final c in fields.values) { c.dispose(); } super.dispose(); }
  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: Text(widget.memorialId == null ? 'ثبت صفحه یادبود' : 'ویرایش صفحه یادبود')),
    body: FutureBuilder<Map<String,dynamic>>(future: schemaRequest, builder: (context,s) {
      if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (s.hasError || !s.hasData) return Center(child: Text(s.error?.toString() ?? 'فرم در دسترس نیست'));
      final data=s.data!;
      final paid=data['fee_mode']=='paid';
      final titles=data['memorial_titles'] is List ? (data['memorial_titles'] as List).map((e)=>e.toString()).toList() : <String>[];
      final configured=data['fields'] is List ? (data['fields'] as List).whereType<Map>().toList() : <Map>[];
      for(final f in configured) { final k=f['key'].toString(); fields.putIfAbsent(k,()=>TextEditingController()); }
      return ListView(padding: const EdgeInsets.all(16), children: [
        if(paid && widget.memorialId == null) Card(
          color: const Color(0xFF211A10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('انتخاب طرح صفحه یادبود', style: TextStyle(color: Color(0xFFF1C979), fontWeight: FontWeight.bold, fontSize: 17)),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero, value: 'free', groupValue: imagePackage,
                onChanged: (value) => setState(() => imagePackage = value ?? 'free'),
                title: const Text('طرح رایگان'), subtitle: const Text('ثبت صفحه بدون امکان افزودن تصویر'),
              ),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero, value: 'paid', groupValue: imagePackage,
                onChanged: data['card_payment_enabled'] == true || data['online_payment_enabled'] == true
                  ? (value) => setState(() => imagePackage = value ?? 'free') : null,
                title: const Text('طرح ویژه همراه تصویر'),
                subtitle: Text(data['card_payment_enabled'] == true || data['online_payment_enabled'] == true
                  ? 'هزینه: ${data['image_package_fee'] ?? 200000} تومان'
                  : 'روش پرداختی برای طرح ویژه فعال نیست.'),
              ),
              if (imagePackage == 'paid') ...[
                const Divider(color: Color(0xFF6B512A)),
                if (data['card_payment_enabled'] == true)
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero, value: 'card', groupValue: paymentMethod,
                    onChanged: (value) => setState(() => paymentMethod = value ?? 'card'),
                    title: const Text('کارت‌به‌کارت و تأیید مدیر'),
                  ),
                if (data['online_payment_enabled'] == true)
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero, value: 'online', groupValue: paymentMethod,
                    onChanged: (value) => setState(() => paymentMethod = value ?? 'online'),
                    title: const Text('پرداخت آنلاین از طریق درگاه بانکی'),
                  ),
                if (paymentMethod == 'card' && data['card_payment_enabled'] == true) ...[
                  Text('شماره کارت: ${data['payment_card'] ?? ''}'),
                  Text('به نام: ${data['payment_owner'] ?? ''}'),
                  const Text('پس از ثبت صفحه، شماره پیگیری کارت‌به‌کارت را وارد کنید تا مدیر آن را بررسی کند.', style: TextStyle(height: 1.6)),
                ],
              ],
            ]),
          ),
        ),
        const Text('اطلاعات متوفی',style: TextStyle(color: Color(0xFFF1C979),fontSize:18,fontWeight:FontWeight.bold)),
        const SizedBox(height:10),
        TextField(controller:name,decoration:const InputDecoration(labelText:'نام متوفی *',border:OutlineInputBorder())),
        const SizedBox(height:10),
        if(titles.isNotEmpty) DropdownButtonFormField<String>(value:prefix.text.isEmpty?'':prefix.text,decoration:const InputDecoration(labelText:'عنوان',border:OutlineInputBorder()),items:[const DropdownMenuItem(value:'',child:Text('بدون عنوان')),...titles.map((v)=>DropdownMenuItem(value:v,child:Text(v)))],onChanged:(v)=>prefix.text=v??''),
        const SizedBox(height:10),
        ...configured.map((f) { final k=f['key'].toString(); return Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:fields[k],maxLines:f['type']=='textarea'?4:1,keyboardType:f['type']=='number'?TextInputType.number:TextInputType.text,decoration:InputDecoration(labelText:'${f['label']}${f['required']==true?' *':''}',border:const OutlineInputBorder()))); }),
        const Divider(),
        if (!paid || (widget.memorialId != null && imagePackage == 'paid' && (data['existing']?['payment_status'] == 'paid'))) ...[
          const Text('تصاویر صفحه یادبود',style:TextStyle(color:Color(0xFFF1C979),fontWeight:FontWeight.bold)),
          const SizedBox(height:8),
          OutlinedButton.icon(onPressed:saving?null:()=>chooseImage(true),icon:const Icon(Icons.person_outline),label:Text(portraitImage==null?'انتخاب تصویر متوفی': 'تصویر متوفی: ${portraitImage!.name}')),
          OutlinedButton.icon(onPressed:saving?null:()=>chooseImage(false),icon:const Icon(Icons.image_outlined),label:Text(gravestoneImage==null?'انتخاب تصویر سنگ مزار': 'تصویر سنگ مزار: ${gravestoneImage!.name}')),
        ] else
          const Text('بارگذاری تصاویر پس از تأیید پرداخت طرح ویژه فعال می‌شود.', style: TextStyle(color: Colors.white60)),
        const Divider(),
        const Text('موقعیت مزار (اختیاری)',style:TextStyle(color:Color(0xFFF1C979))),
        const SizedBox(height:8),
        OutlinedButton.icon(
          onPressed: saving ? null : () async {
            final picked = await Navigator.of(context).push<LatLng>(MaterialPageRoute(builder: (_) => MapPickerPage(
              baladKey: data['balad_public_key']?.toString() ?? '',
              initialLatitude: selectedLocation?.latitude,
              initialLongitude: selectedLocation?.longitude,
            )));
            if (picked != null && mounted) setState(() => selectedLocation = picked);
          },
          icon: const Icon(Icons.map_outlined),
          label: Text(selectedLocation == null ? 'انتخاب محل مزار روی نقشه بلد' : 'تغییر محل انتخاب‌شده روی نقشه بلد'),
        ),
        if (selectedLocation != null)
          const Text('موقعیت مزار روی نقشه بلد انتخاب شده است.', style: TextStyle(color: Colors.white70)),
        const SizedBox(height:16),
        FilledButton.icon(onPressed:saving?null:save,icon:saving?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.save_outlined),label:Text(widget.memorialId != null ? 'ذخیره تغییرات' : (paid?'ثبت صفحه و ادامه پرداخت':'ثبت صفحه یادبود'))),
      ]);
    }),
  ));
}


class MemberProfilePage extends StatefulWidget {
  const MemberProfilePage({super.key, required this.token, required this.initial, required this.onSaved, required this.onPasswordChanged});
  final String token;
  final Map<String, dynamic> initial;
  final ValueChanged<Map<String, dynamic>> onSaved;
  final Future<void> Function() onPasswordChanged;
  @override
  State<MemberProfilePage> createState() => _MemberProfilePageState();
}

class _MemberProfilePageState extends State<MemberProfilePage> {
  late final TextEditingController name;
  late final TextEditingController email;
  late final TextEditingController phone;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.initial['name']?.toString() ?? '');
    email = TextEditingController(text: widget.initial['email']?.toString() ?? '');
    phone = TextEditingController(text: widget.initial['phone']?.toString() ?? '');
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نام نمایشی الزامی است.')));
      return;
    }
    setState(() => saving = true);
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/profile'),
        headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json; charset=utf-8'},
        body: jsonEncode({'display_name': name.text.trim(), 'email': email.text.trim(), 'phone': phone.text.trim()}),
      ).timeout(const Duration(seconds: 20));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true || data['user'] is! Map) {
        throw Exception(data is Map ? (data['message'] ?? 'ذخیره اطلاعات انجام نشد.') : 'ذخیره اطلاعات انجام نشد.');
      }
      final user = Map<String, dynamic>.from(data['user']);
      widget.onSaved(user);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'ذخیره شد.')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() { name.dispose(); email.dispose(); phone.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('ویرایش اطلاعات حساب')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'نام و نام خانوادگی', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'ایمیل (اختیاری)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'شماره موبایل', border: OutlineInputBorder())),
        const SizedBox(height: 18),
        FilledButton(onPressed: saving ? null : save, child: saving ? const CircularProgressIndicator() : const Text('ذخیره تغییرات')),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemberPasswordPage(token: widget.token, onChanged: widget.onPasswordChanged))), icon: const Icon(Icons.lock_reset), label: const Text('تغییر رمز عبور')),
      ]),
    ),
  );
}


class MemberPasswordPage extends StatefulWidget {
  const MemberPasswordPage({super.key, required this.token, required this.onChanged});
  final String token;
  final Future<void> Function() onChanged;
  @override
  State<MemberPasswordPage> createState() => _MemberPasswordPageState();
}

class _MemberPasswordPageState extends State<MemberPasswordPage> {
  final current = TextEditingController();
  final next = TextEditingController();
  final confirm = TextEditingController();
  bool saving = false;

  Future<void> save() async {
    if (next.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('رمز جدید باید حداقل ۸ نویسه باشد.')));
      return;
    }
    if (next.text != confirm.text) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تکرار رمز جدید یکسان نیست.')));
      return;
    }
    setState(() => saving = true);
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/password'),
        headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json; charset=utf-8'},
        body: jsonEncode({'current_password': current.text, 'new_password': next.text, 'confirm_password': confirm.text}),
      ).timeout(const Duration(seconds: 20));
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? (data['message'] ?? 'تغییر رمز عبور انجام نشد.') : 'تغییر رمز عبور انجام نشد.');
      }
      await widget.onChanged();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'رمز عبور تغییر کرد.')));
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() { current.dispose(); next.dispose(); confirm.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('تغییر رمز عبور')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: current, obscureText: true, decoration: const InputDecoration(labelText: 'رمز عبور فعلی', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: next, obscureText: true, decoration: const InputDecoration(labelText: 'رمز عبور جدید (حداقل ۸ نویسه)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: confirm, obscureText: true, decoration: const InputDecoration(labelText: 'تکرار رمز عبور جدید', border: OutlineInputBorder())),
        const SizedBox(height: 18),
        FilledButton(onPressed: saving ? null : save, child: saving ? const CircularProgressIndicator() : const Text('تغییر رمز عبور')),
      ]),
    ),
  );
}

class MemorialTransferPage extends StatefulWidget {
  const MemorialTransferPage({super.key,required this.token,required this.memorialId,required this.amount,required this.card,required this.owner});
  final String token; final int memorialId; final String amount; final String card; final String owner;
  @override State<MemorialTransferPage> createState()=>_MemorialTransferPageState();
}
class _MemorialTransferPageState extends State<MemorialTransferPage>{
  final tracking=TextEditingController(); final note=TextEditingController(); bool sending=false;
  Future<void> submit() async {
    if(tracking.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('شماره پیگیری را وارد کنید.')));return;}
    setState(()=>sending=true);
    try{
      final r=await http.post(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/memorials/${widget.memorialId}/transfer'),headers:{'Authorization':'Bearer ${widget.token}','Content-Type':'application/json; charset=utf-8'},body:jsonEncode({'tracking':tracking.text.trim(),'transfer_note':note.text.trim()}));
      final d=jsonDecode(utf8.decode(r.bodyBytes));
      if(r.statusCode!=200||d is! Map||d['ok']!=true)throw Exception(d is Map?d['message']:'ارسال اطلاعات پرداخت ناموفق بود');
      if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(d['message']?.toString()??'ارسال شد')));Navigator.pop(context);}
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}
    finally{if(mounted)setState(()=>sending=false);}
  }
  @override void dispose(){tracking.dispose();note.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Directionality(textDirection:TextDirection.rtl,child:Scaffold(
    appBar:AppBar(title:const Text('اطلاعات پرداخت')),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      Card(color:const Color(0xFF201A10),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('کارت‌به‌کارت',style:TextStyle(color:Color(0xFFF1C979),fontSize:18,fontWeight:FontWeight.bold)),
        const SizedBox(height:8),Text('مبلغ: ${widget.amount} تومان'),Text('شماره کارت: ${widget.card}'),Text('به نام: ${widget.owner}'),
      ]))),
      const SizedBox(height:14),
      TextField(controller:tracking,decoration:const InputDecoration(labelText:'شماره پیگیری تراکنش *',border:OutlineInputBorder())),
      const SizedBox(height:12),
      TextField(controller:note,maxLines:3,decoration:const InputDecoration(labelText:'توضیحات (اختیاری)',border:OutlineInputBorder())),
      const SizedBox(height:18),
      FilledButton(onPressed:sending?null:submit,child:sending?const CircularProgressIndicator():const Text('ارسال برای تأیید مدیر')),
    ]),
  ));
}


class SupportTicketsPage extends StatefulWidget {
  final String token;
  const SupportTicketsPage({super.key, required this.token});
  @override
  State<SupportTicketsPage> createState() => _SupportTicketsPageState();
}
class _SupportTicketsPageState extends State<SupportTicketsPage> {
  static const base = 'https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/tickets';
  bool loading = true;
  String error = '';
  List<Map<String,dynamic>> items = [];
  Map<String,dynamic> ticketForm = {};
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() { loading=true; error=''; });
    try {
      final formResponse=await http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ticket-form'),headers:{'Authorization':'Bearer ${widget.token}'});
      final formData=jsonDecode(utf8.decode(formResponse.bodyBytes));
      if(formResponse.statusCode==200 && formData is Map && formData['ok']==true) ticketForm=Map<String,dynamic>.from(formData);
      final r=await http.get(Uri.parse(base),headers:{'Authorization':'Bearer ${widget.token}'}).timeout(const Duration(seconds:20));
      final d=jsonDecode(utf8.decode(r.bodyBytes));
      if(r.statusCode!=200 || d is! Map || d['ok']!=true) throw Exception(d is Map ? d['message']??'خطا در دریافت تیکت‌ها' : 'خطا');
      if(mounted) setState(()=>items=(d['items'] as List? ?? []).map((e)=>Map<String,dynamic>.from(e)).toList());
    } catch(e) { if(mounted) setState(()=>error=e.toString().replaceFirst('Exception: ','')); }
    finally { if(mounted) setState(()=>loading=false); }
  }
  Future<void> create() async {
    final subject=TextEditingController(), message=TextEditingController();
    final custom=(ticketForm['fields'] as List? ?? []).whereType<Map>().map((f)=>MapEntry(f['id'].toString(),TextEditingController())).toList();
    final departments=(ticketForm['departments'] as List? ?? []).whereType<Map>().toList();
    String department=departments.isNotEmpty?departments.first['id'].toString():'support';
    String priority='normal';
    XFile? attachment;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(
      builder:(ctx,refresh)=>AlertDialog(
        title:const Text('ثبت تیکت پشتیبانی'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          TextField(controller:subject,decoration:const InputDecoration(labelText:'موضوع')),
          if(departments.isNotEmpty) DropdownButtonFormField<String>(value:department,decoration:const InputDecoration(labelText:'دپارتمان'),items:departments.map((d)=>DropdownMenuItem(value:d['id'].toString(),child:Text(d['name'].toString()))).toList(),onChanged:(v)=>refresh(()=>department=v??department)),
          DropdownButtonFormField<String>(value:priority,decoration:const InputDecoration(labelText:'اولویت'),items:const [DropdownMenuItem(value:'low',child:Text('کم')),DropdownMenuItem(value:'normal',child:Text('عادی')),DropdownMenuItem(value:'high',child:Text('زیاد')),DropdownMenuItem(value:'urgent',child:Text('فوری'))],onChanged:(v)=>refresh(()=>priority=v??priority)),
          ...custom.map((entry){final field=(ticketForm['fields'] as List).firstWhere((f)=>f['id'].toString()==entry.key);return TextField(controller:entry.value,decoration:InputDecoration(labelText:'${field['label']}${field['required']==true?' *':''}'));}),
          TextField(controller:message,minLines:4,maxLines:7,decoration:const InputDecoration(labelText:'شرح درخواست')),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf']);
              final path = picked.isNotEmpty ? picked.single.path : null;
              if (path != null) refresh(() => attachment = XFile(path));
            },
            icon: const Icon(Icons.attach_file),
            label: Text(attachment == null ? 'پیوست تصویر (اختیاری)' : attachment!.name),
          ),
        ])),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('ثبت'))],
      )));
    if(ok!=true || subject.text.trim().isEmpty || message.text.trim().isEmpty) return;
    final customValues=<String,String>{for(final entry in custom) entry.key:entry.value.text.trim()};
    try {
      final request = http.MultipartRequest('POST', Uri.parse(base));
      request.headers['Authorization'] = 'Bearer ${widget.token}';
      request.fields.addAll({
        'subject': subject.text.trim(),
        'message': message.text.trim(),
        'department': department,
        'priority': priority,
        'custom_fields': jsonEncode(customValues),
      });
      if (attachment != null) request.files.add(await http.MultipartFile.fromPath('attachment', attachment!.path));
      final streamed = await request.send().timeout(const Duration(seconds: 60));
      final r = await http.Response.fromStream(streamed);
      final d=jsonDecode(utf8.decode(r.bodyBytes));
      if(r.statusCode>=300 || d is! Map || d['ok']!=true) throw Exception(d is Map?d['message']??'ثبت نشد':'ثبت نشد');
      await load();
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تیکت ثبت شد.')));
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ','')))); }
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('تیکت‌های پشتیبانی'),actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),
    floatingActionButton:FloatingActionButton.extended(onPressed:create,icon:const Icon(Icons.add),label:const Text('تیکت جدید')),
    body:loading?const Center(child:CircularProgressIndicator()):error.isNotEmpty?Center(child:Text(error)):items.isEmpty?const Center(child:Text('هنوز تیکتی ثبت نکرده‌اید.')):RefreshIndicator(onRefresh:load,child:ListView.builder(itemCount:items.length,itemBuilder:(ctx,i){final x=items[i];return Card(child:ListTile(title:Text(x['subject']?.toString()??''),subtitle:Text('${x['ticket_number']??''} • ${x['department']??''}'),trailing:Text(x['status']?.toString()??''),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>TicketDetailPage(token:widget.token,id:int.parse(x['id'].toString())))).then((_)=>load())));})));
}

class TicketDetailPage extends StatefulWidget {
  final String token; final int id;
  const TicketDetailPage({super.key,required this.token,required this.id});
  @override
  State<TicketDetailPage> createState()=>_TicketDetailPageState();
}
class _TicketDetailPageState extends State<TicketDetailPage>{
  Map<String,dynamic>? data; bool loading=true; final reply=TextEditingController(); XFile? replyAttachment;
  Future<void> load() async { try {final r=await http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/tickets/${widget.id}'),headers:{'Authorization':'Bearer ${widget.token}'});final d=jsonDecode(utf8.decode(r.bodyBytes));if(r.statusCode!=200||d is! Map||d['ok']!=true)throw Exception(d is Map?d['message']??'خطا':'خطا');if(mounted)setState(()=>data=Map<String,dynamic>.from(d));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>loading=false);} }
  @override void initState(){super.initState();load();}
  Future<void> send() async {
    if (reply.text.trim().isEmpty) return;
    try {
      final request = http.MultipartRequest('POST', Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/tickets/${widget.id}/reply'));
      request.headers['Authorization'] = 'Bearer ${widget.token}';
      request.fields['message'] = reply.text.trim();
      if (replyAttachment != null) request.files.add(await http.MultipartFile.fromPath('attachment', replyAttachment!.path));
      final streamed = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamed);
      final result = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || result is! Map || result['ok'] != true) throw Exception(result is Map ? result['message'] ?? 'ارسال نشد' : 'ارسال نشد');
      reply.clear();
      if (mounted) setState(() { loading = true; replyAttachment = null; });
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }
  Future<void> toggleStatus() async {
    final current = data?['ticket']?['status']?.toString() ?? '';
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/tickets/${widget.id}/toggle'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final result = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || result is! Map || result['ok'] != true) {
        throw Exception(result is Map ? result['message'] ?? 'تغییر وضعیت انجام نشد.' : 'تغییر وضعیت انجام نشد.');
      }
      await load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(current == 'closed' ? 'تیکت دوباره باز شد.' : 'تیکت بسته شد.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('گفت‌وگوی پشتیبانی'),actions:[if(data!=null) IconButton(tooltip:(data!['ticket']?['status']?.toString()=='closed')?'بازگشایی تیکت':'بستن تیکت',onPressed:toggleStatus,icon:Icon(data!['ticket']?['status']?.toString()=='closed'?Icons.lock_open_outlined:Icons.lock_outline))]),body:loading?const Center(child:CircularProgressIndicator()):data==null?const Center(child:Text('تیکت در دسترس نیست')):Column(children:[Expanded(child:ListView(padding:const EdgeInsets.all(14),children:[Text(data!['ticket']?['subject']?.toString()??'',style:Theme.of(context).textTheme.titleLarge),...(data!['messages'] as List? ?? []).map((m)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(m['sender_role']=='admin'?'پشتیبانی':'شما',style:const TextStyle(color:Color(0xFFF1C979))),const SizedBox(height:6),Text(m['message']?.toString()??''),if((m['attachment_url']??'').toString().isNotEmpty)TextButton.icon(onPressed:()=>launchUrl(Uri.parse(m['attachment_url'].toString()),mode:LaunchMode.externalApplication),icon:const Icon(Icons.attach_file),label:const Text('مشاهده پیوست'))]))))])),Padding(padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:TextField(controller:reply,decoration:InputDecoration(hintText:replyAttachment==null?'پاسخ شما':'پاسخ شما • ${replyAttachment!.name}'))),IconButton(tooltip:'افزودن پیوست',onPressed:()async{final picked=await FilePicker.pickFiles(type:FileType.custom,allowedExtensions:['jpg','jpeg','png','webp','pdf']);final path=picked.isNotEmpty?picked.single.path:null;if(path!=null&&mounted)setState(()=>replyAttachment=XFile(path));},icon:const Icon(Icons.attach_file,color:Color(0xFFF1C979))),IconButton(onPressed:send,icon:const Icon(Icons.send,color:Color(0xFFF1C979)))]))]));
}

class MemberAnnouncementsPage extends StatefulWidget {
  const MemberAnnouncementsPage({super.key, required this.token});
  final String token;
  @override
  State<MemberAnnouncementsPage> createState() => _MemberAnnouncementsPageState();
}

class _MemberAnnouncementsPageState extends State<MemberAnnouncementsPage> {
  bool loading = true;
  String error = '';
  Map<String, dynamic> form = {};
  List<Map<String, dynamic>> items = [];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = ''; });
    try {
      final results = await Future.wait([
        http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/announcements/form'), headers: {'Authorization': 'Bearer ${widget.token}'}),
        http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/announcements'), headers: {'Authorization': 'Bearer ${widget.token}'}),
      ]);
      final formData = jsonDecode(utf8.decode(results[0].bodyBytes));
      final listData = jsonDecode(utf8.decode(results[1].bodyBytes));
      if (results[0].statusCode != 200 || formData is! Map || formData['ok'] != true ||
          results[1].statusCode != 200 || listData is! Map || listData['ok'] != true) throw Exception('دریافت اطلاعات اعلامیه‌ها ناموفق بود.');
      form = Map<String, dynamic>.from(formData);
      items = (listData['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> createAnnouncement() async {
    final title = TextEditingController();
    final date = TextEditingController();
    String? type;
    XFile? image;
    final types = form['ceremony_types'] is Map ? Map<String, dynamic>.from(form['ceremony_types']) : <String, dynamic>{};
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: const Text('ثبت اعلامیه مراسم'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان اعلامیه *')),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: type,
            decoration: const InputDecoration(labelText: 'نوع مراسم *'),
            items: types.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value.toString()))).toList(),
            onChanged: (value) => refresh(() => type = value),
          ),
          const SizedBox(height: 8),
          TextField(controller: date, decoration: const InputDecoration(labelText: 'تاریخ شمسی (مثلاً ۱۴۰۵/۰۱/۱۵) *')),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
              if (picked != null) refresh(() => image = picked);
            },
            icon: const Icon(Icons.image_outlined),
            label: Text(image == null ? 'انتخاب تصویر اعلامیه *' : image!.name),
          ),
          if (form['mode'] == 'paid') Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('هزینه: ${form['price'] ?? 0} تومان\nشماره کارت: ${form['card_number'] ?? ''}\nبه نام: ${form['card_owner'] ?? ''}', style: const TextStyle(color: Color(0xFFF1C979), height: 1.6)),
          ),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبت اعلامیه')),
        ],
      ),
    ));
    if (accepted != true || title.text.trim().isEmpty || type == null || date.text.trim().isEmpty || image == null) return;
    try {
      final request = http.MultipartRequest('POST', Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/announcements'));
      request.headers['Authorization'] = 'Bearer ${widget.token}';
      request.fields.addAll({'title': title.text.trim(), 'ceremony_type': type!, 'ceremony_date': date.text.trim()});
      request.files.add(await http.MultipartFile.fromPath('image_file', image!.path));
      final streamed = await request.send().timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ثبت اعلامیه انجام نشد.' : 'ثبت اعلامیه انجام نشد.');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'اعلامیه ثبت شد.')));
      if (data['state'] == 'awaiting_payment') {
        await submitTracking(int.parse(data['id'].toString()), data['price']?.toString() ?? '0', data['card_number']?.toString() ?? '', data['card_owner']?.toString() ?? '');
      }
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> submitTracking(int id, String price, String card, String owner) async {
    final code = TextEditingController();
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('ثبت شماره پیگیری پرداخت'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('مبلغ: $price تومان\nشماره کارت: $card\nبه نام: $owner'),
        TextField(controller: code, decoration: const InputDecoration(labelText: 'شماره پیگیری تراکنش')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('بعداً')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ارسال برای بررسی')),
      ],
    ));
    if (accepted != true || code.text.trim().isEmpty) return;
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/announcements/$id/tracking'),
        headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json'},
        body: jsonEncode({'tracking_code': code.text.trim()}),
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ارسال پیگیری انجام نشد.' : 'ارسال پیگیری انجام نشد.');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'ارسال شد.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('اعلامیه‌های من'), actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))]),
      floatingActionButton: FloatingActionButton.extended(onPressed: createAnnouncement, icon: const Icon(Icons.add), label: const Text('ثبت اعلامیه')),
      body: loading ? const Center(child: CircularProgressIndicator()) : error.isNotEmpty
        ? Center(child: Text(error))
        : items.isEmpty ? const Center(child: Text('هنوز اعلامیه‌ای ثبت نکرده‌اید.'))
        : RefreshIndicator(onRefresh: load, child: ListView.builder(
            padding: const EdgeInsets.all(12), itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final state = item['state']?.toString() ?? '';
              final image = item['image']?.toString() ?? '';
              return Card(child: ListTile(
                leading: image.isEmpty ? const Icon(Icons.campaign_outlined) : Image.network(image, width: 52, height: 52, fit: BoxFit.cover),
                title: Text(item['title']?.toString() ?? ''),
                subtitle: Text('${item['ceremony_label'] ?? ''} • ${item['ceremony_date'] ?? ''}\n${state == 'published' ? 'منتشر شده' : state == 'pending_review' ? 'در انتظار بررسی پرداخت' : state}'),
                isThreeLine: true,
                trailing: state == 'awaiting_payment'
                  ? IconButton(tooltip: 'ثبت شماره پیگیری', onPressed: () => submitTracking(int.parse(item['id'].toString()), form['price']?.toString() ?? '0', form['card_number']?.toString() ?? '', form['card_owner']?.toString() ?? ''), icon: const Icon(Icons.payments_outlined, color: Color(0xFFF1C979)))
                  : const Icon(Icons.hourglass_top, color: Colors.orangeAccent),
                onTap: (item['published_url'] ?? '').toString().isNotEmpty ? () => launchUrl(Uri.parse(item['published_url'].toString()), mode: LaunchMode.externalApplication) : null,
              ));
            },
          )),
    ),
  );
}

class MemberPeoplePage extends StatefulWidget {
  const MemberPeoplePage({super.key, required this.token});
  final String token;
  @override
  State<MemberPeoplePage> createState() => _MemberPeoplePageState();
}

class _MemberPeoplePageState extends State<MemberPeoplePage> {
  bool loading = true;
  String error = '';
  List<Map<String, dynamic>> items = [];
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() { loading = true; error = ''; });
    try {
      final response = await http.get(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/people'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'دریافت معرفی‌ها ناموفق بود.' : 'دریافت معرفی‌ها ناموفق بود.');
      items = (data['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }
  String statusLabel(String status) => switch (status) {
    'publish' => 'تأیید و منتشر شده',
    'pending' => 'در انتظار بررسی مدیر',
    'draft' => 'پیش‌نویس',
    'private' => 'خصوصی',
    _ => status,
  };
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('معرفی‌های چهره من'), actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))]),
      body: loading ? const Center(child: CircularProgressIndicator()) : error.isNotEmpty
        ? Center(child: Text(error))
        : items.isEmpty ? const Center(child: Text('هنوز معرفی چهره‌ای ارسال نکرده‌اید.'))
        : RefreshIndicator(onRefresh: load, child: ListView.builder(
            padding: const EdgeInsets.all(12), itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Card(child: ListTile(
                title: Text(item['title']?.toString() ?? ''),
                subtitle: Text('${item['category'] ?? ''} • ${statusLabel(item['status']?.toString() ?? '')}'),
                trailing: item['status'] == 'publish' ? const Icon(Icons.chevron_left) : const Icon(Icons.hourglass_top, color: Colors.orangeAccent),
                onTap: item['status'] == 'publish' ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemorialDetailPage(id: int.parse(item['id'].toString()), token: widget.token))) : null,
              ));
            },
          )),
    ),
  );
}

class MemberAdsPage extends StatefulWidget {
  const MemberAdsPage({super.key, required this.token});
  final String token;
  @override
  State<MemberAdsPage> createState() => _MemberAdsPageState();
}

class _MemberAdsPageState extends State<MemberAdsPage> {
  bool loading = true;
  String error = '';
  Map<String, dynamic> form = {};
  List<Map<String, dynamic>> ads = [];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = ''; });
    try {
      final results = await Future.wait([
        http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ads/form'), headers: {'Authorization': 'Bearer ${widget.token}'}),
        http.get(Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ads'), headers: {'Authorization': 'Bearer ${widget.token}'}),
      ]);
      final formData = jsonDecode(utf8.decode(results[0].bodyBytes));
      final adsData = jsonDecode(utf8.decode(results[1].bodyBytes));
      if (results[0].statusCode != 200 || formData is! Map || formData['ok'] != true ||
          results[1].statusCode != 200 || adsData is! Map || adsData['ok'] != true) {
        throw Exception('دریافت اطلاعات تبلیغات ناموفق بود.');
      }
      form = Map<String, dynamic>.from(formData);
      ads = (adsData['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> createAd() async {
    final title = TextEditingController();
    final subtitle = TextEditingController();
    final description = TextEditingController();
    final phone = TextEditingController();
    final address = TextEditingController();
    XFile? image;
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: const Text('ثبت تبلیغ جدید'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان تبلیغ *')),
          TextField(controller: subtitle, decoration: const InputDecoration(labelText: 'زیرعنوان')),
          TextField(controller: description, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'متن تبلیغ')),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'شماره تماس')),
          TextField(controller: address, decoration: const InputDecoration(labelText: 'نشانی')),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
              if (picked != null) refresh(() => image = picked);
            },
            icon: const Icon(Icons.image_outlined),
            label: Text(image == null ? 'انتخاب تصویر تبلیغ' : image!.name),
          ),
          if (form['mode'] == 'paid') Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('هزینه ثبت تبلیغ: ${form['price'] ?? 0} تومان\nشماره کارت: ${form['card_number'] ?? ''}\nبه نام: ${form['card_owner'] ?? ''}', style: const TextStyle(color: Color(0xFFF1C979), height: 1.6)),
          ),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبت تبلیغ')),
        ],
      ),
    ));
    if (accepted != true || title.text.trim().isEmpty) return;
    try {
      final request = http.MultipartRequest('POST', Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ads'));
      request.headers['Authorization'] = 'Bearer ${widget.token}';
      request.fields.addAll({
        'title': title.text.trim(), 'subtitle': subtitle.text.trim(), 'ad_text': description.text.trim(),
        'phone': phone.text.trim(), 'address': address.text.trim(),
      });
      if (image != null) request.files.add(await http.MultipartFile.fromPath('image_file', image!.path));
      final streamed = await request.send().timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? data['message'] ?? 'ثبت تبلیغ انجام نشد.' : 'ثبت تبلیغ انجام نشد.');
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'تبلیغ ثبت شد.')));
      if (data['state'] == 'awaiting_payment' && data['id'] != null) {
        await submitTracking(int.parse(data['id'].toString()), 'awaiting_payment');
      }
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> submitTracking(int id, String state) async {
    final code = TextEditingController();
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(state == 'awaiting_renewal_payment' ? 'پیگیری پرداخت تمدید' : 'ثبت شماره پیگیری تبلیغ'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('مبلغ: ${form['price'] ?? 0} تومان\nکارت: ${form['card_number'] ?? ''}\nبه نام: ${form['card_owner'] ?? ''}'),
        TextField(controller: code, decoration: const InputDecoration(labelText: 'شماره پیگیری تراکنش')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('بعداً')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ارسال برای بررسی')),
      ],
    ));
    if (accepted != true || code.text.trim().isEmpty) return;
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ads/$id/tracking'),
        headers: {'Authorization': 'Bearer ${widget.token}', 'Content-Type': 'application/json'},
        body: jsonEncode({'tracking_code': code.text.trim()}),
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'ارسال پیگیری انجام نشد.' : 'ارسال پیگیری انجام نشد.');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message']?.toString() ?? 'ارسال شد.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> renew(Map<String, dynamic> item) async {
    try {
      final response = await http.post(
        Uri.parse('https://yadhormoz.ir/wp-json/yadhormoz-mobile/v1/member/ads/${item['id']}/renew'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 300 || data is! Map || data['ok'] != true) throw Exception(data is Map ? data['message'] ?? 'تمدید انجام نشد.' : 'تمدید انجام نشد.');
      if (data['state'] == 'awaiting_renewal_payment') await submitTracking(int.parse(item['id'].toString()), 'awaiting_renewal_payment');
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('تبلیغات من'), actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))]),
      floatingActionButton: FloatingActionButton.extended(onPressed: createAd, icon: const Icon(Icons.add), label: const Text('ثبت تبلیغ')),
      body: loading ? const Center(child: CircularProgressIndicator()) : error.isNotEmpty
        ? Center(child: Text(error))
        : ads.isEmpty ? const Center(child: Text('هنوز تبلیغی ثبت نکرده‌اید.'))
        : RefreshIndicator(onRefresh: load, child: ListView.builder(
            padding: const EdgeInsets.all(12), itemCount: ads.length,
            itemBuilder: (context, index) {
              final item = ads[index];
              final state = item['state']?.toString() ?? '';
              return Card(child: ListTile(
                title: Text(item['title']?.toString() ?? ''),
                subtitle: Text(item['state_label']?.toString() ?? ''),
                isThreeLine: true,
                trailing: state == 'awaiting_payment' || state == 'awaiting_renewal_payment'
                  ? IconButton(tooltip: 'ثبت شماره پیگیری', onPressed: () => submitTracking(int.parse(item['id'].toString()), state), icon: const Icon(Icons.payments_outlined, color: Color(0xFFF1C979)))
                  : state == 'published' || state == 'expired'
                    ? IconButton(tooltip: 'تمدید تبلیغ', onPressed: () => renew(item), icon: const Icon(Icons.autorenew, color: Color(0xFFF1C979)))
                    : const Icon(Icons.hourglass_top, color: Colors.orangeAccent),
                onTap: (item['published_url'] ?? '').toString().isNotEmpty ? () => launchUrl(Uri.parse(item['published_url'].toString()), mode: LaunchMode.externalApplication) : null,
              ));
            },
          )),
    ),
  );
}
