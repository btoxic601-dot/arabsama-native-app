import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const String kSiteUrl = 'https://www.arabsama.org';
const String kCacheArticlesKey = 'arabsama_cached_articles_v2';
const String kSavedArticlesKey = 'arabsama_saved_articles_v2';
const String kThemeModeKey = 'arabsama_theme_mode_v2';
const String kAdminConfigKey = 'arabsama_admin_config_v2';
const String kTestBannerAdUnitId = 'ca-app-pub-3940256099942544/6300978111';

class CategorySpec {
  final String name;
  final String subtitle;
  final IconData icon;
  final List<Color> gradient;

  const CategorySpec(this.name, this.subtitle, this.icon, this.gradient);
}

const List<CategorySpec> kCategorySpecs = [
  CategorySpec('أنمي', 'أخبار وتقارير الأنمي', Icons.live_tv_rounded, [
    Color(0xFFD91E4A),
    Color(0xFF6A11CB),
  ]),
  CategorySpec('مانجا', 'فصول ومراجعات المانجا', Icons.auto_stories_rounded, [
    Color(0xFFFF416C),
    Color(0xFFFF4B2B),
  ]),
  CategorySpec('مقالات عن المانهوا', 'عالم الويبتون الكوري', Icons.bolt_rounded, [
    Color(0xFF00B09B),
    Color(0xFF96C93D),
  ]),
  CategorySpec('مقالات عن المانها', 'أعمال الفنون القتالية', Icons.local_fire_department_rounded, [
    Color(0xFFF7971E),
    Color(0xFFFFD200),
  ]),
  CategorySpec('مراجعات', 'تقييمات ومراجعات شاملة', Icons.star_rate_rounded, [
    Color(0xFF8E2DE2),
    Color(0xFF4A00E0),
  ]),
  CategorySpec('الثقافة اليابانية', 'تقاليد وفنون اليابان', Icons.temple_buddhist_rounded, [
    Color(0xFFEC008C),
    Color(0xFFFC6767),
  ]),
  CategorySpec('المكتبة', 'توصيات وقوائم مختارة', Icons.collections_bookmark_rounded, [
    Color(0xFF11998E),
    Color(0xFF38EF7D),
  ]),
  CategorySpec('منوعات', 'مواضيع ترفيهية متنوعة', Icons.explore_rounded, [
    Color(0xFF396AFC),
    Color(0xFF2948FF),
  ]),
];

String _htmlToPlainText(String html) {
  var text = html
      .replaceAll(RegExp(r'<style[^>]*>.*?</style>', caseSensitive: false, dotAll: true), '')
      .replaceAll(RegExp(r'<script[^>]*>.*?</script>', caseSensitive: false, dotAll: true), '')
      .replaceAll(RegExp(r'</(p|div|h1|h2|h3|h4|li|tr|blockquote)>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');

  text = text
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&rarr;', '←')
      .replaceAll('&larr;', '→');

  return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ArabSamaApp());
}

class ArabSamaArticle {
  final String id;
  final String title;
  final String url;
  final String contentHtml;
  final String imageUrl;
  final String published;
  final String author;
  final String category;

  const ArabSamaArticle({
    required this.id,
    required this.title,
    required this.url,
    required this.contentHtml,
    required this.imageUrl,
    required this.published,
    required this.author,
    required this.category,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
        'contentHtml': contentHtml,
        'imageUrl': imageUrl,
        'published': published,
        'author': author,
        'category': category,
      };

  factory ArabSamaArticle.fromJson(Map<String, dynamic> json) => ArabSamaArticle(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? 'بدون عنوان',
        url: json['url']?.toString() ?? kSiteUrl,
        contentHtml: json['contentHtml']?.toString() ?? '',
        imageUrl: json['imageUrl']?.toString() ?? '$kSiteUrl/favicon.ico',
        published: json['published']?.toString() ?? '',
        author: json['author']?.toString() ?? 'فريق عرب سما',
        category: json['category']?.toString() ?? 'منوعات',
      );
}

class ArabSamaSitePage {
  final String title;
  final String url;
  final String html;

