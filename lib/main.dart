import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const String kSiteUrl = 'https://www.arabsama.org';
const String kCacheArticlesKey = 'arabsama_cached_articles_v1';
const String kSavedArticlesKey = 'arabsama_saved_articles_v1';
const String kThemeModeKey = 'arabsama_theme_mode_v1';
const String kAdminConfigKey = 'arabsama_admin_config_v1';

const List<String> kOfficialCategories = [
  'الكل',
  'أنمي',
  'الثقافة اليابانية',
  'المكتبة',
  'مانجا',
  'مقالات عن المانها',
  'مقالات عن المانهوا',
  'مراجعات',
  'منوعات',
];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ArabSamaApp());
}

class AdminConfig {
  final bool adsEnabled;
  final String adFormat;
  final String adBadge;
  final String adTitle;
  final String adUrl;
  final bool maintenanceMode;
  final String maintenanceMessage;
  final String announcementText;
  final String featuredCategory;
  final int pageSize;
  final String adminPin;

  AdminConfig({
    required this.adsEnabled,
    required this.adFormat,
    required this.adBadge,
    required this.adTitle,
    required this.adUrl,
    required this.maintenanceMode,
    required this.maintenanceMessage,
    required this.announcementText,
    required this.featuredCategory,
    required this.pageSize,
    required this.adminPin,
  });

  factory AdminConfig.defaults() => AdminConfig(
        adsEnabled: true,
        adFormat: 'banner',
        adBadge: 'إعلان ممول',
        adTitle: 'اكتشف أحدث مراجعات الأنمي والمانجا على ArabSama.org',
        adUrl: kSiteUrl,
        maintenanceMode: false,
        maintenanceMessage: 'التطبيق قيد الصيانة السريعة حالياً، سنعود قريباً.',
        announcementText: '',
        featuredCategory: 'الكل',
        pageSize: 20,
        adminPin: '2026',
      );

  factory AdminConfig.fromMap(Map m) {
    final def = AdminConfig.defaults();
    var parsedPageSize = int.tryParse((m['pageSize'] ?? def.pageSize).toString()) ?? def.pageSize;
    if (parsedPageSize < 5) parsedPageSize = 5;
    if (parsedPageSize > 50) parsedPageSize = 50;

    final rawCat = (m['featuredCategory'] ?? def.featuredCategory).toString();
    final safeCat = kOfficialCategories.contains(rawCat) ? rawCat : def.featuredCategory;

    final rawFormat = (m['adFormat'] ?? def.adFormat).toString();
    final safeFormat = (rawFormat == 'banner' || rawFormat == 'card') ? rawFormat : def.adFormat;

    final rawPin = (m['adminPin'] ?? def.adminPin).toString().trim();

    return AdminConfig(
      adsEnabled: m['adsEnabled'] == true || m['adsEnabled'] == 'true',
      adFormat: safeFormat,
      adBadge: (m['adBadge'] ?? def.adBadge).toString(),
      adTitle: (m['adTitle'] ?? def.adTitle).toString(),
      adUrl: (m['adUrl'] ?? def.adUrl).toString(),
      maintenanceMode: m['maintenanceMode'] == true || m['maintenanceMode'] == 'true',
      maintenanceMessage: (m['maintenanceMessage'] ?? def.maintenanceMessage).toString(),
      announcementText: (m['announcementText'] ?? def.announcementText).toString(),
      featuredCategory: safeCat,
      pageSize: parsedPageSize,
      adminPin: rawPin.isEmpty ? def.adminPin : rawPin,
    );
  }

  Map<String, dynamic> toMap() => {
        'adsEnabled': adsEnabled,
        'adFormat': adFormat,
        'adBadge': adBadge,
        'adTitle': adTitle,
        'adUrl': adUrl,
        'maintenanceMode': maintenanceMode,
        'maintenanceMessage': maintenanceMessage,
        'announcementText': announcementText,
        'featuredCategory': featuredCategory,
        'pageSize': pageSize,
        'adminPin': adminPin,
      };
}

class Article {
  final String id;
  final String title;
  final String url;
  final String image;
  final String category;
  final String published;
  final String plainText;
  final int commentsCount;

