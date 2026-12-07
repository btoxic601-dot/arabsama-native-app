import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const String kSiteUrl = 'https://www.arabsama.org';
const String kCacheArticlesKey = 'arabsama_cached_articles_v4';
const String kSavedArticlesKey = 'arabsama_saved_articles_v4';
const String kCustomPostsKey = 'arabsama_custom_posts_v4';
const String kCustomPagesKey = 'arabsama_custom_pages_v4';
const String kViewsMapKey = 'arabsama_post_views_v4';
const String kLikesMapKey = 'arabsama_post_likes_v4';
const String kCommentsMapKey = 'arabsama_post_comments_v4';
const String kThemeModeKey = 'arabsama_theme_mode_v4';
const String kAdminConfigKey = 'arabsama_admin_config_v4';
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

  Map<String, dynamic> toJson() => {
        'name': name,
        'subtitle': subtitle,
        'badgeColor': badgeColor.toARGB32(),
        'color': gradient.first.toARGB32(),
        'color2': gradient.last.toARGB32(),
      };

  factory CategorySpec.fromJson(Map<String, dynamic> json) => CategorySpec(
        json['name']?.toString() ?? 'منوعات',
        json['subtitle']?.toString() ?? 'مقالات وتقارير',
        Color(json['badgeColor'] as int? ?? 0xFFE5391A),
        [
          Color(json['color'] as int? ?? 0xFFE5391A),
          Color(json['color2'] as int? ?? 0xFF19223C),
        ],
      );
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
    this.baseViews = 180,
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
        baseViews: json['baseViews'] as int? ?? 180,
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

  Map<String, dynamic> toJson() => {
        'title': title,
        'url': url,
        'html': html,
        'updated': updated,
      };

  factory ArabSamaSitePage.fromJson(Map<String, dynamic> json) => ArabSamaSitePage(
        title: json['title']?.toString() ?? '',
        url: json['url']?.toString() ?? kSiteUrl,
        html: json['html']?.toString() ?? '',
        updated: json['updated']?.toString() ?? '',
      );
}

class ArabSamaApp extends StatefulWidget {
  const ArabSamaApp({super.key});

  @override
  State<ArabSamaApp> createState() => _ArabSamaAppState();
}

class _ArabSamaAppState extends State<ArabSamaApp> {
  ThemeMode _themeMode = ThemeMode.light;
  Color _accentColor = kNewsCoral;

  @override
  void initState() {
    super.initState();
    _initAdsSafely();
    _loadAppPreferences();
  }

  Future<void> _initAdsSafely() async {
    try {
      await MobileAds.instance.initialize();
    } catch (_) {}
  }

  Future<void> _loadAppPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedTheme = prefs.getString(kThemeModeKey);
      final adminRaw = prefs.getString(kAdminConfigKey);
      Color? nextColor;
      if (adminRaw != null && adminRaw.isNotEmpty) {
        final cfg = jsonDecode(adminRaw) as Map<String, dynamic>;
        if (cfg['accentColor'] is int) {
          nextColor = Color(cfg['accentColor'] as int);
        }
      }
      if (!mounted) return;
      setState(() {
        if (savedTheme == 'dark') _themeMode = ThemeMode.dark;
        if (savedTheme == 'light') _themeMode = ThemeMode.light;
        if (nextColor != null) _accentColor = nextColor;
      });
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

  void _updateAccentColor(Color color) {
    setState(() => _accentColor = color);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'عرب سما',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: _accentColor,
        scaffoldBackgroundColor: Colors.white,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: _accentColor,
        scaffoldBackgroundColor: const Color(0xFF10141F),
        brightness: Brightness.dark,
      ),
      home: _News10HomeScreen(
        isDark: _themeMode == ThemeMode.dark,
        onToggleTheme: _toggleTheme,
        accentColor: _accentColor,
        onAccentColorChanged: _updateAccentColor,
      ),
    );
  }
}

class _News10HomeScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleTheme;
  final Color accentColor;
  final ValueChanged<Color> onAccentColorChanged;

  const _News10HomeScreen({
    required this.isDark,
    required this.onToggleTheme,
    required this.accentColor,
    required this.onAccentColorChanged,
  });

  @override
  State<_News10HomeScreen> createState() => _News10HomeScreenState();
}