  const ArabSamaSitePage({
    required this.title,
    required this.url,
    required this.html,
  });
}

class ArabSamaApp extends StatefulWidget {
  const ArabSamaApp({super.key});

  @override
  State<ArabSamaApp> createState() => _ArabSamaAppState();
}

class _ArabSamaAppState extends State<ArabSamaApp> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    _initAdsSafely();
    _loadSavedTheme();
  }

  Future<void> _initAdsSafely() async {
    try {
      await MobileAds.instance.initialize();
    } catch (_) {}
  }

  Future<void> _loadSavedTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(kThemeModeKey);
      if (!mounted) return;
      if (saved == 'dark') {
        setState(() => _themeMode = ThemeMode.dark);
      } else if (saved == 'light') {
        setState(() => _themeMode = ThemeMode.light);
      }
    } catch (_) {}
  }

  Future<void> _toggleTheme() async {
    final next = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    setState(() => _themeMode = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(kThemeModeKey, next == ThemeMode.dark ? 'dark' : 'light');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'عرب سما | ArabSama.org',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFD91E4A),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFFF4B6E),
        brightness: Brightness.dark,
      ),
      home: _HomeScreen(onToggleTheme: _toggleTheme),
    );
  }
}

class _HomeScreen extends StatefulWidget {
  final VoidCallback onToggleTheme;

  const _HomeScreen({required this.onToggleTheme});