  Article({
    required this.id,
    required this.title,
    required this.url,
    required this.image,
    required this.category,
    required this.published,
    required this.plainText,
    required this.commentsCount,
  });

  factory Article.fromBloggerJson(Map entry) {
    final idNode = entry['id'];
    final idRaw = idNode is Map ? (idNode['\$t'] ?? '').toString() : '';
    final postMatch = RegExp(r'post-(\d+)').firstMatch(idRaw);
    final postId = postMatch != null ? postMatch.group(1)! : idRaw;

    final titleNode = entry['title'];
    final rawTitle = titleNode is Map ? (titleNode['\$t'] ?? 'بدون عنوان').toString() : 'بدون عنوان';
    final title = rawTitle.trim().isEmpty ? 'بدون عنوان' : rawTitle.trim();

    final contentNode = entry['content'];
    final summaryNode = entry['summary'];
    var rawHtml = '';
    if (contentNode is Map && contentNode['\$t'] != null) {
      rawHtml = contentNode['\$t'].toString();
    } else if (summaryNode is Map && summaryNode['\$t'] != null) {
      rawHtml = summaryNode['\$t'].toString();
    }

    var link = kSiteUrl;
    final links = entry['link'];
    if (links is List) {
      for (final l in links) {
        if (l is Map && l['rel'] == 'alternate' && l['href'] != null) {
          link = l['href'].toString();
          break;
        }
      }
    }

    var img = '';
    final thumbNode = entry['media\$thumbnail'];
    if (thumbNode is Map && thumbNode['url'] != null) {
      img = thumbNode['url'].toString();
    }
    if (img.isEmpty) {
      final imgMatch = RegExp('src=["\']([^"\']+)["\']', caseSensitive: false).firstMatch(rawHtml);
      if (imgMatch != null && imgMatch.groupCount >= 1) {
        img = imgMatch.group(1) ?? '';
      }
    }
    if (img.isEmpty) {
      img = 'https://images.unsplash.com/photo-1578632767115-351597cf2477?w=1200&q=80';
    } else {
      img = img
          .replaceAll('/s72-c/', '/s1600/')
          .replaceAll('/s72/', '/s1600/')
          .replaceAll('/w72-h72-p-k-no-nu/', '/s1600/');
    }

    var category = 'أنمي';
    final cats = entry['category'];
    if (cats is List) {
      final terms = [];
      for (final c in cats) {
        if (c is Map && c['term'] != null) {
          final termStr = c['term'].toString();
          if (termStr.isNotEmpty) {
            terms.add(termStr);
          }
        }
      }
      var foundOfficial = '';
      for (final t in terms) {
        if (kOfficialCategories.contains(t) && t != 'الكل') {
          foundOfficial = t.toString();
          break;
        }
      }
      if (foundOfficial.isNotEmpty) {
        category = foundOfficial;
      } else if (terms.isNotEmpty) {
        category = terms.first.toString();
      }
    }

    final pubNode = entry['published'];
    final published = pubNode is Map ? (pubNode['\$t'] ?? '').toString() : '';
    final shortDate = published.length >= 10 ? published.substring(0, 10) : 'حديثاً';

    final thrNode = entry['thr\$total'];
    final commentsCount = thrNode is Map ? (int.tryParse((thrNode['\$t'] ?? '0').toString()) ?? 0) : 0;

    final cleanText = rawHtml
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return Article(
      id: postId,
      title: title,
      url: link,
      image: img,
      category: category,
      published: shortDate,
      plainText: cleanText.isEmpty ? 'اضغط على فتح في الموقع لقراءة المقال كاملاً.' : cleanText,
      commentsCount: commentsCount,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'url': url,
        'image': image,
        'category': category,
        'published': published,
        'plainText': plainText,
        'commentsCount': commentsCount,
      };

  factory Article.fromMap(Map m) => Article(
        id: (m['id'] ?? '').toString(),
        title: (m['title'] ?? '').toString(),
        url: (m['url'] ?? kSiteUrl).toString(),
        image: (m['image'] ?? '').toString(),
        category: (m['category'] ?? 'أنمي').toString(),
        published: (m['published'] ?? '').toString(),
        plainText: (m['plainText'] ?? '').toString(),
        commentsCount: int.tryParse((m['commentsCount'] ?? '0').toString()) ?? 0,
      );
}

class ArabSamaApp extends StatefulWidget {
  const ArabSamaApp({super.key});