class _News10HomeScreenState extends State<_News10HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final PageController _editorialController = PageController();

  // 0: الرئيسية | 1: الأقسام | 2: الرائج | 3: الصفحات | 4: المحفوظات
  int _bottomIndex = 0;
  int _feedFilterTab = 0; // 0: الأحدث | 1: الأكثر مشاهدة | 2: المميزة
  int _editorialPage = 0;
  String? _activeCategoryFilter;
  String _searchQuery = '';
  bool _showSearchBar = false;

  String _appTitle = 'عرب سما';
  String _appSubtitle = 'بوابة الأنمي والمانجا والثقافة اليابانية';
  bool _showDates = true;
  bool _showViews = true;
  int _maxResults = 16;

  List<CategorySpec> _categories = List.of(kDefaultCategories);
  List<ArabSamaArticle> _feedArticles = [];
  List<ArabSamaArticle> _customPosts = [];
  List<ArabSamaArticle> _savedArticles = [];
  List<ArabSamaSitePage> _sitePages = [];
  List<ArabSamaSitePage> _customPages = [];

  Map<String, int> _viewsByKey = {};
  Map<String, int> _likesByKey = {};
  Map<String, List<String>> _commentsByKey = {};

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
    _loadLocalData().then((_) {
      _fetchArticles(reset: true);
      _fetchSitePages();
    });
  }

  @override
  void dispose() {
    _editorialController.dispose();
    super.dispose();
  }

  String _articleKey(ArabSamaArticle a) => a.id.isNotEmpty ? a.id : a.url;

  int _viewsForArticle(ArabSamaArticle a) {
    final key = _articleKey(a);
    final seed = a.baseViews + (key.hashCode.abs() % 650);
    return _viewsByKey[key] ?? seed;
  }

  int _likesForArticle(ArabSamaArticle a) {
    final key = _articleKey(a);
    final seed = 24 + (key.hashCode.abs() % 180);
    return _likesByKey[key] ?? seed;
  }

  List<String> _commentsForArticle(ArabSamaArticle a) {
    return _commentsByKey[_articleKey(a)] ?? const [];
  }

  Future<void> _incrementViews(ArabSamaArticle a) async {
    final key = _articleKey(a);
    final next = _viewsForArticle(a) + 1;
    setState(() => _viewsByKey[key] = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(kViewsMapKey, jsonEncode(_viewsByKey));
    } catch (_) {}
  }

  Future<void> _incrementLikes(ArabSamaArticle a) async {
    final key = _articleKey(a);
    final next = _likesForArticle(a) + 1;
    setState(() => _likesByKey[key] = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(kLikesMapKey, jsonEncode(_likesByKey));
    } catch (_) {}
  }

  Future<void> _addComment(ArabSamaArticle a, String comment) async {
    final clean = comment.trim();
    if (clean.isEmpty) return;
    final key = _articleKey(a);
    final updatedList = [..._commentsForArticle(a), clean];
    setState(() => _commentsByKey[key] = updatedList);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(kCommentsMapKey, jsonEncode(_commentsByKey));
    } catch (_) {}
  }

  Future<void> _loadLocalData() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final viewsRaw = prefs.getString(kViewsMapKey);
      if (viewsRaw != null && viewsRaw.isNotEmpty) {
        final decoded = jsonDecode(viewsRaw) as Map<String, dynamic>;
        _viewsByKey = decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
      }

      final likesRaw = prefs.getString(kLikesMapKey);
      if (likesRaw != null && likesRaw.isNotEmpty) {
        final decoded = jsonDecode(likesRaw) as Map<String, dynamic>;
        _likesByKey = decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
      }

      final commentsRaw = prefs.getString(kCommentsMapKey);
      if (commentsRaw != null && commentsRaw.isNotEmpty) {
        final decoded = jsonDecode(commentsRaw) as Map<String, dynamic>;
        _commentsByKey = decoded.map(
          (k, v) => MapEntry(k, (v as List<dynamic>).map((e) => e.toString()).toList()),
        );
      }

      final savedRaw = prefs.getString(kSavedArticlesKey);
      if (savedRaw != null && savedRaw.isNotEmpty) {
        _savedArticles = (jsonDecode(savedRaw) as List<dynamic>)
            .map((e) => ArabSamaArticle.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final customPostsRaw = prefs.getString(kCustomPostsKey);
      if (customPostsRaw != null && customPostsRaw.isNotEmpty) {
        _customPosts = (jsonDecode(customPostsRaw) as List<dynamic>)
            .map((e) => ArabSamaArticle.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final customPagesRaw = prefs.getString(kCustomPagesKey);
      if (customPagesRaw != null && customPagesRaw.isNotEmpty) {
        _customPages = (jsonDecode(customPagesRaw) as List<dynamic>)
            .map((e) => ArabSamaSitePage.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final cacheRaw = prefs.getString(kCacheArticlesKey);
      if (cacheRaw != null && cacheRaw.isNotEmpty && _feedArticles.isEmpty) {
        _feedArticles = (jsonDecode(cacheRaw) as List<dynamic>)
            .map((e) => ArabSamaArticle.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final adminRaw = prefs.getString(kAdminConfigKey);
      if (adminRaw != null && adminRaw.isNotEmpty) {
        _applyAdminConfigJson(jsonDecode(adminRaw) as Map<String, dynamic>, save: false);
      }

      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _applyAdminConfigJson(Map<String, dynamic> cfg, {bool save = true}) async {
    _appTitle = cfg['appTitle']?.toString().trim().isNotEmpty == true
        ? cfg['appTitle'].toString().trim()
        : 'عرب سما';
    _appSubtitle = cfg['appSubtitle']?.toString().trim().isNotEmpty == true
        ? cfg['appSubtitle'].toString().trim()
        : 'بوابة الأنمي والمانجا والثقافة اليابانية';
    _showDates = cfg['showDates'] as bool? ?? true;
    _showViews = cfg['showViews'] as bool? ?? true;
    final maxR = cfg['maxResults'] as int? ?? 16;
    _maxResults = maxR.clamp(6, 30);

    if (cfg['accentColor'] is int) {
      widget.onAccentColorChanged(Color(cfg['accentColor'] as int));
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

    final catsJson = cfg['categories'] as List<dynamic>?;
    if (catsJson != null && catsJson.isNotEmpty) {
      _categories = catsJson
          .map((e) => CategorySpec.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    if (mounted) setState(() {});
    if (save) await _saveAdminConfig();
  }

  Map<String, dynamic> _exportAdminConfigJson() => {
        'appTitle': _appTitle,
        'appSubtitle': _appSubtitle,
        'accentColor': widget.accentColor.toARGB32(),
        'showDates': _showDates,
        'showViews': _showViews,
        'maxResults': _maxResults,
        'slots': {
          for (final key in _slotEnabled.keys)
            key: {
              'enabled': _slotEnabled[key] ?? true,
              'adUnitId': _slotUnits[key] ?? kTestBannerAdUnitId,
            }
        },
        'categories': _categories.map((c) => c.toJson()).toList(),
      };

  Future<void> _saveAdminConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(kAdminConfigKey, jsonEncode(_exportAdminConfigJson()));
    } catch (_) {}
  }

  Future<void> _saveCustomPosts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        kCustomPostsKey,
        jsonEncode(_customPosts.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _saveCustomPages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        kCustomPagesKey,
        jsonEncode(_customPages.map((e) => e.toJson()).toList()),
      );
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
    final matchingCustom = _customPosts.where((p) {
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

  List<ArabSamaSitePage> get _allPages => [..._customPages, ..._sitePages];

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
    await _incrementViews(article);
    if (!mounted) return;
    final related = _combinedArticles
        .where((a) => _articleKey(a) != _articleKey(article))
        .take(3)
        .toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _News10ArticleDetailScreen(
          article: article,
          relatedArticles: related,
          views: _viewsForArticle(article),
          likes: _likesForArticle(article),
          comments: _commentsForArticle(article),
          dateLabel: _formatDateLabel(article),
          showViews: _showViews,
          showDates: _showDates,
          isBookmarked: _isBookmarked(article),
          accentColor: widget.accentColor,
          onLike: () => _incrementLikes(article),
          onAddComment: (txt) => _addComment(article, txt),
          onToggleBookmark: () => _toggleBookmark(article),
          onOpenRelated: _openArticle,
          slotEnabled: _slotEnabled,
          slotUnits: _slotUnits,
        ),
      ),
    );
  }

  void _openPublisherProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _News10PublisherProfileScreen(
          appTitle: _appTitle,
          articles: _combinedArticles,
          viewsForArticle: _viewsForArticle,
          accentColor: widget.accentColor,
          onOpenArticle: _openArticle,
          onOpenControlPanel: _openPcControlPanel,
        ),
      ),
    );
  }

  void _openPcControlPanel() {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _PcControlPanelScreen(
          appTitle: _appTitle,
          appSubtitle: _appSubtitle,
          accentColor: widget.accentColor,
          showDates: _showDates,
          showViews: _showViews,
          maxResults: _maxResults,
          categories: _categories,
          slotEnabled: _slotEnabled,
          slotUnits: _slotUnits,
          customPosts: _customPosts,
          customPages: _customPages,
          exportJson: _exportAdminConfigJson,
          onSaveSettings: ({
            required String title,
            required String subtitle,
            required Color color,
            required bool dates,
            required bool views,
            required int results,
            required List<CategorySpec> cats,
            required Map<String, bool> slotsOn,
            required Map<String, String> slotsIds,
          }) async {
            setState(() {
              _appTitle = title;
              _appSubtitle = subtitle;
              _showDates = dates;
              _showViews = views;
              _maxResults = results;
              _categories = cats;
              _slotEnabled
                ..clear()
                ..addAll(slotsOn);
              _slotUnits
                ..clear()
                ..addAll(slotsIds);
            });
            widget.onAccentColorChanged(color);
            await _saveAdminConfig();
            await _fetchArticles(reset: true);
          },
          onAddCustomPost: (post) async {
            setState(() => _customPosts.insert(0, post));
            await _saveCustomPosts();
          },
          onDeleteCustomPost: (index) async {
            setState(() => _customPosts.removeAt(index));
            await _saveCustomPosts();
          },
          onAddCustomPage: (page) async {
            setState(() => _customPages.insert(0, page));
            await _saveCustomPages();
          },
          onDeleteCustomPage: (index) async {
            setState(() => _customPages.removeAt(index));
            await _saveCustomPages();
          },
          onImportJson: (jsonMap) async {
            await _applyAdminConfigJson(jsonMap, save: true);
            await _fetchArticles(reset: true);
          },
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
                    color: widget.accentColor,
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
            if (_showSearchBar)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: TextField(
                  autofocus: true,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'ابحث في $_appTitle...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(() {
                        _searchQuery = '';
                        _showSearchBar = false;
                      }),
                    ),
                    filled: true,
                    fillColor: softBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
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
                      color: active ? widget.accentColor : Colors.grey,
                    ),
                    const SizedBox(height: 6),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      height: 3,
                      width: active ? 26 : 0,
                      decoration: BoxDecoration(
                        color: widget.accentColor,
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
                const Icon(Icons.wb_sunny_rounded, color: Colors.white, size: 38),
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
                  icon: Icons.play_arrow_outlined,
                  title: 'البث والمستجدات',
                  badgeText: 'مباشر',
                  badgeColor: widget.accentColor,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _bottomIndex = 2);
                  },
                ),
                _drawerRow(
                  icon: Icons.person_outline_rounded,
                  title: 'ملف الناشر والإحصائيات',
                  onTap: () {
                    Navigator.pop(context);
                    _openPublisherProfile();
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
                  icon: Icons.dashboard_customize_outlined,
                  title: 'لوحة التحكم (PC)',
                  onTap: () {
                    Navigator.pop(context);
                    _openPcControlPanel();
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
                  title: 'زيارة الموقع الرسمي',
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
              backgroundColor: widget.accentColor,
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
                color: badgeColor ?? widget.accentColor,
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
    if (_bottomIndex == 1) return _buildNews10CategoriesScreen(softBg);
    if (_bottomIndex == 2) return _buildNews10TrendingScreen(softBg);
    if (_bottomIndex == 3) return _buildNews10AllPagesScreen(softBg);
    if (_bottomIndex == 4) return _buildNews10SavedScreen(softBg);
    return _buildNews10HomeFeed(softBg);
  }

  Widget _buildNews10HomeFeed(Color softBg) {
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
      onRefresh: () => _fetchArticles(reset: true),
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
          // 1. News Today Hero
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

          // 2. Top Categories Horizontal Strip
          Container(
            margin: const EdgeInsets.symmetric(vertical: 18),
            padding: const EdgeInsets.symmetric(vertical: 16),
            color: widget.isDark
                ? const Color(0xFF171E30)
                : const Color(0xFFFDF8E8),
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

          // 3. Trending Section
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
                      backgroundColor: widget.accentColor,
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

          // 4. Editorial Choice Dark Navy Section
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

          // 5. For You 2-Column Grid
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
                      backgroundColor: widget.accentColor,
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

          // 6. Newest / Popular / Featured Segmented List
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
                      _segmentButton('المميزة', 2),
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
            color: active ? widget.accentColor : Colors.transparent,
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
                    backgroundColor: widget.accentColor,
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
                      color: widget.accentColor,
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
                    '${a.category} • ${_viewsForArticle(a)} مشاهدة',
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

  // Tab 1: News10 Category Grid
  Widget _buildNews10CategoriesScreen(Color softBg) {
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

  // Tab 2: Trending & Most Viewed
  Widget _buildNews10TrendingScreen(Color softBg) {
    final sorted = List<ArabSamaArticle>.from(_combinedArticles)
      ..sort((a, b) => _viewsForArticle(b).compareTo(_viewsForArticle(a)));
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 14),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Text(
            'المقالات الأكثر مشاهدة ورواجاً',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
        ),
        ...sorted.map((a) => _buildTrendingRowCard(a, softBg)),
      ],
    );
  }

  // Tab 3: All Pages (Dedicated screen matching News10 All Pages)
  Widget _buildNews10AllPagesScreen(Color softBg) {
    final pages = _allPages;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'جميع صفحات الموقع',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        _allPageTile(
          title: 'ملف الناشر والإحصائيات',
          softBg: softBg,
          onTap: _openPublisherProfile,
        ),
        _allPageTile(
          title: 'لوحة التحكم الكاملة (PC)',
          softBg: softBg,
          onTap: _openPcControlPanel,
        ),
        ...pages.map(
          (page) => _allPageTile(
            title: page.title,
            softBg: softBg,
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
      ],
    );
  }

  Widget _allPageTile({
    required String title,
    required Color softBg,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: softBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        trailing: const Icon(Icons.arrow_back_rounded, size: 18),
        onTap: onTap,
      ),
    );
  }

  // Tab 4: Saved Bookmarks
  Widget _buildNews10SavedScreen(Color softBg) {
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

class _News10ArticleDetailScreen extends StatefulWidget {
  final ArabSamaArticle article;
  final List<ArabSamaArticle> relatedArticles;
  final int views;
  final int likes;
  final List<String> comments;
  final String dateLabel;
  final bool showViews;
  final bool showDates;
  final bool isBookmarked;
  final Color accentColor;
  final VoidCallback onLike;
  final ValueChanged<String> onAddComment;
  final VoidCallback onToggleBookmark;
  final ValueChanged<ArabSamaArticle> onOpenRelated;
  final Map<String, bool> slotEnabled;
  final Map<String, String> slotUnits;

  const _News10ArticleDetailScreen({
    required this.article,
    required this.relatedArticles,
    required this.views,
    required this.likes,
    required this.comments,
    required this.dateLabel,
    required this.showViews,
    required this.showDates,
    required this.isBookmarked,
    required this.accentColor,
    required this.onLike,
    required this.onAddComment,
    required this.onToggleBookmark,
    required this.onOpenRelated,
    required this.slotEnabled,
    required this.slotUnits,
  });

  @override
  State<_News10ArticleDetailScreen> createState() =>
      _News10ArticleDetailScreenState();
}

class _News10ArticleDetailScreenState
    extends State<_News10ArticleDetailScreen> {
  final TextEditingController _commentCtrl = TextEditingController();
  late int _localLikes;
  late List<String> _localComments;

  @override
  void initState() {
    super.initState();
    _localLikes = widget.likes;
    _localComments = List.of(widget.comments);
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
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
                                onTap: () {
                                  setState(() => _localLikes++);
                                  widget.onLike();
                                },
                                child: const CircleAvatar(
                                  radius: 17,
                                  backgroundColor: Color(0xFFFF4D6D),
                                  child: Icon(
                                    Icons.favorite_border_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '$_localLikes إعجاب',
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
                      'التعليقات (${_localComments.length})',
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
                            controller: _commentCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              hintText: 'اكتب تعليقك هنا...',
                              border: InputBorder.none,
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: widget.accentColor,
                              ),
                              onPressed: () {
                                final txt = _commentCtrl.text.trim();
                                if (txt.isEmpty) return;
                                setState(() => _localComments.add(txt));
                                widget.onAddComment(txt);
                                _commentCtrl.clear();
                              },
                              child: const Text('إرسال التعليق'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    ..._localComments.map(
                      (c) => ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.person)),
                        title: Text(c),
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

class _News10PublisherProfileScreen extends StatelessWidget {
  final String appTitle;
  final List<ArabSamaArticle> articles;
  final int Function(ArabSamaArticle) viewsForArticle;
  final Color accentColor;
  final ValueChanged<ArabSamaArticle> onOpenArticle;
  final VoidCallback onOpenControlPanel;

  const _News10PublisherProfileScreen({
    required this.appTitle,
    required this.articles,
    required this.viewsForArticle,
    required this.accentColor,
    required this.onOpenArticle,
    required this.onOpenControlPanel,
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
        appBar: AppBar(title: const Text('ملف الناشر'), centerTitle: true),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFFFF8E1),
                    softBg,
                  ],
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: accentColor,
                    child: const Icon(
                      Icons.auto_stories_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          appTitle,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: accentColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'الناشر الرسمي',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _statCol('${articles.length}', 'مقال'),
                            _statCol('$totalViews', 'مشاهدة'),
                            _statCol('arabsama.org', 'الموقع'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onOpenControlPanel,
                    icon: const Icon(Icons.settings_rounded, color: Colors.black87),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'مقالات الموقع',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                Text(
                  '${articles.length} مقال',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...articles.take(10).map(
                  (a) => GestureDetector(
                    onTap: () => onOpenArticle(a),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: softBg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          ClipOval(
                            child: Image.network(
                              a.imageUrl,
                              width: 58,
                              height: 58,
                              fit: BoxFit.cover,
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
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${a.category} • ${viewsForArticle(a)} مشاهدة',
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
        ),
      ),
    );
  }

  Widget _statCol(String val, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          val,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
            color: Colors.black87,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: Colors.black54),
        ),
      ],
    );
  }
}

class _PcControlPanelScreen extends StatefulWidget {
  final String appTitle;
  final String appSubtitle;
  final Color accentColor;
  final bool showDates;
  final bool showViews;
  final int maxResults;
  final List<CategorySpec> categories;
  final Map<String, bool> slotEnabled;
  final Map<String, String> slotUnits;
  final List<ArabSamaArticle> customPosts;
  final List<ArabSamaSitePage> customPages;
  final Map<String, dynamic> Function() exportJson;
  final Future<void> Function({
    required String title,
    required String subtitle,
    required Color color,
    required bool dates,
    required bool views,
    required int results,
    required List<CategorySpec> cats,
    required Map<String, bool> slotsOn,
    required Map<String, String> slotsIds,
  }) onSaveSettings;
  final Future<void> Function(ArabSamaArticle post) onAddCustomPost;
  final Future<void> Function(int index) onDeleteCustomPost;
  final Future<void> Function(ArabSamaSitePage page) onAddCustomPage;
  final Future<void> Function(int index) onDeleteCustomPage;
  final Future<void> Function(Map<String, dynamic> jsonMap) onImportJson;

  const _PcControlPanelScreen({
    required this.appTitle,
    required this.appSubtitle,
    required this.accentColor,
    required this.showDates,
    required this.showViews,
    required this.maxResults,
    required this.categories,
    required this.slotEnabled,
    required this.slotUnits,
    required this.customPosts,
    required this.customPages,
    required this.exportJson,
    required this.onSaveSettings,
    required this.onAddCustomPost,
    required this.onDeleteCustomPost,
    required this.onAddCustomPage,
    required this.onDeleteCustomPage,
    required this.onImportJson,
  });

  @override
  State<_PcControlPanelScreen> createState() => _PcControlPanelScreenState();
}

class _PcControlPanelScreenState extends State<_PcControlPanelScreen> {
  int _section = 0;

  late final TextEditingController _titleCtrl;
  late final TextEditingController _subtitleCtrl;
  late final TextEditingController _newCatNameCtrl;
  late final TextEditingController _newCatSubCtrl;
  late final TextEditingController _postTitleCtrl;
  late final TextEditingController _postCatCtrl;
  late final TextEditingController _postImgCtrl;
  late final TextEditingController _postBodyCtrl;
  late final TextEditingController _pageTitleCtrl;
  late final TextEditingController _pageBodyCtrl;
  late final TextEditingController _jsonCtrl;

  late Color _color;
  late bool _dates;
  late bool _views;
  late double _results;
  late List<CategorySpec> _cats;
  late Map<String, bool> _slotsOn;
  late Map<String, TextEditingController> _slotUnitCtrls;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.appTitle);
    _subtitleCtrl = TextEditingController(text: widget.appSubtitle);
    _newCatNameCtrl = TextEditingController();
    _newCatSubCtrl = TextEditingController();
    _postTitleCtrl = TextEditingController();
    _postCatCtrl = TextEditingController(
      text: widget.categories.isNotEmpty ? widget.categories.first.name : 'منوعات',
    );
    _postImgCtrl = TextEditingController(text: '$kSiteUrl/favicon.ico');
    _postBodyCtrl = TextEditingController();
    _pageTitleCtrl = TextEditingController();
    _pageBodyCtrl = TextEditingController();
    _jsonCtrl = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(widget.exportJson()),
    );

    _color = widget.accentColor;
    _dates = widget.showDates;
    _views = widget.showViews;
    _results = widget.maxResults.toDouble();
    _cats = List.of(widget.categories);
    _slotsOn = Map.of(widget.slotEnabled);
    _slotUnitCtrls = {
      for (final k in widget.slotEnabled.keys)
        k: TextEditingController(text: widget.slotUnits[k] ?? kTestBannerAdUnitId),
    };
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _newCatNameCtrl.dispose();
    _newCatSubCtrl.dispose();
    _postTitleCtrl.dispose();
    _postCatCtrl.dispose();
    _postImgCtrl.dispose();
    _postBodyCtrl.dispose();
    _pageTitleCtrl.dispose();
    _pageBodyCtrl.dispose();
    _jsonCtrl.dispose();
    for (final c in _slotUnitCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _saveAll() async {
    await widget.onSaveSettings(
      title: _titleCtrl.text.trim(),
      subtitle: _subtitleCtrl.text.trim(),
      color: _color,
      dates: _dates,
      views: _views,
      results: _results.round(),
      cats: _cats,
      slotsOn: _slotsOn,
      slotsIds: {for (final e in _slotUnitCtrls.entries) e.key: e.value.text.trim()},
    );
    _jsonCtrl.text = const JsonEncoder.withIndent('  ').convert(widget.exportJson());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ جميع التعديلات بنجاح')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 760;
    final sections = [
      'العامة والأقسام',
      'الإعلانات (6)',
      'إضافة مقال/صفحة',
      'نسخ/لصق JSON',
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('لوحة التحكم الكاملة للتطبيق (للكمبيوتر والهاتف)'),
          actions: [
            TextButton.icon(
              onPressed: _saveAll,
              icon: const Icon(Icons.save_rounded),
              label: const Text('حفظ التغييرات'),
            ),
          ],
        ),
        body: isWide
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: _section,
                    onDestinationSelected: (i) => setState(() => _section = i),
                    labelType: NavigationRailLabelType.all,
                    destinations: const [
                      NavigationRailDestination(
                        icon: Icon(Icons.tune_rounded),
                        label: Text('العامة والأقسام'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.ad_units_rounded),
                        label: Text('الإعلانات'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.post_add_rounded),
                        label: Text('مقال/صفحة'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.code_rounded),
                        label: Text('JSON'),
                      ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: _buildSectionBody()),
                ],
              )
            : Column(
                children: [
                  SizedBox(
                    height: 48,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      itemCount: sections.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) => ChoiceChip(
                        label: Text(sections[i]),
                        selected: _section == i,
                        onSelected: (_) => setState(() => _section = i),
                      ),
                    ),
                  ),
                  Expanded(child: _buildSectionBody()),
                ],
              ),
      ),
    );
  }

  Widget _buildSectionBody() {
    switch (_section) {
      case 1:
        return _buildAdsSection();
      case 2:
        return _buildContentSection();
      case 3:
        return _buildJsonSection();
      default:
        return _buildGeneralSection();
    }
  }

  Widget _buildGeneralSection() {
    const palette = [
      kNewsCoral,
      Color(0xFF4A00E0),
      Color(0xFF0077B6),
      Color(0xFF008000),
      Color(0xFFE65100),
    ];

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text('هوية التطبيق والعرض',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(
          controller: _titleCtrl,
          decoration: const InputDecoration(
            labelText: 'اسم التطبيق',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _subtitleCtrl,
          decoration: const InputDecoration(
            labelText: 'الوصف الفرعي',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 14),
        const Text('اللون الرئيسي:'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          children: palette.map((c) {
            final selected = _color.toARGB32() == c.toARGB32();
            return InkWell(
              onTap: () => setState(() => _color = c),
              child: CircleAvatar(
                backgroundColor: c,
                child: selected ? const Icon(Icons.check, color: Colors.white) : null,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          title: const Text('إظهار تاريخ النشر والتحديث'),
          value: _dates,
          onChanged: (v) => setState(() => _dates = v),
        ),
        SwitchListTile(
          title: const Text('إظهار عداد المشاهدات'),
          value: _views,
          onChanged: (v) => setState(() => _views = v),
        ),
        Text('عدد المقالات في كل تحميل: ${_results.round()}'),
        Slider(
          value: _results,
          min: 6,
          max: 30,
          divisions: 24,
          onChanged: (v) => setState(() => _results = v),
        ),
        const Divider(height: 28),
        const Text('إدارة الأقسام',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _newCatNameCtrl,
                decoration: const InputDecoration(
                  hintText: 'اسم القسم الجديد',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _newCatSubCtrl,
                decoration: const InputDecoration(
                  hintText: 'وصف مختصر',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () {
                final name = _newCatNameCtrl.text.trim();
                if (name.isEmpty) return;
                setState(() {
                  _cats.add(
                    CategorySpec(
                      name,
                      _newCatSubCtrl.text.trim().isEmpty
                          ? 'مقالات وتقارير'
                          : _newCatSubCtrl.text.trim(),
                      _color,
                      [_color, kNewsNavy],
                    ),
                  );
                  _newCatNameCtrl.clear();
                  _newCatSubCtrl.clear();
                });
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._cats.asMap().entries.map(
              (entry) => ListTile(
                title: Text(entry.value.name),
                subtitle: Text(entry.value.subtitle),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setState(() => _cats.removeAt(entry.key)),
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildAdsSection() {
    const slotLabels = {
      'top_header': 'بانر أعلى التطبيق',
      'in_feed_list': 'إعلان وسط قائمة المقالات',
      'article_top': 'إعلان أعلى المقال',
      'article_mid': 'إعلان منتصف المقال',
      'article_bottom': 'إعلان أسفل المقال',
      'sticky_footer': 'بانر ثابت أسفل الشاشة',
    };

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text('التحكم الكامل بالإعلانات (6 أماكن)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        ..._slotsOn.keys.map((slot) {
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  SwitchListTile(
                    title: Text(
                      slotLabels[slot] ?? slot,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    value: _slotsOn[slot] ?? true,
                    onChanged: (v) => setState(() => _slotsOn[slot] = v),
                  ),
                  TextField(
                    controller: _slotUnitCtrls[slot],
                    decoration: const InputDecoration(
                      labelText: 'معرف الوحدة الإعلانية (Ad Unit ID)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildContentSection() {
    final today = DateTime.now().toIso8601String().split('T').first;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text('إضافة مقال مخصص داخل التطبيق',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        TextField(
          controller: _postTitleCtrl,
          decoration: const InputDecoration(
            labelText: 'عنوان المقال',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _postCatCtrl,
                decoration: const InputDecoration(
                  labelText: 'القسم',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _postImgCtrl,
                decoration: const InputDecoration(
                  labelText: 'رابط الصورة',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _postBodyCtrl,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'محتوى المقال',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () async {
            final title = _postTitleCtrl.text.trim();
            if (title.isEmpty) return;
            await widget.onAddCustomPost(
              ArabSamaArticle(
                id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                title: title,
                url: kSiteUrl,
                contentHtml: '<p>${_postBodyCtrl.text.trim()}</p>',
                imageUrl: _postImgCtrl.text.trim().isEmpty
                    ? '$kSiteUrl/favicon.ico'
                    : _postImgCtrl.text.trim(),
                published: today,
                updated: today,
                author: 'إدارة عرب سما',
                category: _postCatCtrl.text.trim().isEmpty
                    ? 'منوعات'
                    : _postCatCtrl.text.trim(),
                baseViews: 1,
              ),
            );
            _postTitleCtrl.clear();
            _postBodyCtrl.clear();
            setState(() {});
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text('نشر المقال'),
        ),
        ...widget.customPosts.asMap().entries.map(
              (e) => ListTile(
                title: Text(e.value.title),
                subtitle: Text('${e.value.category} • ${e.value.published}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await widget.onDeleteCustomPost(e.key);
                    setState(() {});
                  },
                ),
              ),
            ),
        const Divider(height: 28),
        const Text('إضافة صفحة مخصصة',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        TextField(
          controller: _pageTitleCtrl,
          decoration: const InputDecoration(
            labelText: 'عنوان الصفحة',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _pageBodyCtrl,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'محتوى الصفحة',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () async {
            final title = _pageTitleCtrl.text.trim();
            if (title.isEmpty) return;
            await widget.onAddCustomPage(
              ArabSamaSitePage(
                title: title,
                url: kSiteUrl,
                html: '<p>${_pageBodyCtrl.text.trim()}</p>',
                updated: today,
              ),
            );
            _pageTitleCtrl.clear();
            _pageBodyCtrl.clear();
            setState(() {});
          },
          icon: const Icon(Icons.post_add_rounded),
          label: const Text('إضافة الصفحة'),
        ),
        ...widget.customPages.asMap().entries.map(
              (e) => ListTile(
                title: Text(e.value.title),
                subtitle: Text(e.value.updated),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await widget.onDeleteCustomPage(e.key);
                    setState(() {});
                  },
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildJsonSection() {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('نسخ أو لصق إعدادات التطبيق (JSON)',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Expanded(
            child: TextField(
              controller: _jsonCtrl,
              maxLines: null,
              expands: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton(
                onPressed: () async {
                  try {
                    final parsed = jsonDecode(_jsonCtrl.text) as Map<String, dynamic>;
                    await widget.onImportJson(parsed);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم تطبيق الإعدادات بنجاح')),
                    );
                  } catch (_) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('صيغة JSON غير صحيحة')),
                    );
                  }
                },
                child: const Text('تطبيق الإعدادات'),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: () => setState(() {
                  _jsonCtrl.text =
                      const JsonEncoder.withIndent('  ').convert(widget.exportJson());
                }),
                child: const Text('تحديث النص'),
              ),
            ],
          ),
        ],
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