  @override
  State<_HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<_HomeScreen> {
  final TextEditingController _searchController = TextEditingController();

  int _bottomIndex = 0;
  String _selectedCategory = 'الكل';
  String _searchQuery = '';

  List<ArabSamaArticle> _articles = [];
  List<ArabSamaArticle> _savedArticles = [];
  List<ArabSamaSitePage> _sitePages = [];

  int _startIndex = 1;
  bool _isLoading = false;
  bool _hasMore = true;

  final Map<String, bool> _slotEnabled = {
    'top_header': true,
    'in_feed_list': true,
    'article_top': true,
    'article_mid': true,
    'article_bottom': true,
    'sticky_footer': true,
  };

  final Map<String, String> _slotUnits = {
    'top_header': kTestBannerAdUnitId,
    'in_feed_list': kTestBannerAdUnitId,
    'article_top': kTestBannerAdUnitId,
    'article_mid': kTestBannerAdUnitId,
    'article_bottom': kTestBannerAdUnitId,
    'sticky_footer': kTestBannerAdUnitId,
  };

  @override
  void initState() {
    super.initState();
    _loadLocalData();
    _fetchArticles(reset: true);
    _fetchSitePages();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadLocalData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedRaw = prefs.getString(kSavedArticlesKey);
      if (savedRaw != null && savedRaw.isNotEmpty) {
        final decoded = jsonDecode(savedRaw) as List<dynamic>;
        _savedArticles = decoded
            .map((e) => ArabSamaArticle.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final cacheRaw = prefs.getString(kCacheArticlesKey);
      if (cacheRaw != null && cacheRaw.isNotEmpty && _articles.isEmpty) {
        final decoded = jsonDecode(cacheRaw) as List<dynamic>;
        _articles = decoded
            .map((e) => ArabSamaArticle.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final adminRaw = prefs.getString(kAdminConfigKey);
      if (adminRaw != null && adminRaw.isNotEmpty) {
        final cfg = jsonDecode(adminRaw) as Map<String, dynamic>;
        final slots = (cfg['slots'] as Map<String, dynamic>?) ?? {};
        for (final key in _slotEnabled.keys) {
          final item = slots[key] as Map<String, dynamic>?;
          if (item != null) {
            _slotEnabled[key] = item['enabled'] as bool? ?? true;
            final unit = item['adUnitId']?.toString().trim() ?? '';
            if (unit.isNotEmpty) _slotUnits[key] = unit;
          }
        }
      }

      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _saveAdminConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = {
        'slots': {
          for (final key in _slotEnabled.keys)
            key: {
              'enabled': _slotEnabled[key] ?? true,
              'adUnitId': _slotUnits[key] ?? kTestBannerAdUnitId,
            }
        }
      };
      await prefs.setString(kAdminConfigKey, jsonEncode(payload));
    } catch (_) {}
  }

  Future<void> _toggleBookmark(ArabSamaArticle article) async {
    final exists = _savedArticles.any((item) => item.url == article.url);
    if (exists) {
      _savedArticles.removeWhere((item) => item.url == article.url);
    } else {
      _savedArticles.insert(0, article);
    }
    setState(() {});
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        kSavedArticlesKey,
        jsonEncode(_savedArticles.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  bool _isBookmarked(ArabSamaArticle article) {
    return _savedArticles.any((item) => item.url == article.url);
  }

  String _resolveHighResImage(Map<String, dynamic> entry, String html) {
    String? candidate;

    final imgMatches = RegExp(
      r'''<img[^>]+src=["']([^"']+)["']''',
      caseSensitive: false,
    ).allMatches(html);

    for (final match in imgMatches) {
      final src = match.group(1)?.trim() ?? '';
      if (src.isEmpty) continue;
      final lower = src.toLowerCase();
      if (lower.contains('1x1') || lower.contains('spacer') || lower.contains('emoji')) {
        continue;
      }
      candidate = src;
      break;
    }

    candidate ??= entry['media\$thumbnail']?['url']?.toString();
    if (candidate == null || candidate.trim().isEmpty) {
      return '$kSiteUrl/favicon.ico';
    }

    return candidate
        .trim()
        .replaceAllMapped(RegExp(r'=(?:[swh]\d+[^&?#]*)'), (_) => '=w1080-h608-c')
        .replaceAllMapped(RegExp(r'/(?:s\d+|w\d+-h\d+)[^/]*/'), (_) => '/w1080/');
  }

  Future<void> _fetchArticles({bool reset = false}) async {
    if (_isLoading) return;
    if (reset) {
      setState(() {
        _startIndex = 1;
        _hasMore = true;
      });
    }
    if (!_hasMore) return;

    setState(() => _isLoading = true);

    final labelPart = _selectedCategory != 'الكل'
        ? '/-/${Uri.encodeComponent(_selectedCategory)}'
        : '';
    final url =
        '$kSiteUrl/feeds/posts/default$labelPart?alt=json&max-results=12&start-index=$_startIndex';

    try {
      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final feed = (data['feed'] as Map<String, dynamic>?) ?? {};
        final rawEntries = (feed['entry'] as List<dynamic>?) ?? [];

        final parsed = rawEntries.map<ArabSamaArticle>((raw) {
          final e = raw as Map<String, dynamic>;
          final idText = e['id']?['\$t']?.toString() ?? '';
          final postId = idText.contains('post-') ? idText.split('post-').last : idText;
          final title = e['title']?['\$t']?.toString() ?? 'بدون عنوان';
          final html = e['content']?['\$t']?.toString() ??
              e['summary']?['\$t']?.toString() ??
              '';
          final published = (e['published']?['\$t']?.toString() ?? '').split('T').first;
          final authorList = (e['author'] as List<dynamic>?) ?? [];
          final author = authorList.isNotEmpty
              ? ((authorList.first as Map<String, dynamic>)['name']?['\$t']?.toString() ??
                  'فريق عرب سما')
              : 'فريق عرب سما';
          final links = (e['link'] as List<dynamic>?) ?? [];
          String articleUrl = kSiteUrl;
          for (final l in links) {
            final lm = l as Map<String, dynamic>;
            if (lm['rel'] == 'alternate' && lm['href'] != null) {
              articleUrl = lm['href'].toString();
              break;
            }
          }
          final cats = ((e['category'] as List<dynamic>?) ?? [])
              .map((c) => (c as Map<String, dynamic>)['term']?.toString() ?? '')
              .where((t) => t.isNotEmpty)
              .toList();

          return ArabSamaArticle(
            id: postId,
            title: title,
            url: articleUrl,
            contentHtml: html,
            imageUrl: _resolveHighResImage(e, html),
            published: published,
            author: author,
            category: cats.isNotEmpty ? cats.first : 'منوعات',
          );
        }).toList();

        setState(() {
          if (reset) {
            _articles = parsed;
          } else {
            _articles.addAll(parsed);
          }
          _startIndex += parsed.length;
          if (parsed.length < 12) _hasMore = false;
        });

        if (reset && _selectedCategory == 'الكل' && parsed.isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            kCacheArticlesKey,
            jsonEncode(_articles.map((e) => e.toJson()).toList()),
          );
        }
      }
    } catch (_) {} finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchSitePages() async {
    try {
      final res = await http
          .get(Uri.parse('$kSiteUrl/feeds/pages/default?alt=json&max-results=25'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final feed = (data['feed'] as Map<String, dynamic>?) ?? {};
        final entries = (feed['entry'] as List<dynamic>?) ?? [];

        final pages = entries.map<ArabSamaSitePage>((raw) {
          final e = raw as Map<String, dynamic>;
          final title = e['title']?['\$t']?.toString() ?? '';
          final html = e['content']?['\$t']?.toString() ?? '';
          final links = (e['link'] as List<dynamic>?) ?? [];
          String pageUrl = kSiteUrl;
          for (final l in links) {
            final lm = l as Map<String, dynamic>;
            if (lm['rel'] == 'alternate' && lm['href'] != null) {
              pageUrl = lm['href'].toString();
              break;
            }
          }
          return ArabSamaSitePage(title: title, url: pageUrl, html: html);
        }).where((p) => p.title.isNotEmpty).toList();

        if (mounted) setState(() => _sitePages = pages);
      }
    } catch (_) {}
  }

  List<ArabSamaArticle> get _visibleArticles {
    if (_searchQuery.trim().isEmpty) return _articles;
    final q = _searchQuery.trim().toLowerCase();
    return _articles
        .where(
          (a) =>
              a.title.toLowerCase().contains(q) ||
              a.category.toLowerCase().contains(q),
        )
        .toList();
  }

  void _openArticle(ArabSamaArticle article) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ArticleDetailScreen(
          article: article,
          isBookmarked: _isBookmarked(article),
          onToggleBookmark: () => _toggleBookmark(article),
          slotEnabled: _slotEnabled,
          slotUnits: _slotUnits,
        ),
      ),
    );
  }

  void _openAdminSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 18,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'لوحة التحكم بالإعلانات (6 أماكن)',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      ..._slotEnabled.keys.map((slotKey) {
                        return SwitchListTile(
                          title: Text(slotKey),
                          subtitle: Text(_slotUnits[slotKey] ?? kTestBannerAdUnitId),
                          value: _slotEnabled[slotKey] ?? true,
                          onChanged: (val) async {
                            setModalState(() => _slotEnabled[slotKey] = val);
                            setState(() {});
                            await _saveAdminConfig();
                          },
                        );
                      }),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFFD91E4A),
          foregroundColor: Colors.white,
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ArabSama.org',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              Text(
                'عالم الأنمي والمانجا والثقافة اليابانية',
                style: TextStyle(fontSize: 11.5, color: Colors.white70),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.admin_panel_settings_outlined),
              onPressed: _openAdminSheet,
            ),
            IconButton(
              icon: const Icon(Icons.brightness_6_rounded),
              onPressed: widget.onToggleTheme,
            ),
          ],
        ),
        drawer: _buildDrawer(),
        body: Column(
          children: [
            if (_slotEnabled['top_header'] ?? true)
              _InlineBannerAd(
                adUnitId: _slotUnits['top_header'] ?? kTestBannerAdUnitId,
                size: AdSize.banner,
              ),
            Expanded(child: _buildCurrentTab()),
            if (_slotEnabled['sticky_footer'] ?? true)
              _InlineBannerAd(
                adUnitId: _slotUnits['sticky_footer'] ?? kTestBannerAdUnitId,
                size: AdSize.banner,
              ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _bottomIndex,
          onDestinationSelected: (idx) => setState(() => _bottomIndex = idx),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'الرئيسية',
            ),
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'الأقسام',
            ),
            NavigationDestination(
              icon: Icon(Icons.bookmark_border_rounded),
              selectedIcon: Icon(Icons.bookmark_rounded),
              label: 'المحفوظات',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      child: ListView(
        children: [
          const DrawerHeader(
            decoration: BoxDecoration(color: Color(0xFFD91E4A)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'ArabSama.org',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'عرب سما — أنمي، مانجا، مانهوا ومراجعات',
                  style: TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.home_rounded),
            title: const Text('الرئيسية'),
            onTap: () {
              Navigator.pop(context);
              setState(() {
                _selectedCategory = 'الكل';
                _bottomIndex = 0;
              });
              _fetchArticles(reset: true);
            },
          ),
          ListTile(
            leading: const Icon(Icons.public_rounded),
            title: const Text('فتح الموقع الرسمي'),
            onTap: () async {
              Navigator.pop(context);
              await launchUrl(
                Uri.parse(kSiteUrl),
                mode: LaunchMode.externalApplication,
              );
            },
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              'صفحات الموقع',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          ..._sitePages.map(
            (page) => ListTile(
              leading: const Icon(Icons.article_outlined),
              title: Text(page.title),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Directionality(
                      textDirection: TextDirection.rtl,
                      child: Scaffold(
                        appBar: AppBar(title: Text(page.title)),
                        body: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _htmlToPlainText(page.html),
                                style: const TextStyle(fontSize: 16, height: 1.75),
                              ),
                              const SizedBox(height: 20),
                              OutlinedButton.icon(
                                onPressed: () => launchUrl(
                                  Uri.parse(page.url),
                                  mode: LaunchMode.externalApplication,
                                ),
                                icon: const Icon(Icons.open_in_browser_rounded),
                                label: const Text('عرض الصفحة كاملة في المتصفح'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTab() {
    if (_bottomIndex == 1) return _buildCategoriesTab();
    if (_bottomIndex == 2) return _buildSavedTab();
    return _buildHomeFeedTab();
  }

  Widget _buildHomeFeedTab() {
    final items = _visibleArticles;
    final chipNames = ['الكل', ...kCategorySpecs.map((c) => c.name)];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'ابحث في مقالات وأخبار ArabSama.org...',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: chipNames.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final cat = chipNames[i];
              final selected = _selectedCategory == cat;
              return ChoiceChip(
                label: Text(cat),
                selected: selected,
                onSelected: (_) {
                  setState(() => _selectedCategory = cat);
                  _fetchArticles(reset: true);
                },
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _isLoading && items.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: () => _fetchArticles(reset: true),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: items.length + 1,
                    itemBuilder: (context, index) {
                      if (index == items.length) {
                        if (!_hasMore) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: Text('تم عرض جميع المقالات')),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : () => _fetchArticles(reset: false),
                            child: Text(_isLoading ? 'جاري التحميل...' : 'تحميل المزيد'),
                          ),
                        );
                      }

                      final article = items[index];
                      final showInFeedAd =
                          (_slotEnabled['in_feed_list'] ?? true) && (index + 1) % 4 == 0;

                      return Column(
                        children: [
                          _buildArticleCard(article),
                          if (showInFeedAd)
                            _InlineBannerAd(
                              adUnitId: _slotUnits['in_feed_list'] ?? kTestBannerAdUnitId,
                              size: AdSize.mediumRectangle,
                            ),
                        ],
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildCategoriesTab() {
    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 1.32,
      ),
      itemCount: kCategorySpecs.length,
      itemBuilder: (context, index) {
        final cat = kCategorySpecs[index];
        return InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            setState(() {
              _selectedCategory = cat.name;
              _bottomIndex = 0;
            });
            _fetchArticles(reset: true);
          },
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                colors: cat.gradient,
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              boxShadow: [
                BoxShadow(
                  color: cat.gradient.first.withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  left: -10,
                  bottom: -10,
                  child: Icon(
                    cat.icon,
                    size: 74,
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(cat.icon, color: Colors.white, size: 22),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cat.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            cat.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSavedTab() {
    if (_savedArticles.isEmpty) {
      return const Center(child: Text('لا توجد مقالات محفوظة بعد'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _savedArticles.length,
      itemBuilder: (context, index) => _buildArticleCard(_savedArticles[index]),
    );
  }

  Widget _buildArticleCard(ArabSamaArticle article) {
    final saved = _isBookmarked(article);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: () => _openArticle(article),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Image.network(
              article.imageUrl,
              width: double.infinity,
              height: 210,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.high,
              errorBuilder: (_, __, ___) => const SizedBox(
                height: 150,
                child: Center(child: Icon(Icons.image_not_supported)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        article.category,
                        style: const TextStyle(
                          color: Color(0xFFD91E4A),
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                        ),
                        onPressed: () => _toggleBookmark(article),
                      ),
                    ],
                  ),
                  Text(
                    article.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${article.author} • ${article.published}',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArticleDetailScreen extends StatelessWidget {
  final ArabSamaArticle article;
  final bool isBookmarked;
  final VoidCallback onToggleBookmark;
  final Map<String, bool> slotEnabled;
  final Map<String, String> slotUnits;

  const _ArticleDetailScreen({
    required this.article,
    required this.isBookmarked,
    required this.onToggleBookmark,
    required this.slotEnabled,
    required this.slotUnits,
  });

  List<String> _splitParagraphsForMidAd(String plainText) {
    final paras = plainText
        .split('\n\n')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    if (paras.length >= 4) {
      return [
        paras.sublist(0, 3).join('\n\n'),
        paras.sublist(3).join('\n\n'),
      ];
    }
    return [plainText, ''];
  }

  @override
  Widget build(BuildContext context) {
    final plainText = _htmlToPlainText(article.contentHtml);
    final parts = _splitParagraphsForMidAd(plainText);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(article.title),
          actions: [
            IconButton(
              icon: Icon(
                isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              ),
              onPressed: onToggleBookmark,
            ),
            IconButton(
              icon: const Icon(Icons.share_rounded),
              onPressed: () => Share.share('${article.title}\n${article.url}'),
            ),
            IconButton(
              icon: const Icon(Icons.open_in_browser_rounded),
              onPressed: () => launchUrl(
                Uri.parse(article.url),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  article.imageUrl,
                  width: double.infinity,
                  height: 220,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  filterQuality: FilterQuality.high,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                article.title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${article.author} • ${article.published}',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
              if (slotEnabled['article_top'] ?? true)
                _InlineBannerAd(
                  adUnitId: slotUnits['article_top'] ?? kTestBannerAdUnitId,
                  size: AdSize.banner,
                ),
              const SizedBox(height: 10),
              Text(
                parts[0],
                style: const TextStyle(fontSize: 16.5, height: 1.75),
              ),
              if (parts[1].isNotEmpty && (slotEnabled['article_mid'] ?? true))
                _InlineBannerAd(
                  adUnitId: slotUnits['article_mid'] ?? kTestBannerAdUnitId,
                  size: AdSize.mediumRectangle,
                ),
              if (parts[1].isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  parts[1],
                  style: const TextStyle(fontSize: 16.5, height: 1.75),
                ),
              ],
              if (slotEnabled['article_bottom'] ?? true)
                _InlineBannerAd(
                  adUnitId: slotUnits['article_bottom'] ?? kTestBannerAdUnitId,
                  size: AdSize.banner,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineBannerAd extends StatefulWidget {
  final String adUnitId;
  final AdSize size;

  const _InlineBannerAd({required this.adUnitId, required this.size});

  @override
  State<_InlineBannerAd> createState() => _InlineBannerAdState();
}

class _InlineBannerAdState extends State<_InlineBannerAd> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    if (widget.adUnitId.isEmpty) return;
    _ad = BannerAd(
      adUnitId: widget.adUnitId,
      size: widget.size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _ad == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      alignment: Alignment.center,
      width: _ad!.size.width.toDouble(),
      height: _ad!.size.height.toDouble(),
      child: AdWidget(ad: _ad!),
    );
  }
}
