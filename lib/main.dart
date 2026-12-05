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
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF1F5F9),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE11D48),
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
  String _selectedCategory = 'الكل';
  String _searchQuery = '';
  int _startIndex = 1;
  final int _pageSize = 20;
  bool _isLoading = false;
  bool _hasMore = true;
  int _navIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadBookmarks();
    _restoreCachedArticlesAndFetch();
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
      '$kSiteUrl/feeds/posts/default$labelSegment?alt=json&start-index=$_startIndex&max-results=$_pageSize',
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
          _startIndex += _pageSize;
          _hasMore = parsed.length >= _pageSize;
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

  @override
  Widget build(BuildContext context) {
    final items = _visibleArticles;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ArabSama.org',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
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
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'ابحث في مقالات ArabSama.org...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
          ),
          if (_navIndex == 0)
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                scrollDirection: Axis.horizontal,
                itemCount: kOfficialCategories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final cat = kOfficialCategories[idx];
                  final selected = cat == _selectedCategory;
                  return ChoiceChip(
                    label: Text(cat, style: const TextStyle(fontWeight: FontWeight.bold)),
                    selected: selected,
                    onSelected: (_) => _selectCategory(cat),
                  );
                },
              ),
            ),
          Expanded(
            child: _navIndex == 1
                ? GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.25,
                    ),
                    itemCount: kOfficialCategories.length - 1,
                    itemBuilder: (context, idx) {
                      final cat = kOfficialCategories[idx + 1];
                      return Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _selectCategory(cat),
                          child: Center(
                            child: Text(
                              cat,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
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
                            padding: const EdgeInsets.all(12),
                            itemCount: items.length + (_navIndex == 0 && _hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= items.length) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  child: FilledButton(
                                    onPressed: _isLoading ? null : () => _fetchArticles(reset: false),
                                    child: Text(_isLoading ? 'جاري التحميل...' : 'إظهار المزيد من المقالات'),
                                  ),
                                );
                              }
                              final article = items[index];
                              final saved = _savedIds.contains(article.id);
                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => Directionality(
                                          textDirection: TextDirection.rtl,
                                          child: ArticleDetailScreen(
                                            article: article,
                                            isSaved: saved,
                                            onToggleSave: () => _toggleBookmark(article),
                                          ),
                                        ),
                                      ),
                                    );
                                    if (mounted) setState(() {});
                                  },
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 118,
                                        height: 92,
                                        child: Image.network(
                                          article.image,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
                                        ),
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.all(10),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                article.category,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: Theme.of(context).colorScheme.primary,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                article.title,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800,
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
                                        icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
                                        onPressed: () => _toggleBookmark(article),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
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

class ArticleDetailScreen extends StatefulWidget {
  final Article article;
  final bool isSaved;
  final VoidCallback onToggleSave;

  const ArticleDetailScreen({
    super.key,
    required this.article,
    required this.isSaved,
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
    return Scaffold(
      appBar: AppBar(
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
            borderRadius: BorderRadius.circular(14),
            child: Image.network(
              widget.article.image,
              height: 220,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 14),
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
            style: const TextStyle(fontSize: 15, height: 1.8),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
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