  @override
  State<ArabSamaApp> createState() => _ArabSamaAppState();
}

class _ArabSamaAppState extends State<ArabSamaApp> {
  ThemeMode _themeMode = ThemeMode.light;

  @override
  void initState() {
    super.initState();
    _loadSavedTheme();
  }

  Future<void> _loadSavedTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(kThemeModeKey);
    if (saved == 'dark' && mounted) {
      setState(() => _themeMode = ThemeMode.dark);
    }
  }

  Future<void> _toggleTheme() async {
    final next = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    setState(() => _themeMode = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kThemeModeKey, next == ThemeMode.dark ? 'dark' : 'light');
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ArabSama.org',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE11D48),
          primary: const Color(0xFFE11D48),
          surface: const Color(0xFFFFFFFF),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF1F5F9),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE11D48),
          primary: const Color(0xFFF43F5E),
          surface: const Color(0xFF111827),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF090D16),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: HomeScreen(
          isDark: _themeMode == ThemeMode.dark,
          onToggleTheme: _toggleTheme,
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleTheme;

  const HomeScreen({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<Article> _articles = [];
  final Set<String> _savedIds = {};
  List<Article> _savedArticles = [];
  AdminConfig _adminConfig = AdminConfig.defaults();
  String _selectedCategory = 'الكل';
  String _searchQuery = '';
  int _startIndex = 1;
  bool _isLoading = false;
  bool _hasMore = true;
  int _navIndex = 0;

  @override
  void initState() {
    super.initState();
    _initAppData();
  }

  Future<void> _initAppData() async {
    await _loadAdminConfig();
    await _loadBookmarks();
    await _restoreCachedArticlesAndFetch();
  }

  Future<void> _loadAdminConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kAdminConfigKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final loaded = AdminConfig.fromMap(decoded);
          if (mounted) {
            setState(() {
              _adminConfig = loaded;
              _selectedCategory = loaded.featuredCategory;
            });
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _saveAdminConfig(AdminConfig updated) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kAdminConfigKey, jsonEncode(updated.toMap()));
    if (mounted) {
      setState(() {
        _adminConfig = updated;
        _selectedCategory = updated.featuredCategory;
      });
    }
    await _fetchArticles(reset: true);
  }

  Future<void> _openAdminLoginOrDashboard() async {
    final pinController = TextEditingController();
    final unlocked = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('لوحة تحكم المدير (Admin)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('أدخل رمز PIN للوصول إلى إعدادات الإعلانات والتحكم الكامل بالتطبيق:'),
              const SizedBox(height: 10),
              TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'رمز PIN الافتراضي: 2026',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (pinController.text.trim() == _adminConfig.adminPin) {
                  Navigator.pop(ctx, true);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('رمز PIN غير صحيح')),
                  );
                }
              },
              child: const Text('دخول'),
            ),
          ],
        ),
      ),
    );

    if (unlocked == true && mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Directionality(
            textDirection: TextDirection.rtl,
            child: AdminDashboardScreen(
              config: _adminConfig,
              onSave: _saveAdminConfig,
              onClearCache: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.remove(kCacheArticlesKey);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم مسح ذاكرة التخزين المؤقت للمقالات.')),
                  );
                }
              },
            ),
          ),
        ),
      );
    }
  }

  Future<void> _restoreCachedArticlesAndFetch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawCache = prefs.getStringList(kCacheArticlesKey) ?? [];
      if (rawCache.isNotEmpty && _selectedCategory == 'الكل') {
        final restored = <Article>[];
        for (final item in rawCache) {
          final decoded = jsonDecode(item);
          if (decoded is Map) {
            restored.add(Article.fromMap(decoded));
          }
        }
        if (restored.isNotEmpty && mounted) {
          setState(() {
            _articles.clear();
            _articles.addAll(restored);
          });
        }
      }
    } catch (_) {}
    await _fetchArticles(reset: true);
  }

  Future<void> _cacheArticles() async {
    if (_selectedCategory != 'الكل' || _articles.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final slice = _articles.take(30).map((a) => jsonEncode(a.toMap())).toList();
      await prefs.setStringList(kCacheArticlesKey, slice);
    } catch (_) {}
  }

  Future<void> _loadBookmarks() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(kSavedArticlesKey) ?? [];
    final ids = <String>{};
    final cached = <Article>[];
    for (final item in list) {
      try {
        final decoded = jsonDecode(item);
        if (decoded is Map) {
          final art = Article.fromMap(decoded);
          ids.add(art.id);
          cached.add(art);
        }
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _savedIds
          ..clear()
          ..addAll(ids);
        _savedArticles = cached;
      });
    }
  }

  Future<void> _toggleBookmark(Article article) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      if (_savedIds.contains(article.id)) {
        _savedIds.remove(article.id);
        _savedArticles.removeWhere((a) => a.id == article.id);
      } else {
        _savedIds.add(article.id);
        _savedArticles.insert(0, article);
      }
    });
    await prefs.setStringList(
      kSavedArticlesKey,
      _savedArticles.map((a) => jsonEncode(a.toMap())).toList(),
    );
  }

  Future<void> _fetchArticles({required bool reset}) async {
    if (_isLoading) return;
    final currentPageSize = _adminConfig.pageSize;
    setState(() {
      _isLoading = true;
      if (reset) {
        _startIndex = 1;
        _hasMore = true;
      }
    });

    final labelSegment =
        _selectedCategory == 'الكل' ? '' : '/-/${Uri.encodeComponent(_selectedCategory)}';
    final uri = Uri.parse(
      '$kSiteUrl/feeds/posts/default$labelSegment?alt=json&start-index=$_startIndex&max-results=$currentPageSize',
    );

    try {
      final resp = await http.get(uri).timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final feedNode = data is Map ? data['feed'] : null;
        final rawEntries = (feedNode is Map && feedNode['entry'] is List)
            ? feedNode['entry'] as List
            : [];
        final parsed = <Article>[];
        for (final entry in rawEntries) {
          if (entry is Map) {
            parsed.add(Article.fromBloggerJson(entry));
          }
        }

        setState(() {
          if (reset) _articles.clear();
          final existingUrls = _articles.map((e) => e.url).toSet();
          for (final item in parsed) {
            if (!existingUrls.contains(item.url)) {
              _articles.add(item);
            }
          }
          _startIndex += currentPageSize;
          _hasMore = parsed.length >= currentPageSize;
        });
        await _cacheArticles();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحديث الخلاصة الآن، تحقق من الاتصال بالإنترنت.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _selectCategory(String cat) {
    setState(() {
      _selectedCategory = cat;
      _navIndex = 0;
    });
    _fetchArticles(reset: true);
  }

  List<Article> get _visibleArticles {
    final source = _navIndex == 2 ? _savedArticles : _articles;
    if (_searchQuery.trim().isEmpty) return source;
    final q = _searchQuery.trim().toLowerCase();
    return source
        .where((a) =>
            a.title.toLowerCase().contains(q) || a.category.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _openArticle(Article article) async {
    final saved = _savedIds.contains(article.id);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Directionality(
          textDirection: TextDirection.rtl,
          child: ArticleDetailScreen(
            article: article,
            isSaved: saved,
            adminConfig: _adminConfig,
            onToggleSave: () => _toggleBookmark(article),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _buildControlledAdWidget(Color cardColor, Color borderColor, Color crimson) {
    if (!_adminConfig.adsEnabled) return const SizedBox.shrink();

    final targetUri = Uri.tryParse(_adminConfig.adUrl.trim().isEmpty ? kSiteUrl : _adminConfig.adUrl.trim()) ??
        Uri.parse(kSiteUrl);

    if (_adminConfig.adFormat == 'card') {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: crimson.withValues(alpha: 0.45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: crimson.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _adminConfig.adBadge,
                    style: TextStyle(color: crimson, fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ),
                const Spacer(),
                const Icon(Icons.campaign_outlined, size: 18),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _adminConfig.adTitle,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: crimson, foregroundColor: Colors.white),
                onPressed: () => launchUrl(targetUri, mode: LaunchMode.externalApplication),
                child: const Text('زيارة الرابط'),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: InkWell(
        onTap: () => launchUrl(targetUri, mode: LaunchMode.externalApplication),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: crimson,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _adminConfig.adBadge,
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _adminConfig.adTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
            ),
            const Icon(Icons.open_in_new, size: 18),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _visibleArticles;
    final cardColor = widget.isDark ? const Color(0xFF111827) : const Color(0xFFFFFFFF);
    final borderColor = widget.isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0);
    const crimson = Color(0xFFE11D48);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: crimson,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'AS',
                style: TextStyle(
                  color: crimson,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ArabSama.org',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
                ),
                Text(
                  'عالم الأنمي والمانجا والثقافة اليابانية',
                  style: TextStyle(fontSize: 10, color: Color(0xFFFFE4E6)),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'لوحة تحكم المدير',
            icon: const Icon(Icons.admin_panel_settings),
            onPressed: _openAdminLoginOrDashboard,
          ),
          IconButton(
            tooltip: 'تبديل المظهر',
            icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: widget.onToggleTheme,
          ),
          IconButton(
            tooltip: 'زيارة الموقع',
            icon: const Icon(Icons.public),
            onPressed: () => launchUrl(Uri.parse(kSiteUrl), mode: LaunchMode.externalApplication),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_adminConfig.maintenanceMode)
            Container(
              width: double.infinity,
              color: const Color(0xFFF59E0B),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.construction, color: Colors.black, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _adminConfig.maintenanceMessage,
                      style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          if (_adminConfig.announcementText.trim().isNotEmpty)
            Container(
              width: double.infinity,
              color: crimson.withValues(alpha: 0.14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                _adminConfig.announcementText.trim(),
                style: TextStyle(color: crimson, fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ),
          Container(
            color: cardColor,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'ابحث في مقالات وأخبار ArabSama.org...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: widget.isDark ? const Color(0xFF090D16) : const Color(0xFFF1F5F9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val),
                ),
                if (_navIndex == 0) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: kOfficialCategories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final cat = kOfficialCategories[idx];
                        final selected = cat == _selectedCategory;
                        return InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _selectCategory(cat),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: selected ? crimson : Colors.transparent,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: selected ? crimson : borderColor),
                            ),
                            child: Center(
                              child: Text(
                                cat,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: selected ? Colors.white : null,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _navIndex == 1
                ? GridView.builder(
                    padding: const EdgeInsets.all(14),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.35,
                    ),
                    itemCount: kOfficialCategories.length - 1,
                    itemBuilder: (context, idx) {
                      final cat = kOfficialCategories[idx + 1];
                      return Container(
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _selectCategory(cat),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: crimson.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'قسم',
                                  style: TextStyle(
                                    color: crimson,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                cat,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  )
                : RefreshIndicator(
                    onRefresh: () => _fetchArticles(reset: true),
                    child: items.isEmpty && !_isLoading
                        ? const Center(child: Text('لا توجد مقالات لعرضها حالياً.'))
                        : ListView.builder(
                            padding: const EdgeInsets.all(14),
                            itemCount: items.length + (_navIndex == 0 && _hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= items.length) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: crimson,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: _isLoading ? null : () => _fetchArticles(reset: false),
                                    child: Text(_isLoading ? 'جاري التحميل...' : 'إظهار المزيد من المقالات'),
                                  ),
                                );
                              }

                              final article = items[index];
                              final saved = _savedIds.contains(article.id);
                              final isLeadStory = index == 0 && _navIndex == 0 && _searchQuery.trim().isEmpty;

                              final articleCard = isLeadStory
                                  ? Container(
                                      margin: const EdgeInsets.only(bottom: 14),
                                      decoration: BoxDecoration(
                                        color: cardColor,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: () => _openArticle(article),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            ClipRRect(
                                              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                                              child: Image.network(
                                                article.image,
                                                height: 195,
                                                width: double.infinity,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) => const SizedBox(
                                                  height: 160,
                                                  child: Center(child: Icon(Icons.broken_image)),
                                                ),
                                              ),
                                            ),
                                            Padding(
                                              padding: const EdgeInsets.all(14),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                        decoration: BoxDecoration(
                                                          color: crimson,
                                                          borderRadius: BorderRadius.circular(6),
                                                        ),
                                                        child: Text(
                                                          article.category,
                                                          style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 11,
                                                            fontWeight: FontWeight.w800,
                                                          ),
                                                        ),
                                                      ),
                                                      const Spacer(),
                                                      Text(
                                                        '${article.published} • 💬 ${article.commentsCount}',
                                                        style: Theme.of(context).textTheme.bodySmall,
                                                      ),
                                                      IconButton(
                                                        visualDensity: VisualDensity.compact,
                                                        icon: Icon(
                                                          saved ? Icons.bookmark : Icons.bookmark_border,
                                                          color: saved ? crimson : null,
                                                        ),
                                                        onPressed: () => _toggleBookmark(article),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    article.title,
                                                    style: const TextStyle(
                                                      fontSize: 18,
                                                      fontWeight: FontWeight.w900,
                                                      height: 1.35,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  : Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      decoration: BoxDecoration(
                                        color: cardColor,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () => _openArticle(article),
                                        child: Row(
                                          children: [
                                            ClipRRect(
                                              borderRadius: const BorderRadius.horizontal(right: Radius.circular(14)),
                                              child: Image.network(
                                                article.image,
                                                width: 114,
                                                height: 96,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) => const SizedBox(
                                                  width: 114,
                                                  height: 96,
                                                  child: Center(child: Icon(Icons.broken_image)),
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: crimson.withValues(alpha: 0.12),
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        article.category,
                                                        style: const TextStyle(
                                                          fontSize: 10,
                                                          fontWeight: FontWeight.w800,
                                                          color: crimson,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 5),
                                                    Text(
                                                      article.title,
                                                      maxLines: 2,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 14,
                                                        fontWeight: FontWeight.w800,
                                                        height: 1.3,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      '${article.published} • 💬 ${article.commentsCount}',
                                                      style: Theme.of(context).textTheme.bodySmall,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              icon: Icon(
                                                saved ? Icons.bookmark : Icons.bookmark_border,
                                                color: saved ? crimson : null,
                                              ),
                                              onPressed: () => _toggleBookmark(article),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );

                              if (_adminConfig.adsEnabled && index == 2) {
                                return Column(
                                  children: [
                                    articleCard,
                                    _buildControlledAdWidget(cardColor, borderColor, crimson),
                                  ],
                                );
                              }
                              return articleCard;
                            },
                          ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        indicatorColor: crimson.withValues(alpha: 0.16),
        onDestinationSelected: (idx) => setState(() => _navIndex = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: 'الأقسام'),
          NavigationDestination(icon: Icon(Icons.bookmark_border), selectedIcon: Icon(Icons.bookmark), label: 'المحفوظات'),
        ],
      ),
    );
  }
}

class AdminDashboardScreen extends StatefulWidget {
  final AdminConfig config;
  final Function(AdminConfig) onSave;
  final Future<void> Function() onClearCache;

  const AdminDashboardScreen({
    super.key,
    required this.config,
    required this.onSave,
    required this.onClearCache,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late bool _adsEnabled;
  late String _adFormat;
  late TextEditingController _adBadgeController;
  late TextEditingController _adTitleController;
  late TextEditingController _adUrlController;
  late bool _maintenanceMode;
  late TextEditingController _maintenanceMsgController;
  late TextEditingController _announcementController;
  late String _featuredCategory;
  late int _pageSize;
  late TextEditingController _pinController;

  @override
  void initState() {
    super.initState();
    _adsEnabled = widget.config.adsEnabled;
    _adFormat = widget.config.adFormat;
    _adBadgeController = TextEditingController(text: widget.config.adBadge);
    _adTitleController = TextEditingController(text: widget.config.adTitle);
    _adUrlController = TextEditingController(text: widget.config.adUrl);
    _maintenanceMode = widget.config.maintenanceMode;
    _maintenanceMsgController = TextEditingController(text: widget.config.maintenanceMessage);
    _announcementController = TextEditingController(text: widget.config.announcementText);
    _featuredCategory = widget.config.featuredCategory;
    _pageSize = widget.config.pageSize;
    _pinController = TextEditingController(text: widget.config.adminPin);
  }

  @override
  void dispose() {
    _adBadgeController.dispose();
    _adTitleController.dispose();
    _adUrlController.dispose();
    _maintenanceMsgController.dispose();
    _announcementController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final newPin = _pinController.text.trim().isEmpty ? widget.config.adminPin : _pinController.text.trim();
    final updated = AdminConfig(
      adsEnabled: _adsEnabled,
      adFormat: _adFormat,
      adBadge: _adBadgeController.text.trim().isEmpty ? 'إعلان ممول' : _adBadgeController.text.trim(),
      adTitle: _adTitleController.text.trim().isEmpty ? 'ArabSama.org' : _adTitleController.text.trim(),
      adUrl: _adUrlController.text.trim().isEmpty ? kSiteUrl : _adUrlController.text.trim(),
      maintenanceMode: _maintenanceMode,
      maintenanceMessage: _maintenanceMsgController.text.trim(),
      announcementText: _announcementController.text.trim(),
      featuredCategory: _featuredCategory,
      pageSize: _pageSize,
      adminPin: newPin,
    );
    await widget.onSave(updated);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ جميع إعدادات لوحة التحكم بنجاح.')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    const crimson = Color(0xFFE11D48);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: crimson,
        foregroundColor: Colors.white,
        title: const Text('لوحة تحكم المدير', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('إدارة الإعلانات (Ads)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تفعيل الإعلانات في التطبيق'),
                    value: _adsEnabled,
                    onChanged: (v) => setState(() => _adsEnabled = v),
                  ),
                  DropdownButtonFormField<String>(
                    value: _adFormat,
                    decoration: const InputDecoration(labelText: 'شكل الإعلان', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'banner', child: Text('شريط إعلاني (Banner)')),
                      DropdownMenuItem(value: 'card', child: Text('بطاقة إعلانية كاملة (Card)')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _adFormat = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _adBadgeController,
                    decoration: const InputDecoration(labelText: 'شارة الإعلان', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _adTitleController,
                    decoration: const InputDecoration(labelText: 'نص الإعلان', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _adUrlController,
                    decoration: const InputDecoration(labelText: 'رابط الإعلان (URL)', border: OutlineInputBorder()),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('إدارة التطبيق والمحتوى', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('وضع الصيانة (Maintenance Mode)'),
                    value: _maintenanceMode,
                    onChanged: (v) => setState(() => _maintenanceMode = v),
                  ),
                  TextField(
                    controller: _maintenanceMsgController,
                    decoration: const InputDecoration(labelText: 'رسالة الصيانة', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _announcementController,
                    decoration: const InputDecoration(labelText: 'شريط تنويه عام (اختياري)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _featuredCategory,
                    decoration: const InputDecoration(labelText: 'القسم الافتراضي عند الفتح', border: OutlineInputBorder()),
                    items: kOfficialCategories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _featuredCategory = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    value: _pageSize,
                    decoration: const InputDecoration(labelText: 'عدد المقالات في كل دفعة', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 10, child: Text('10 مقالات')),
                      DropdownMenuItem(value: 20, child: Text('20 مقالاً')),
                      DropdownMenuItem(value: 30, child: Text('30 مقالاً')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _pageSize = v);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('الأمان والذاكرة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _pinController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'رمز PIN للدخول للوحة التحكم', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: widget.onClearCache,
                    icon: const Icon(Icons.delete_sweep),
                    label: const Text('مسح المقالات المخزنة مؤقتاً (Cache)'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: crimson,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
            ),
            onPressed: _handleSave,
            icon: const Icon(Icons.save),
            label: const Text('حفظ وتطبيق جميع التغييرات', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }
}

class ArticleDetailScreen extends StatefulWidget {
  final Article article;
  final bool isSaved;
  final AdminConfig adminConfig;
  final VoidCallback onToggleSave;

  const ArticleDetailScreen({
    super.key,
    required this.article,
    required this.isSaved,
    required this.adminConfig,
    required this.onToggleSave,
  });

  @override
  State<ArticleDetailScreen> createState() => _ArticleDetailScreenState();
}

class _ArticleDetailScreenState extends State<ArticleDetailScreen> {
  late bool _isSaved;
  var _comments = [];
  bool _loadingComments = true;

  @override
  void initState() {
    super.initState();
    _isSaved = widget.isSaved;
    _loadComments();
  }

  void _handleSaveTap() {
    widget.onToggleSave();
    setState(() => _isSaved = !_isSaved);
  }

  Future<void> _loadComments() async {
    if (widget.article.id.isEmpty) {
      setState(() => _loadingComments = false);
      return;
    }
    final uri = Uri.parse(
      '$kSiteUrl/feeds/${widget.article.id}/comments/default?alt=json&max-results=20',
    );
    try {
      final resp = await http.get(uri).timeout(const Duration(seconds: 12));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final feedNode = data is Map ? data['feed'] : null;
        final raw = (feedNode is Map && feedNode['entry'] is List)
            ? feedNode['entry'] as List
            : [];
        final parsed = [];
        for (final c in raw) {
          if (c is Map) {
            var author = 'زائر';
            final authorList = c['author'];
            if (authorList is List && authorList.isNotEmpty && authorList.first is Map) {
              final firstAuthor = authorList.first as Map;
              final nameNode = firstAuthor['name'];
              if (nameNode is Map && nameNode['\$t'] != null) {
                author = nameNode['\$t'].toString();
              }
            }
            final contentNode = c['content'];
            final rawBody = contentNode is Map ? (contentNode['\$t'] ?? '').toString() : '';
            final body = rawBody.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
            if (body.isNotEmpty) {
              parsed.add({'author': author, 'body': body});
            }
          }
        }
        if (mounted) {
          setState(() => _comments = parsed);
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _loadingComments = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const crimson = Color(0xFFE11D48);
    final targetAdUri = Uri.tryParse(
          widget.adminConfig.adUrl.trim().isEmpty ? kSiteUrl : widget.adminConfig.adUrl.trim(),
        ) ??
        Uri.parse(kSiteUrl);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: crimson,
        foregroundColor: Colors.white,
        title: Text(widget.article.category),
        actions: [
          IconButton(
            icon: Icon(_isSaved ? Icons.bookmark : Icons.bookmark_border),
            onPressed: _handleSaveTap,
          ),
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () => Share.share('${widget.article.title}\n${widget.article.url}'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.network(
              widget.article.image,
              height: 225,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: crimson.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                widget.article.category,
                style: const TextStyle(color: crimson, fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            widget.article.title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, height: 1.4),
          ),
          const SizedBox(height: 8),
          Text(
            'تاريخ النشر: ${widget.article.published}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Divider(height: 24),
          Text(
            widget.article.plainText,
            style: const TextStyle(fontSize: 15, height: 1.85),
          ),
          if (widget.adminConfig.adsEnabled) ...[
            const SizedBox(height: 18),
            Card(
              child: ListTile(
                leading: const Icon(Icons.campaign, color: crimson),
                title: Text(widget.adminConfig.adTitle, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(widget.adminConfig.adBadge),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => launchUrl(targetAdUri, mode: LaunchMode.externalApplication),
              ),
            ),
          ],
          const SizedBox(height: 22),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: crimson,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => launchUrl(Uri.parse(widget.article.url), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.open_in_new),
            label: const Text('فتح المقال الأصلي والتعليق في الموقع'),
          ),
          const SizedBox(height: 24),
          const Text(
            'تعليقات القراء من الموقع',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          if (_loadingComments)
            const Center(child: CircularProgressIndicator())
          else if (_comments.isEmpty)
            const Text('لا توجد تعليقات منشورة بعد على هذا المقال.')
          else
            ..._comments.map(
              (c) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text((c['author'] ?? 'زائر').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text((c['body'] ?? '').toString()),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
