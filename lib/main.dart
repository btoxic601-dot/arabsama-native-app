import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const String kSiteUrl = 'https://www.arabsama.org';
const String kBackendBaseUrl = 'https://arabsama.great-site.net';
const String kRemoteConfigUrl = '$kBackendBaseUrl/config.json';

const String kCacheArticlesKey = 'arabsama_reader_cache_v1';
const String kSavedArticlesKey = 'arabsama_reader_saved_v1';
const String kThemeModeKey = 'arabsama_reader_theme_v1';
const String kTestBannerAdUnitId = 'ca-app-pub-3940256099942544/6300978111';

const Color kNewsCoral = Color(0xFFE5391A);
const Color kNewsPeachBg = Color(0xFFFAF1EC);
const Color kNewsNavy = Color(0xFF19223C);

class CategorySpec {
  final String name;
  final String subtitle;
  final Color badgeColor;
  final List<Color> gradient;

  const CategorySpec(this.name, this.subtitle, this.badgeColor, this.gradient);
}

const List<CategorySpec> kDefaultCategories = [
  CategorySpec('أنمي', 'أخبار وتقارير الأنمي', Color(0xFFE5391A), [
    Color(0xFFE5391A),
    Color(0xFF8E24AA),
  ]),
  CategorySpec('مانجا', 'فصول ومراجعات المانجا', Color(0xFF00A884), [
    Color(0xFFFF416C),
    Color(0xFFFF4B2B),
  ]),
  CategorySpec('مقالات عن المانهوا', 'عالم الويبتون الكوري', Color(0xFF0088CC), [
    Color(0xFF00B09B),
    Color(0xFF0984E3),
  ]),
  CategorySpec('مقالات عن المانها', 'أعمال الفنون القتالية', Color(0xFFF39C12), [
    Color(0xFFF7971E),
    Color(0xFFE5391A),
  ]),
  CategorySpec('مراجعات', 'تقييمات ومراجعات شاملة', Color(0xFF8E44AD), [
    Color(0xFF8E2DE2),
    Color(0xFF4A00E0),
  ]),
  CategorySpec('الثقافة اليابانية', 'تقاليد وفنون اليابان', Color(0xFFE84393), [
    Color(0xFFEC008C),
    Color(0xFFFC6767),
  ]),
  CategorySpec('المكتبة', 'توصيات وقوائم مختارة', Color(0xFF16A085), [
    Color(0xFF11998E),
    Color(0xFF2ECC71),
  ]),
  CategorySpec('منوعات', 'مواضيع ترفيهية متنوعة', Color(0xFF2980B9), [
    Color(0xFF396AFC),
    Color(0xFF19223C),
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

String _arabicDateToday() {
  final now = DateTime.now();
  const days = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  const months = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  return '${days[now.weekday - 1]}، ${now.day} ${months[now.month - 1]} ${now.year}';
}

Color _parseHexColor(String? hex, Color fallback) {
  if (hex == null || hex.trim().isEmpty) return fallback;
  final clean = hex.trim().replaceFirst('#', '');
  final full = clean.length == 6 ? 'FF$clean' : clean;
  final val = int.tryParse(full, radix: 16);
  return val != null ? Color(val) : fallback;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ArabSamaReaderApp());
}

class ArabSamaArticle {
  final String id;
  final String title;
  final String url;
  final String contentHtml;
  final String imageUrl;
  final String published;
  final String updated;
  final String author;
  final String category;
  final List<String> tags;
  final int baseViews;

  const ArabSamaArticle({
    required this.id,
    required this.title,
    required this.url,
    required this.contentHtml,
    required this.imageUrl,
    required this.published,
    required this.updated,
    required this.author,
    required this.category,
    this.tags = const [],
    this.baseViews = 120,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
        'contentHtml': contentHtml,
        'imageUrl': imageUrl,
        'published': published,
        'updated': updated,
        'author': author,
        'category': category,
        'tags': tags,
        'baseViews': baseViews,
      };

  factory ArabSamaArticle.fromJson(Map<String, dynamic> json) => ArabSamaArticle(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? 'بدون عنوان',
        url: json['url']?.toString() ?? kSiteUrl,
        contentHtml: json['contentHtml']?.toString() ?? '',
        imageUrl: json['imageUrl']?.toString() ?? '$kSiteUrl/favicon.ico',
        published: json['published']?.toString() ?? '',
        updated: json['updated']?.toString() ?? '',
        author: json['author']?.toString() ?? 'فريق عرب سما',
        category: json['category']?.toString() ?? 'منوعات',
        tags: ((json['tags'] as List<dynamic>?) ?? [])
            .map((e) => e.toString())
            .toList(),
        baseViews: json['baseViews'] as int? ?? 120,
      );
}

class ArabSamaSitePage {
  final String title;
  final String url;
  final String html;
  final String updated;

  const ArabSamaSitePage({
    required this.title,
    required this.url,
    required this.html,
    this.updated = '',
  });
}

class ArticleCommentItem {
  final String author;
  final String text;
  final String date;

  const ArticleCommentItem({
    required this.author,
    required this.text,
    required this.date,
  });

  factory ArticleCommentItem.fromJson(Map<String, dynamic> json) =>
      ArticleCommentItem(
        author: json['author']?.toString() ?? 'قارئ',
        text: json['text']?.toString() ?? '',
        date: json['date']?.toString() ?? '',
      );
}

class ArabSamaReaderApp extends StatefulWidget {
  const ArabSamaReaderApp({super.key});

  @override
  State<ArabSamaReaderApp> createState() => _ArabSamaReaderAppState();
}

class _ArabSamaReaderAppState extends State<ArabSamaReaderApp> {
  ThemeMode _themeMode = ThemeMode.light;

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
      if (saved == 'dark') setState(() => _themeMode = ThemeMode.dark);
      if (saved == 'light') setState(() => _themeMode = ThemeMode.light);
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
      title: 'عرب سما',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: kNewsCoral,
        scaffoldBackgroundColor: Colors.white,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: kNewsCoral,
        scaffoldBackgroundColor: const Color(0xFF10141F),
        brightness: Brightness.dark,
      ),
      home: _ReaderHomeScreen(
        isDark: _themeMode == ThemeMode.dark,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}

class _ReaderHomeScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleTheme;

  const _ReaderHomeScreen({
    required this.isDark,
    required this.onToggleTheme,
  });

  @override
  State<_ReaderHomeScreen> createState() => _ReaderHomeScreenState();
}

class _ReaderHomeScreenState extends State<_ReaderHomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final PageController _editorialController = PageController();

  // 0: الرئيسية | 1: الأقسام | 2: الرائج | 3: الصفحات | 4: المحفوظات
  int _bottomIndex = 0;
  int _feedFilterTab = 0;
  int _editorialPage = 0;
  String? _activeCategoryFilter;
  String _searchQuery = '';
  bool _showSearchBar = false;

  String _appTitle = 'عرب سما';
  String _appSubtitle = 'بوابة الأنمي والمانجا والثقافة اليابانية';
  Color _accentColor = kNewsCoral;
  bool _showDates = true;
  bool _showViews = true;
  bool _bannerActive = false;
  String _bannerText = '';
  int _maxResults = 16;

  List<CategorySpec> _categories = List.of(kDefaultCategories);
  List<ArabSamaArticle> _feedArticles = [];
  List<ArabSamaArticle> _remoteCustomPosts = [];
  List<ArabSamaArticle> _savedArticles = [];
  List<ArabSamaSitePage> _sitePages = [];

  Map<String, int> _viewsByPost = {};
  Map<String, int> _likesByPost = {};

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
    _initReaderData();
  }

  @override
  void dispose() {
    _editorialController.dispose();
    super.dispose();
  }

  Future<void> _initReaderData() async {
    await _loadCachedArticles();
    await _fetchRemoteConfig();
    await _fetchSharedCounters();
    await _fetchArticles(reset: true);
    await _fetchSitePages();
  }

  Future<void> _loadCachedArticles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedRaw = prefs.getString(kSavedArticlesKey);
      if (savedRaw != null && savedRaw.isNotEmpty) {
        _savedArticles = (jsonDecode(savedRaw) as List<dynamic>)
            .map((e) => ArabSamaArticle.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      final cacheRaw = prefs.getString(kCacheArticlesKey);
      if (cacheRaw != null && cacheRaw.isNotEmpty && _feedArticles.isEmpty) {
        _feedArticles = (jsonDecode(cacheRaw) as List<dynamic>)
            .map((e) => ArabSamaArticle.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _fetchRemoteConfig() async {
    try {
      final uri = Uri.parse(
        '$kRemoteConfigUrl?t=${DateTime.now().millisecondsSinceEpoch}',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return;
      final cfg = jsonDecode(res.body) as Map<String, dynamic>;

      final title = cfg['appTitle']?.toString().trim();
      final subtitle = cfg['appSubtitle']?.toString().trim();
      final color = _parseHexColor(cfg['accentColor']?.toString(), kNewsCoral);
      final maxR = (cfg['maxResults'] as num?)?.toInt() ?? 16;

      final catNames = ((cfg['categories'] as List<dynamic>?) ?? [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();

      List<CategorySpec> nextCats = _categories;
      if (catNames.isNotEmpty) {
        nextCats = List.generate(catNames.length, (i) {
          final base = kDefaultCategories[i % kDefaultCategories.length];
          return CategorySpec(
            catNames[i],
            base.subtitle,
            base.badgeColor,
            base.gradient,
          );
        });
      }

      final slots = (cfg['slots'] as Map<String, dynamic>?) ?? {};
      for (final key in _slotEnabled.keys) {
        final item = slots[key] as Map<String, dynamic>?;
        if (item != null) {
          _slotEnabled[key] = item['enabled'] as bool? ?? true;
          final unit = item['adUnitId']?.toString().trim() ?? '';
          if (unit.isNotEmpty) _slotUnits[key] = unit;
        }
      }

      final customList = ((cfg['customPosts'] as List<dynamic>?) ?? [])
          .map((e) => ArabSamaArticle.fromJson(e as Map<String, dynamic>))
          .toList();

      if (!mounted) return;
      setState(() {
        if (title != null && title.isNotEmpty) _appTitle = title;
        if (subtitle != null && subtitle.isNotEmpty) _appSubtitle = subtitle;
        _accentColor = color;
        _maxResults = maxR.clamp(6, 30);
        _showDates = cfg['showDates'] as bool? ?? true;
        _showViews = cfg['showViews'] as bool? ?? true;
        _bannerActive = cfg['bannerActive'] as bool? ?? false;
        _bannerText = cfg['bannerText']?.toString().trim() ?? '';
        _categories = nextCats;
        _remoteCustomPosts = customList;
      });
    } catch (_) {}
  }

  Future<void> _fetchSharedCounters() async {
    try {
      final vUri = Uri.parse(
        '$kBackendBaseUrl/views.php?t=${DateTime.now().millisecondsSinceEpoch}',
      );
      final vRes = await http.get(vUri).timeout(const Duration(seconds: 8));
      if (vRes.statusCode == 200) {
        final vBody = jsonDecode(vRes.body) as Map<String, dynamic>;
        final rawViews = (vBody['views'] as Map<String, dynamic>?) ?? {};
        _viewsByPost = rawViews.map(
          (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
        );
      }
    } catch (_) {}

    try {
      final lUri = Uri.parse(
        '$kBackendBaseUrl/likes.php?t=${DateTime.now().millisecondsSinceEpoch}',
      );
      final lRes = await http.get(lUri).timeout(const Duration(seconds: 8));
      if (lRes.statusCode == 200) {
        final lBody = jsonDecode(lRes.body) as Map<String, dynamic>;
        final rawLikes = (lBody['likes'] as Map<String, dynamic>?) ?? {};
        _likesByPost = rawLikes.map(
          (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
        );
      }
    } catch (_) {}

    if (mounted) setState(() {});
  }

  String _postKey(ArabSamaArticle a) => a.id.isNotEmpty ? a.id : a.url;

  int _viewsForArticle(ArabSamaArticle a) {
    final key = _postKey(a);
    return _viewsByPost[key] ?? a.baseViews;
  }

  int _likesForArticle(ArabSamaArticle a) {
    final key = _postKey(a);
    return _likesByPost[key] ?? 0;
  }

  Future<void> _recordViewOnServer(ArabSamaArticle a) async {
    final key = _postKey(a);
    setState(() => _viewsByPost[key] = _viewsForArticle(a) + 1);
    try {
      final res = await http
          .post(
            Uri.parse('$kBackendBaseUrl/views.php'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'postId': key}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final rawViews = (body['views'] as Map<String, dynamic>?) ?? {};
        if (rawViews[key] != null && mounted) {
          setState(() => _viewsByPost[key] = (rawViews[key] as num).toInt());
        }
      }
    } catch (_) {}
  }

  Future<int> _recordLikeOnServer(ArabSamaArticle a) async {
    final key = _postKey(a);
    final next = _likesForArticle(a) + 1;
    setState(() => _likesByPost[key] = next);
    try {
      final res = await http
          .post(
            Uri.parse('$kBackendBaseUrl/likes.php'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'postId': key}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final rawLikes = (body['likes'] as Map<String, dynamic>?) ?? {};
        if (rawLikes[key] != null) {
          final serverVal = (rawLikes[key] as num).toInt();
          if (mounted) setState(() => _likesByPost[key] = serverVal);
          return serverVal;
        }
      }
    } catch (_) {}
    return next;
  }

  Future<List<ArticleCommentItem>> _fetchCommentsForPost(String postId) async {
    try {
      final uri = Uri.parse(
        '$kBackendBaseUrl/comments.php?postId=${Uri.encodeComponent(postId)}&t=${DateTime.now().millisecondsSinceEpoch}',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final list = (body['comments'] as List<dynamic>?) ?? [];
        return list
            .map((e) => ArticleCommentItem.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  Future<List<ArticleCommentItem>> _postCommentToServer({
    required String postId,
    required String author,
    required String text,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$kBackendBaseUrl/comments.php'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'postId': postId,
              'author': author.trim().isEmpty ? 'قارئ' : author.trim(),
              'text': text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final list = (body['comments'] as List<dynamic>?) ?? [];
        return list
            .map((e) => ArticleCommentItem.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return _fetchCommentsForPost(postId);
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

  bool _isBookmarked(ArabSamaArticle article) =>
      _savedArticles.any((item) => item.url == article.url);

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

    final labelPart = _activeCategoryFilter != null
        ? '/-/${Uri.encodeComponent(_activeCategoryFilter!)}'
        : '';
    final url =
        '$kSiteUrl/feeds/posts/default$labelPart?alt=json&max-results=$_maxResults&start-index=$_startIndex';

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
          final updated = (e['updated']?['\$t']?.toString() ?? '').split('T').first;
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
            updated: updated,
            author: author,
            category: cats.isNotEmpty ? cats.first : 'منوعات',
            tags: cats,
          );
        }).toList();

        setState(() {
          if (reset) {
            _feedArticles = parsed;
          } else {
            _feedArticles.addAll(parsed);
          }
          _startIndex += parsed.length;
          if (parsed.length < _maxResults) _hasMore = false;
        });

        if (reset && _activeCategoryFilter == null && parsed.isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            kCacheArticlesKey,
            jsonEncode(_feedArticles.map((e) => e.toJson()).toList()),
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
          final updated = (e['updated']?['\$t']?.toString() ?? '').split('T').first;
          final links = (e['link'] as List<dynamic>?) ?? [];
          String pageUrl = kSiteUrl;
          for (final l in links) {
            final lm = l as Map<String, dynamic>;
            if (lm['rel'] == 'alternate' && lm['href'] != null) {
              pageUrl = lm['href'].toString();
              break;
            }
          }
          return ArabSamaSitePage(
            title: title,
            url: pageUrl,
            html: html,
            updated: updated,
          );
        }).where((p) => p.title.isNotEmpty).toList();

        if (mounted) setState(() => _sitePages = pages);
      }
    } catch (_) {}
  }

  List<ArabSamaArticle> get _combinedArticles {
    final matchingCustom = _remoteCustomPosts.where((p) {
      final catOk =
          _activeCategoryFilter == null || p.category == _activeCategoryFilter;
      final q = _searchQuery.trim().toLowerCase();
      final searchOk = q.isEmpty ||
          p.title.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
      return catOk && searchOk;
    }).toList();

    final matchingFeed = _feedArticles.where((a) {
      final q = _searchQuery.trim().toLowerCase();
      if (q.isEmpty) return true;
      return a.title.toLowerCase().contains(q) || a.category.toLowerCase().contains(q);
    }).toList();

    return [...matchingCustom, ...matchingFeed];
  }

  String _formatDateLabel(ArabSamaArticle a) {
    final pub = a.published.isNotEmpty ? a.published : 'غير محدد';
    if (a.updated.isNotEmpty && a.updated != a.published) {
      return 'نشر: $pub • تحديث: ${a.updated}';
    }
    return pub;
  }

  String _coverForCategory(String catName) {
    for (final a in _combinedArticles) {
      if (a.category == catName && !a.imageUrl.endsWith('favicon.ico')) {
        return a.imageUrl;
      }
    }
    for (final a in _combinedArticles) {
      if (!a.imageUrl.endsWith('favicon.ico')) return a.imageUrl;
    }
    return '$kSiteUrl/favicon.ico';
  }

  int _countForCategory(String catName) {
    final count = _combinedArticles.where((a) => a.category == catName).length;
    return count > 0 ? count : 12;
  }

  Future<void> _openArticle(ArabSamaArticle article) async {
    await _recordViewOnServer(article);
    if (!mounted) return;
    final related = _combinedArticles
        .where((a) => _postKey(a) != _postKey(article))
        .take(3)
        .toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ReaderArticleDetailScreen(
          article: article,
          relatedArticles: related,
          views: _viewsForArticle(article),
          likes: _likesForArticle(article),
          dateLabel: _formatDateLabel(article),
          showViews: _showViews,
          showDates: _showDates,
          isBookmarked: _isBookmarked(article),
          accentColor: _accentColor,
          onLike: () => _recordLikeOnServer(article),
          onLoadComments: () => _fetchCommentsForPost(_postKey(article)),
          onSendComment: (author, text) => _postCommentToServer(
            postId: _postKey(article),
            author: author,
            text: text,
          ),
          onToggleBookmark: () => _toggleBookmark(article),
          onOpenRelated: _openArticle,
          slotEnabled: _slotEnabled,
          slotUnits: _slotUnits,
        ),
      ),
    );
  }

  void _openPublisherSummary() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ReaderPublisherScreen(
          appTitle: _appTitle,
          appSubtitle: _appSubtitle,
          articles: _combinedArticles,
          viewsForArticle: _viewsForArticle,
          accentColor: _accentColor,
          onOpenArticle: _openArticle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final softBg = widget.isDark ? const Color(0xFF1A2032) : kNewsPeachBg;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          leading: Padding(
            padding: const EdgeInsets.all(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _scaffoldKey.currentState?.openDrawer(),
              child: Container(
                decoration: BoxDecoration(
                  color: softBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.grid_view_rounded, size: 20),
              ),
            ),
          ),
          title: GestureDetector(
            onTap: () {
              setState(() {
                _activeCategoryFilter = null;
                _bottomIndex = 0;
              });
              _fetchArticles(reset: true);
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: _accentColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.auto_stories_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _appTitle,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
                ),
              ],
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _showSearchBar = !_showSearchBar),
                child: Container(
                  width: 40,
                  decoration: BoxDecoration(
                    color: softBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.search_rounded, size: 20),
                ),
              ),
            ),
          ],
        ),
        drawer: _buildNews10Drawer(softBg),
        body: Column(
          children: [
            if (_bannerActive && _bannerText.isNotEmpty)
              Container(
                width: double.infinity,
                color: _accentColor,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(
                  _bannerText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                  ),
                ),
              ),
            if (_slotEnabled['top_header'] ?? true)
              _InlineBannerAd(
                adUnitId: _slotUnits['top_header'] ?? kTestBannerAdUnitId,
                size: AdSize.banner,
              ),
            Expanded(child: _buildBodyByTab(softBg)),
            if (_slotEnabled['sticky_footer'] ?? true)
              _InlineBannerAd(
                adUnitId: _slotUnits['sticky_footer'] ?? kTestBannerAdUnitId,
                size: AdSize.banner,
              ),
          ],
        ),
        bottomNavigationBar: _buildNews10BottomNav(),
      ),
    );
  }

  Widget _buildNews10BottomNav() {
    final items = [
      Icons.home_outlined,
      Icons.grid_view_outlined,
      Icons.bolt_rounded,
      Icons.article_outlined,
      Icons.bookmark_border_rounded,
    ];
    final activeItems = [
      Icons.home_rounded,
      Icons.grid_view_rounded,
      Icons.bolt_rounded,
      Icons.article_rounded,
      Icons.bookmark_rounded,
    ];

    return SafeArea(
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(
            top: BorderSide(color: Colors.grey.withValues(alpha: 0.15)),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(items.length, (i) {
            final active = _bottomIndex == i;
            return InkWell(
              onTap: () => setState(() => _bottomIndex = i),
              child: SizedBox(
                width: 56,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      active ? activeItems[i] : items[i],
                      color: active ? _accentColor : Colors.grey,
                    ),
                    const SizedBox(height: 6),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      height: 3,
                      width: active ? 26 : 0,
                      decoration: BoxDecoration(
                        color: _accentColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildNews10Drawer(Color softBg) {
    final now = DateTime.now();
    final timeLabel =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    return Drawer(
      backgroundColor: softBg,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 48, 18, 22),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF2B8CBE), Color(0xFF7BCCC4)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: Column(
              children: [
                const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 36),
                const SizedBox(height: 8),
                Text(
                  _appTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _appSubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Text(
                  _arabicDateToday(),
                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                ),
                const SizedBox(height: 4),
                Text(
                  timeLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              children: [
                _drawerRow(
                  icon: Icons.bolt_rounded,
                  title: 'الأكثر رواجاً',
                  badgeText: 'رائج',
                  badgeColor: _accentColor,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _bottomIndex = 2);
                  },
                ),
                _drawerRow(
                  icon: Icons.person_outline_rounded,
                  title: 'عن الموقع وإحصائياته',
                  onTap: () {
                    Navigator.pop(context);
                    _openPublisherSummary();
                  },
                ),
                _drawerRow(
                  icon: Icons.copy_all_outlined,
                  title: 'جميع الصفحات',
                  badgeText: 'مهم',
                  badgeColor: const Color(0xFFFF4D6D),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _bottomIndex = 3);
                  },
                ),
                _drawerRow(
                  icon: Icons.grid_view_outlined,
                  title: 'جميع الأقسام',
                  badgeText: '+${_categories.length}',
                  badgeColor: const Color(0xFFFFA502),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _bottomIndex = 1);
                  },
                ),
                _drawerRow(
                  icon: Icons.brightness_6_outlined,
                  title: widget.isDark ? 'الوضع النهاري' : 'الوضع الليلي',
                  onTap: () {
                    Navigator.pop(context);
                    widget.onToggleTheme();
                  },
                ),
                _drawerRow(
                  icon: Icons.public_rounded,
                  title: 'زيارة موقع عرب سما',
                  onTap: () async {
                    Navigator.pop(context);
                    await launchUrl(
                      Uri.parse(kSiteUrl),
                      mode: LaunchMode.externalApplication,
                    );
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: FloatingActionButton.small(
              backgroundColor: _accentColor,
              foregroundColor: Colors.white,
              onPressed: () => Navigator.pop(context),
              child: const Icon(Icons.arrow_forward_rounded),
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawerRow({
    required IconData icon,
    required String title,
    String? badgeText,
    Color? badgeColor,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, size: 22),
      title: Row(
        children: [
          Flexible(
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
          ),
          if (badgeText != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor ?? _accentColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                badgeText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
      onTap: onTap,
    );
  }

  Widget _buildBodyByTab(Color softBg) {
    if (_bottomIndex == 1) return _buildCategoriesScreen();
    if (_bottomIndex == 2) return _buildTrendingScreen(softBg);
    if (_bottomIndex == 3) return _buildAllPagesScreen(softBg);
    if (_bottomIndex == 4) return _buildSavedScreen(softBg);
    return _buildHomeFeed(softBg);
  }

  Widget _buildHomeFeed(Color softBg) {
    final articles = _combinedArticles;
    if (_isLoading && articles.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final hero = articles.isNotEmpty ? articles.first : null;
    final trending = articles.skip(1).take(3).toList();
    final editorial = articles.skip(1).take(5).toList();
    final forYou = articles.skip(4).take(4).toList();

    final tabPool = List<ArabSamaArticle>.from(articles);
    if (_feedFilterTab == 1) {
      tabPool.sort((a, b) => _viewsForArticle(b).compareTo(_viewsForArticle(a)));
    } else if (_feedFilterTab == 2) {
      tabPool.sort((a, b) => _likesForArticle(b).compareTo(_likesForArticle(a)));
    }

    final tags = <String>{
      ..._categories.map((c) => c.name),
      for (final a in articles.take(10)) ...a.tags,
    }.take(10).toList();

    return RefreshIndicator(
      onRefresh: () async {
        await _fetchRemoteConfig();
        await _fetchSharedCounters();
        await _fetchArticles(reset: true);
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (_activeCategoryFilter != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Chip(
                    label: Text('القسم: $_activeCategoryFilter'),
                    onDeleted: () {
                      setState(() => _activeCategoryFilter = null);
                      _fetchArticles(reset: true);
                    },
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'أخبار اليوم',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                Text(
                  _arabicDateToday(),
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
          if (hero != null) _buildHeroCard(hero),
          Container(
            margin: const EdgeInsets.symmetric(vertical: 18),
            padding: const EdgeInsets.symmetric(vertical: 16),
            color: widget.isDark ? const Color(0xFF171E30) : const Color(0xFFFDF8E8),
            height: 185,
            child: Row(
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: Text(
                      'أبرز الأقسام',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(left: 14),
                    itemCount: _categories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, i) {
                      final cat = _categories[i];
                      return GestureDetector(
                        onTap: () {
                          setState(() => _activeCategoryFilter = cat.name);
                          _fetchArticles(reset: true);
                        },
                        child: Container(
                          width: 126,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            image: DecorationImage(
                              image: NetworkImage(_coverForCategory(cat.name)),
                              fit: BoxFit.cover,
                            ),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: LinearGradient(
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.65),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                            alignment: Alignment.bottomRight,
                            padding: const EdgeInsets.all(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: cat.badgeColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                cat.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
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
          ),
          if (trending.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'الأكثر رواجاً',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _accentColor,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      minimumSize: const Size(0, 32),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () => setState(() => _bottomIndex = 2),
                    child: const Text('عرض الكل', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            ...trending.map((a) => _buildTrendingRowCard(a, softBg)),
          ],
          if (editorial.isNotEmpty)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 18),
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
              color: kNewsNavy,
              child: Column(
                children: [
                  const Icon(
                    Icons.shield_outlined,
                    color: Color(0xFFFFB703),
                    size: 34,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'اختيارات المحررين',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 165,
                    child: PageView.builder(
                      controller: _editorialController,
                      onPageChanged: (p) => setState(() => _editorialPage = p),
                      itemCount: editorial.length,
                      itemBuilder: (context, idx) {
                        final item = editorial[idx];
                        return GestureDetector(
                          onTap: () => _openArticle(item),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: Image.network(
                                  item.imageUrl,
                                  width: 135,
                                  height: 160,
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.high,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF00A884),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        item.category,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      item.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.bold,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${item.author} • ${_viewsForArticle(item)} مشاهدة',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      editorial.length,
                      (i) => Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _editorialPage == i
                              ? const Color(0xFFFFB703)
                              : Colors.white24,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (forYou.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'مختارات لك',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _accentColor,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      minimumSize: const Size(0, 32),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () => _fetchArticles(reset: false),
                    child: const Text('المزيد', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.78,
              ),
              itemCount: forYou.length,
              itemBuilder: (context, idx) => _buildForYouCard(forYou[idx]),
            ),
          ],
          Container(
            color: softBg,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      _segmentButton('الأحدث', 0),
                      _segmentButton('الأكثر مشاهدة', 1),
                      _segmentButton('الأكثر إعجاباً', 2),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ...tabPool.take(6).map((a) => _buildCircleThumbRow(a)),
                if (_hasMore)
                  Center(
                    child: OutlinedButton(
                      onPressed: _isLoading ? null : () => _fetchArticles(reset: false),
                      child: Text(_isLoading ? 'جاري التحميل...' : 'تحميل المزيد من المقالات'),
                    ),
                  ),
                if (_slotEnabled['in_feed_list'] ?? true)
                  _InlineBannerAd(
                    adUnitId: _slotUnits['in_feed_list'] ?? kTestBannerAdUnitId,
                    size: AdSize.mediumRectangle,
                  ),
                const SizedBox(height: 14),
                const Text(
                  'الوسوم الشائعة',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(tags.length, (i) {
                    final colors = [
                      const Color(0xFFE5391A),
                      const Color(0xFFE84393),
                      const Color(0xFF00A884),
                      const Color(0xFF0088CC),
                      const Color(0xFFF39C12),
                    ];
                    final tag = tags[i];
                    return GestureDetector(
                      onTap: () {
                        setState(() => _activeCategoryFilter = tag);
                        _fetchArticles(reset: true);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: colors[i % colors.length],
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '#$tag',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _segmentButton(String label, int index) {
    final active = _feedFilterTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _feedFilterTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: active ? _accentColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : null,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard(ArabSamaArticle hero) {
    final saved = _isBookmarked(hero);
    return GestureDetector(
      onTap: () => _openArticle(hero),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        height: 225,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          image: DecorationImage(
            image: NetworkImage(hero.imageUrl),
            fit: BoxFit.cover,
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors: [
                Colors.black.withValues(alpha: 0.15),
                Colors.black.withValues(alpha: 0.78),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: _accentColor,
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                      color: Colors.white,
                    ),
                    onPressed: () => _toggleBookmark(hero),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: _accentColor,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      hero.category,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    hero.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17.5,
                      fontWeight: FontWeight.bold,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    children: [
                      Text(
                        hero.author,
                        style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                      ),
                      if (_showDates)
                        Text(
                          _formatDateLabel(hero),
                          style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                        ),
                      if (_showViews)
                        Text(
                          '${_viewsForArticle(hero)} مشاهدة',
                          style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrendingRowCard(ArabSamaArticle a, Color softBg) {
    return GestureDetector(
      onTap: () => _openArticle(a),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: softBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                a.imageUrl,
                width: 82,
                height: 82,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00A884),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          a.category,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (_showDates)
                        Text(
                          _formatDateLabel(a),
                          style: const TextStyle(color: Colors.grey, fontSize: 11),
                        ),
                      if (_showViews)
                        Text(
                          '• ${_viewsForArticle(a)} مشاهدة',
                          style: const TextStyle(color: Colors.grey, fontSize: 11),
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
  }

  Widget _buildForYouCard(ArabSamaArticle a) {
    final saved = _isBookmarked(a);
    return GestureDetector(
      onTap: () => _openArticle(a),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          image: DecorationImage(
            image: NetworkImage(a.imageUrl),
            fit: BoxFit.cover,
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: [
                Colors.transparent,
                Colors.black.withValues(alpha: 0.78),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: GestureDetector(
                  onTap: () => _toggleBookmark(a),
                  child: Icon(
                    saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.category,
                    style: const TextStyle(
                      color: Color(0xFFFFB703),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    a.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCircleThumbRow(ArabSamaArticle a) {
    return GestureDetector(
      onTap: () => _openArticle(a),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            ClipOval(
              child: Image.network(
                a.imageUrl,
                width: 64,
                height: 64,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${a.category} • ${_viewsForArticle(a)} مشاهدة • ${_likesForArticle(a)} إعجاب',
                    style: const TextStyle(color: Colors.grey, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoriesScreen() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'جميع الأقسام',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: 0.85,
          ),
          itemCount: _categories.length,
          itemBuilder: (context, i) {
            final cat = _categories[i];
            return GestureDetector(
              onTap: () {
                setState(() {
                  _activeCategoryFilter = cat.name;
                  _bottomIndex = 0;
                });
                _fetchArticles(reset: true);
              },
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  image: DecorationImage(
                    image: NetworkImage(_coverForCategory(cat.name)),
                    fit: BoxFit.cover,
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.65),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  alignment: Alignment.bottomRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: cat.badgeColor,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '${cat.name} (${_countForCategory(cat.name)})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildTrendingScreen(Color softBg) {
    final sorted = List<ArabSamaArticle>.from(_combinedArticles)
      ..sort((a, b) => _viewsForArticle(b).compareTo(_viewsForArticle(a)));
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 14),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Text(
            'الأكثر مشاهدة ورواجاً',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
        ),
        ...sorted.map((a) => _buildTrendingRowCard(a, softBg)),
      ],
    );
  }

  Widget _buildAllPagesScreen(Color softBg) {
    if (_sitePages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'جميع صفحات الموقع',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        ..._sitePages.map(
          (page) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: softBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: ListTile(
              title: Text(
                page.title,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              trailing: const Icon(Icons.arrow_back_rounded, size: 18),
              onTap: () => Navigator.push(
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
                            if (page.updated.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Text(
                                  'آخر تحديث: ${page.updated}',
                                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                                ),
                              ),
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
                              label: const Text('فتح الصفحة في المتصفح'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSavedScreen(Color softBg) {
    if (_savedArticles.isEmpty) {
      return const Center(child: Text('لا توجد مقالات محفوظة بعد'));
    }
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 14),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Text(
            'المقالات المحفوظة',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
        ),
        ..._savedArticles.map((a) => _buildTrendingRowCard(a, softBg)),
      ],
    );
  }
}

class _ReaderArticleDetailScreen extends StatefulWidget {
  final ArabSamaArticle article;
  final List<ArabSamaArticle> relatedArticles;
  final int views;
  final int likes;
  final String dateLabel;
  final bool showViews;
  final bool showDates;
  final bool isBookmarked;
  final Color accentColor;
  final Future<int> Function() onLike;
  final Future<List<ArticleCommentItem>> Function() onLoadComments;
  final Future<List<ArticleCommentItem>> Function(String author, String text)
      onSendComment;
  final VoidCallback onToggleBookmark;
  final ValueChanged<ArabSamaArticle> onOpenRelated;
  final Map<String, bool> slotEnabled;
  final Map<String, String> slotUnits;

  const _ReaderArticleDetailScreen({
    required this.article,
    required this.relatedArticles,
    required this.views,
    required this.likes,
    required this.dateLabel,
    required this.showViews,
    required this.showDates,
    required this.isBookmarked,
    required this.accentColor,
    required this.onLike,
    required this.onLoadComments,
    required this.onSendComment,
    required this.onToggleBookmark,
    required this.onOpenRelated,
    required this.slotEnabled,
    required this.slotUnits,
  });

  @override
  State<_ReaderArticleDetailScreen> createState() =>
      _ReaderArticleDetailScreenState();
}

class _ReaderArticleDetailScreenState
    extends State<_ReaderArticleDetailScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _commentCtrl = TextEditingController();

  late int _likesCount;
  List<ArticleCommentItem> _comments = [];
  bool _loadingComments = true;
  bool _sendingComment = false;

  @override
  void initState() {
    super.initState();
    _likesCount = widget.likes;
    _loadComments();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    final list = await widget.onLoadComments();
    if (!mounted) return;
    setState(() {
      _comments = list;
      _loadingComments = false;
    });
  }

  Future<void> _submitComment() async {
    final txt = _commentCtrl.text.trim();
    if (txt.isEmpty || _sendingComment) return;
    setState(() => _sendingComment = true);
    final updated = await widget.onSendComment(_nameCtrl.text.trim(), txt);
    if (!mounted) return;
    setState(() {
      _comments = updated;
      _sendingComment = false;
      _commentCtrl.clear();
    });
  }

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
    final plainText = _htmlToPlainText(widget.article.contentHtml);
    final parts = _splitParagraphsForMidAd(plainText);
    final softBg = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF1A2032)
        : kNewsPeachBg;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('تفاصيل المقال'),
          centerTitle: true,
          actions: [
            IconButton(
              icon: Icon(
                widget.isBookmarked
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
              ),
              onPressed: widget.onToggleBookmark,
            ),
            IconButton(
              icon: const Icon(Icons.open_in_browser_rounded),
              onPressed: () => launchUrl(
                Uri.parse(widget.article.url),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Image.network(
                    widget.article.imageUrl,
                    width: double.infinity,
                    height: 290,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: -22,
                    child: Container(
                      height: 36,
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: softBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              InkWell(
                                onTap: () async {
                                  final updated = await widget.onLike();
                                  if (mounted) setState(() => _likesCount = updated);
                                },
                                child: const CircleAvatar(
                                  radius: 17,
                                  backgroundColor: Color(0xFFFF4D6D),
                                  child: Icon(
                                    Icons.favorite_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '$_likesCount إعجاب',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 10),
                              InkWell(
                                onTap: () => Share.share(
                                  '${widget.article.title}\n${widget.article.url}',
                                ),
                                child: const CircleAvatar(
                                  radius: 17,
                                  backgroundColor: Color(0xFFFFA502),
                                  child: Icon(
                                    Icons.share_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'مشاركة',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00A884),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  widget.article.category,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                widget.article.title,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 12,
                                runSpacing: 6,
                                children: [
                                  if (widget.showDates)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.calendar_today_outlined,
                                          size: 14,
                                          color: Colors.grey,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          widget.dateLabel,
                                          style: const TextStyle(
                                            color: Colors.grey,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (widget.showViews)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.visibility_outlined,
                                          size: 15,
                                          color: Colors.grey,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${widget.views} مشاهدة',
                                          style: const TextStyle(
                                            color: Colors.grey,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (widget.slotEnabled['article_top'] ?? true)
                      _InlineBannerAd(
                        adUnitId:
                            widget.slotUnits['article_top'] ?? kTestBannerAdUnitId,
                        size: AdSize.banner,
                      ),
                    const SizedBox(height: 16),
                    Text(
                      parts[0],
                      style: const TextStyle(fontSize: 16.5, height: 1.8),
                    ),
                    if (parts[1].isNotEmpty &&
                        (widget.slotEnabled['article_mid'] ?? true))
                      _InlineBannerAd(
                        adUnitId:
                            widget.slotUnits['article_mid'] ?? kTestBannerAdUnitId,
                        size: AdSize.mediumRectangle,
                      ),
                    if (parts[1].isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        parts[1],
                        style: const TextStyle(fontSize: 16.5, height: 1.8),
                      ),
                    ],
                    if (widget.slotEnabled['article_bottom'] ?? true)
                      _InlineBannerAd(
                        adUnitId: widget.slotUnits['article_bottom'] ??
                            kTestBannerAdUnitId,
                        size: AdSize.banner,
                      ),
                    const Divider(height: 32),
                    if (widget.relatedArticles.isNotEmpty) ...[
                      const Text(
                        'مقالات ذات صلة',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      ...widget.relatedArticles.map(
                        (rel) => GestureDetector(
                          onTap: () {
                            Navigator.pop(context);
                            widget.onOpenRelated(rel);
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: softBg,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.network(
                                    rel.imageUrl,
                                    width: 74,
                                    height: 74,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        rel.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${rel.category} • ${rel.published}',
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      'التعليقات (${_comments.length})',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: softBg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          TextField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              hintText: 'اسمك (اختياري)',
                              border: InputBorder.none,
                            ),
                          ),
                          const Divider(height: 1),
                          TextField(
                            controller: _commentCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              hintText: 'اكتب تعليقك ليظهر للقراء...',
                              border: InputBorder.none,
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: widget.accentColor,
                              ),
                              onPressed: _sendingComment ? null : _submitComment,
                              child: Text(
                                _sendingComment ? 'جاري الإرسال...' : 'إرسال التعليق',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_loadingComments)
                      const Center(child: CircularProgressIndicator())
                    else if (_comments.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text('لا توجد تعليقات بعد، كن أول من يعلق.'),
                      )
                    else
                      ..._comments.map(
                        (c) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const CircleAvatar(child: Icon(Icons.person)),
                            title: Text(
                              c.author,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                Text(c.text),
                                if (c.date.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    c.date,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReaderPublisherScreen extends StatelessWidget {
  final String appTitle;
  final String appSubtitle;
  final List<ArabSamaArticle> articles;
  final int Function(ArabSamaArticle) viewsForArticle;
  final Color accentColor;
  final ValueChanged<ArabSamaArticle> onOpenArticle;

  const _ReaderPublisherScreen({
    required this.appTitle,
    required this.appSubtitle,
    required this.articles,
    required this.viewsForArticle,
    required this.accentColor,
    required this.onOpenArticle,
  });

  @override
  Widget build(BuildContext context) {
    final totalViews = articles.fold<int>(0, (sum, a) => sum + viewsForArticle(a));
    final softBg = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF1A2032)
        : kNewsPeachBg;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('عن الموقع'), centerTitle: true),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: softBg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appTitle,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(appSubtitle, style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _statBox('${articles.length}', 'مقال معروض'),
                      _statBox('$totalViews', 'إجمالي المشاهدات'),
                      _statBox('arabsama.org', 'الموقع الرسمي'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'أبرز المقالات',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            ...articles.take(8).map(
                  (a) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(vertical: 4),
                    leading: ClipOval(
                      child: Image.network(
                        a.imageUrl,
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                      ),
                    ),
                    title: Text(
                      a.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('${a.category} • ${viewsForArticle(a)} مشاهدة'),
                    onTap: () => onOpenArticle(a),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _statBox(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11.5)),
      ],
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
