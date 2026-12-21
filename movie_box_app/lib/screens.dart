import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'download_controls.dart';
import 'library.dart';
import 'loading.dart';
import 'model.dart';
import 'notices.dart';
import 'player.dart';
import 'theme.dart';
import 'widgets.dart';

void showError(BuildContext context, Object error) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
}

void openTitle(
  BuildContext context,
  MovieApi api,
  MovieLibrary library,
  MovieTitle title, {
  WatchEntry? resume,
}) {
  if (title.path.isEmpty) return;
  if (resume == null) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            DetailScreen(api: api, library: library, path: title.path),
      ),
    );
    return;
  }
  final season = resume.season;
  final episode = resume.episode;
  final saved = library.downloads[viewingKey(title.path, season, episode)];
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PlayerScreen(
        api: api,
        library: library,
        title: title,
        season: season,
        episode: episode,
        offline: saved != null && File(saved.path).existsSync() ? saved : null,
      ),
    ),
  );
}

void openDirectWatch(
  BuildContext context,
  MovieApi api,
  MovieLibrary library,
  MovieTitle title,
) {
  if (title.path.isEmpty) return;
  if (title.kind == 'movie' && title.available) {
    final saved = library.downloads[viewingKey(title.path, 0, 0)];
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          api: api,
          library: library,
          title: title,
          season: 0,
          episode: 0,
          offline: saved != null && File(saved.path).existsSync()
              ? saved
              : null,
        ),
      ),
    );
    return;
  }
  openTitle(context, api, library, title);
}

List<WatchEntry> latestWatchEntries(Iterable<WatchEntry> history) {
  final seen = <String>{};
  return history
      .toList()
      .reversed
      .where((entry) => seen.add(entry.title.path))
      .toList();
}

String artworkUrl(String source, int width) {
  final uri = Uri.tryParse(source);
  if (uri == null || uri.host != 'pbcdnw.aoneroom.com') return source;
  return uri
      .replace(
        queryParameters: {
          ...uri.queryParameters,
          'x-oss-process': 'image/resize,w_$width',
        },
      )
      .toString();
}

String _formatBytes(int bytes) {
  if (bytes <= 0) return '0 MB';
  final mb = bytes / 1048576;
  if (mb >= 1024) return '${(mb / 1024).toStringAsFixed(2)} GB';
  return '${mb.toStringAsFixed(1)} MB';
}

double _bottomNavPadding(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 900 ? 28 : 104;

class Artwork extends StatelessWidget {
  final String? url;
  final int width;
  const Artwork({super.key, this.url, this.width = 420});

  @override
  Widget build(BuildContext context) => url == null || url!.isEmpty
      ? const ColoredBox(
          color: AppColors.surfaceElevated,
          child: Center(
            child: Icon(
              Icons.movie_outlined,
              size: 36,
              color: AppColors.textTertiary,
            ),
          ),
        )
      : CachedNetworkImage(
          imageUrl: artworkUrl(url!, width),
          fit: BoxFit.cover,
          memCacheWidth: width,
          maxWidthDiskCache: width,
          fadeInDuration: const Duration(milliseconds: 160),
          placeholder: (_, _) => const ShimmerBox(borderRadius: BorderRadius.zero),
          errorWidget: (_, _, _) => const ColoredBox(
            color: AppColors.surfaceElevated,
            child: Center(
              child: Icon(
                Icons.movie_outlined,
                size: 36,
                color: AppColors.textTertiary,
              ),
            ),
          ),
        );
}

class DownloadArtwork extends StatelessWidget {
  final SavedDownload? download;
  final MovieTitle title;
  const DownloadArtwork({super.key, required this.title, this.download});

  @override
  Widget build(BuildContext context) {
    final path = download?.thumbnailPath;
    if (path == null || !File(path).existsSync()) {
      return Artwork(url: title.poster ?? title.backdrop);
    }
    return Image.file(
      File(path),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Artwork(url: title.poster ?? title.backdrop),
    );
  }
}

class Poster extends StatelessWidget {
  final MovieTitle title;
  final VoidCallback onTap;
  final Widget? topLeftBadge;
  const Poster({
    super.key,
    required this.title,
    required this.onTap,
    this.topLeftBadge,
  });

  @override
  Widget build(BuildContext context) {
    final rating = title.rating?.trim();
    return SizedBox(
      width: 132,
      child: PressScale(
        onTap: onTap,
        borderRadius: AppRadii.mdAll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: AppRadii.mdAll,
                border: Border.all(color: AppColors.border),
              ),
              child: ClipRRect(
                borderRadius: AppRadii.mdAll,
                child: AspectRatio(
                  aspectRatio: 2 / 3,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Artwork(url: title.poster),
                      const Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 44,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Color(0x9908090D)],
                            ),
                          ),
                        ),
                      ),
                      if (rating != null && rating.isNotEmpty)
                        Positioned(
                          top: 7,
                          right: 7,
                          child: RatingBadge(rating: rating, compact: true),
                        ),
                      if (topLeftBadge != null)
                        Positioned(top: 6, left: 6, child: topLeftBadge!),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TitleGrid extends StatelessWidget {
  final List<MovieTitle> items;
  final void Function(MovieTitle) onTap;
  final Widget Function(MovieTitle)? badgeBuilder;
  const TitleGrid({
    super.key,
    required this.items,
    required this.onTap,
    this.badgeBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final columns = (MediaQuery.sizeOf(context).width / 150).floor().clamp(
      2,
      6,
    );
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 12,
          mainAxisSpacing: 16,
          childAspectRatio: 0.54,
        ),
        itemCount: items.length,
        itemBuilder: (_, index) {
          final item = items[index];
          return Poster(
            title: item,
            onTap: () => onTap(item),
            topLeftBadge: badgeBuilder?.call(item),
          );
        },
      ),
    );
  }
}

class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool brandMark;
  final List<Widget> actions;
  const ScreenHeader(
    this.title, {
    super.key,
    this.subtitle,
    this.brandMark = false,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 14, 6),
    child: Row(
      children: [
        Expanded(
          child: brandMark
              ? MovieBoxWordmark(title: title)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
        ),
        ...actions,
        const SizedBox(width: 6),
        GlassSurface(
          borderRadius: AppRadii.pillAll,
          color: AppColors.surfaceElevated,
          child: IconButton(
            tooltip: 'Settings',
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.settings_outlined,
              size: 20,
              color: AppColors.textPrimary,
            ),
            onPressed: () => Navigator.pushNamed(context, '/settings'),
          ),
        ),
      ],
    ),
  );
}

class HomeScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  const HomeScreen({super.key, required this.api, required this.library});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<MovieHome> data = widget.api.home();
  @override
  void initState() {
    super.initState();
    widget.library.addListener(refreshHistory);
  }

  @override
  void dispose() {
    widget.library.removeListener(refreshHistory);
    super.dispose();
  }

  void refreshHistory() {
    if (mounted) setState(() {});
  }

  void reload() {
    setState(() {
      data = widget.api.home();
    });
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api) reload();
  }

  void _openCatalog(String name, String label) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(label)),
          body: CatalogScreen(
            api: widget.api,
            library: widget.library,
            name: name,
            label: label,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AmbientGlowBackdrop(
    child: RefreshIndicator(
      color: AppColors.accentBright,
      backgroundColor: AppColors.surfaceElevated,
      onRefresh: () async {
        reload();
        try {
          await data;
        } catch (_) {
          // The FutureBuilder displays refresh errors with a retry action.
        }
      },
      child: FutureBuilder<MovieHome>(
        future: data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done ||
              !snapshot.hasData) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const ScreenHeader('MovieBox', brandMark: true),
                SizedBox(
                  height: 420,
                  child: Center(
                    child:
                        snapshot.connectionState == ConnectionState.done &&
                            snapshot.hasError
                        ? ErrorPanel(error: snapshot.error!, retry: reload)
                        : const MovieBoxLoader(label: 'Loading your home'),
                  ),
                ),
              ],
            );
          }
          final home = snapshot.data!;
          final history = latestWatchEntries(widget.library.history.values);
          final featured = home.sections
              .where(
                (section) => section.title.toLowerCase().contains('popular'),
              )
              .expand((section) => section.items)
              .take(6)
              .toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: _bottomNavPadding(context)),
            children: [
              const ScreenHeader('MovieBox', brandMark: true),
              PopularCarousel(
                titles: featured,
                fallback: home.banners,
                onTap: (title) =>
                    openTitle(context, widget.api, widget.library, title),
                onWatch: (title) =>
                    openDirectWatch(context, widget.api, widget.library, title),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final category in [
                        ('movies', 'Movies', Icons.movie_outlined),
                        ('series', 'Series', Icons.tv_outlined),
                        ('animation', 'Anime', Icons.auto_awesome_outlined),
                      ]) ...[
                        _ExplorePill(
                          label: category.$2,
                          icon: category.$3,
                          onTap: () => _openCatalog(category.$1, category.$2),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              ),
              if (history.isNotEmpty)
                ContinueRow(
                  history,
                  widget.library,
                  (entry) => openTitle(
                    context,
                    widget.api,
                    widget.library,
                    entry.title,
                    resume: entry,
                  ),
                ),
              for (final section in home.sections)
                if (section.items.isNotEmpty)
                  MovieRow(
                    section.title,
                    section.items,
                    (title) =>
                        openTitle(context, widget.api, widget.library, title),
                  ),
            ],
          );
        },
      ),
    ),
  );
}

class _ExplorePill extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _ExplorePill({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => PressScale(
    onTap: onTap,
    borderRadius: AppRadii.pillAll,
    child: GlassSurface(
      borderRadius: AppRadii.pillAll,
      color: AppColors.surfaceElevated,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.accentBright),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

class PopularCarousel extends StatefulWidget {
  final List<MovieTitle> titles, fallback;
  final void Function(MovieTitle) onTap;
  final void Function(MovieTitle)? onWatch;
  const PopularCarousel({
    super.key,
    required this.titles,
    required this.fallback,
    required this.onTap,
    this.onWatch,
  });
  @override
  State<PopularCarousel> createState() => _PopularCarouselState();
}

class _PopularCarouselState extends State<PopularCarousel> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final titles = widget.titles.isEmpty ? widget.fallback : widget.titles;
    if (titles.isEmpty) return const SizedBox.shrink();
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final heroHeight = wide ? 360.0 : 316.0;
    return Column(
      children: [
        SizedBox(
          height: heroHeight,
          child: PageView.builder(
            itemCount: titles.length,
            onPageChanged: (value) => setState(() => index = value),
            itemBuilder: (context, page) {
              final title = titles[page];
              final rating = title.rating?.trim();
              final kind = title.kind.trim();
              final hasRating = rating != null && rating.isNotEmpty;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: PressScale(
                  onTap: () => widget.onTap(title),
                  pressedScale: 0.985,
                  borderRadius: AppRadii.xlAll,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: AppRadii.xlAll,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: ClipRRect(
                      borderRadius: AppRadii.xlAll,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Artwork(
                            url: title.backdrop ?? title.poster,
                            width: 900,
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0x2808090D),
                                  Colors.transparent,
                                  Color(0xB808090D),
                                  Color(0xFA08090D),
                                ],
                                stops: [0.0, 0.25, 0.62, 1.0],
                              ),
                            ),
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  Color(0x8808090D),
                                  Colors.transparent,
                                ],
                                stops: [0.0, 0.6],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const MetaPill(
                                      label: 'FEATURED',
                                      accent: true,
                                    ),
                                    if (hasRating) RatingBadge(rating: rating),
                                    if (kind.isNotEmpty)
                                      MetaPill(label: kind.toUpperCase()),
                                    for (final genre in title.genres.take(2))
                                      MetaPill(label: genre),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  title.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: wide ? 30 : 25,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.6,
                                    height: 1.12,
                                  ),
                                ),
                                if (title.description.trim().isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    title.description.trim(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12.5,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  children: [
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: AppRadii.pillAll,
                                        ),
                                      ),
                                      onPressed: () =>
                                          (widget.onWatch ?? widget.onTap)(
                                            title,
                                          ),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 20,
                                      ),
                                      label: const Text('Watch'),
                                    ),
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: const Color(0x9911131A),
                                        side: const BorderSide(
                                          color: AppColors.borderStrong,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: AppRadii.pillAll,
                                        ),
                                      ),
                                      onPressed: () => widget.onTap(title),
                                      icon: const Icon(
                                        Icons.info_outline_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Details'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (titles.length > 1)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < titles.length; i++)
                  AnimatedContainer(
                    duration: AppMotion.effective(context, AppMotion.normal),
                    curve: AppMotion.curve,
                    width: i == index ? 22 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      borderRadius: AppRadii.pillAll,
                      color: i == index
                          ? AppColors.accentBright
                          : const Color(0x38FFFFFF),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class ContinueRow extends StatelessWidget {
  final List<WatchEntry> entries;
  final MovieLibrary library;
  final void Function(WatchEntry) onTap;
  const ContinueRow(this.entries, this.library, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionHeading('Continue Watching'),
      SizedBox(
        height: 204,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, index) {
            final entry = entries[index];
            final progress = entry.durationSeconds <= 0
                ? 0.0
                : (entry.positionSeconds / entry.durationSeconds).clamp(
                    0.0,
                    1.0,
                  );
            return SizedBox(
              width: 196,
              child: PressScale(
                onTap: () => onTap(entry),
                borderRadius: AppRadii.mdAll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: AppRadii.mdAll,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: ClipRRect(
                        borderRadius: AppRadii.mdAll,
                        child: SizedBox(
                          height: 122,
                          width: 196,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              DownloadArtwork(
                                title: entry.title,
                                download: library.downloads[entry.key],
                              ),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Color(0xB808090D),
                                    ],
                                    stops: [0.4, 1.0],
                                  ),
                                ),
                              ),
                              Center(
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xCC08090D),
                                    border: Border.all(
                                      color: AppColors.borderAccent,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: AppColors.textPrimary,
                                    size: 24,
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 10,
                                right: 10,
                                bottom: 8,
                                child: ClipRRect(
                                  borderRadius: AppRadii.pillAll,
                                  child: LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 3.5,
                                    backgroundColor: const Color(0x4DFFFFFF),
                                    color: AppColors.accentBright,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      entry.title.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.season > 0
                          ? 'S${entry.season} E${entry.episode} · ${entry.positionSeconds ~/ 60} min'
                          : '${entry.positionSeconds ~/ 60} min watched',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}

class MovieRow extends StatelessWidget {
  final String heading;
  final List<MovieTitle> titles;
  final void Function(MovieTitle) onTap;
  const MovieRow(this.heading, this.titles, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionHeading(heading),
      SizedBox(
        height: 252,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          itemCount: titles.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, index) =>
              Poster(title: titles[index], onTap: () => onTap(titles[index])),
        ),
      ),
    ],
  );
}

class ErrorPanel extends StatelessWidget {
  final Object error;
  final VoidCallback retry;
  const ErrorPanel({super.key, required this.error, required this.retry});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    child: GlassSurface(
      padding: const EdgeInsets.all(18),
      color: AppColors.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceElevated,
            ),
            child: const Icon(
              Icons.wifi_off_rounded,
              size: 24,
              color: AppColors.accentBright,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '$error',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: retry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try again'),
              ),
              TextButton(
                onPressed: () => Navigator.pushNamed(context, '/settings'),
                child: const Text('Server settings'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class CatalogScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  final String name, label;
  const CatalogScreen({
    super.key,
    required this.api,
    required this.library,
    required this.name,
    required this.label,
  });
  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final items = <MovieTitle>[];
  int? next = 1;
  bool loading = false;
  Object? error;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant CatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api || oldWidget.name != widget.name) {
      reload();
    }
  }

  Future<void> reload() {
    generation++;
    setState(() {
      items.clear();
      next = 1;
      loading = false;
    });
    return load();
  }

  Future<void> load() async {
    if (loading || next == null) return;
    final page = next!;
    final serial = generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.api.catalog(widget.name, page);
      if (!mounted || serial != generation) return;
      setState(() {
        items.addAll(result.items);
        next = result.next;
      });
    } catch (e) {
      if (mounted && serial == generation) setState(() => error = e);
    } finally {
      if (mounted && serial == generation) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: AppColors.accentBright,
    backgroundColor: AppColors.surfaceElevated,
    onRefresh: reload,
    child: CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(child: ScreenHeader(widget.label)),
        if (items.isNotEmpty)
          TitleGrid(
            items: items,
            onTap: (title) =>
                openTitle(context, widget.api, widget.library, title),
          ),
        if (items.isEmpty && error == null && !loading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.movie_filter_outlined,
                      size: 40,
                      color: AppColors.textTertiary,
                    ),
                    SizedBox(height: 10),
                    Text('No titles found.'),
                  ],
                ),
              ),
            ),
          ),
        if (error != null)
          SliverToBoxAdapter(
            child: ErrorPanel(error: error!, retry: load),
          ),
        if (loading)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: MovieBoxLoader(
                  label: items.isEmpty
                      ? 'Loading titles'
                      : 'Loading more titles',
                  compact: items.isNotEmpty,
                ),
              ),
            ),
          ),
        if (!loading && next != null && error == null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              child: OutlinedButton(
                onPressed: load,
                child: const Text('Load more'),
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    ),
  );
}

class SearchScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  final bool active;
  const SearchScreen({
    super.key,
    required this.api,
    required this.library,
    this.active = true,
  });
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final text = TextEditingController();
  final searchFocus = FocusNode(debugLabel: 'Search input');
  final items = <MovieTitle>[];
  List<String> hints = [];
  int? next;
  bool loading = false;
  bool hasSearched = false;
  Object? error;
  Timer? debounce;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    widget.library.addListener(_onLibraryChanged);
    widget.api
        .popular()
        .then((value) {
          if (mounted && text.text.isEmpty) setState(() => hints = value);
        })
        .catchError((_) {});
  }

  void _onLibraryChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api) changed(text.text);
    if (widget.active &&
        !oldWidget.active &&
        MediaQuery.sizeOf(context).width >= 900) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.active) searchFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    widget.library.removeListener(_onLibraryChanged);
    debounce?.cancel();
    text.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  void changed(String query) {
    debounce?.cancel();
    generation++;
    final serial = generation;
    setState(() {
      items.clear();
      next = null;
      loading = false;
      hasSearched = false;
      error = null;
      hints = [];
    });
    if (query.trim().isEmpty) {
      widget.api
          .popular()
          .then((value) {
            if (mounted && serial == generation) setState(() => hints = value);
          })
          .catchError((_) {});
      return;
    }
    debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted || serial != generation) return;
      setState(() => next = 1);
      load();
    });
  }

  Future<void> submit([String? term]) async {
    if (term != null) {
      text.text = term;
      text.selection = TextSelection.collapsed(offset: term.length);
    }
    final query = text.text.trim();
    if (query.isEmpty) return;
    debounce?.cancel();
    generation++;
    setState(() {
      items.clear();
      hints = [];
      next = 1;
      loading = false;
      hasSearched = false;
      error = null;
    });
    FocusScope.of(context).unfocus();
    unawaited(widget.library.recordSearch(query));
    await load();
  }

  Future<void> load() async {
    if (loading || next == null) return;
    final page = next!;
    final serial = generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.api.search(text.text.trim(), page);
      if (!mounted || serial != generation) return;
      setState(() {
        items.addAll(result.items);
        next = result.next;
        hasSearched = true;
      });
    } catch (e) {
      if (mounted && serial == generation) setState(() => error = e);
    } finally {
      if (mounted && serial == generation) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final recents = widget.library.recentSearches;
    final showIdleSuggestions =
        text.text.trim().isEmpty && items.isEmpty && !loading;
    return AmbientGlowBackdrop(
      alignment: const Alignment(-0.7, -0.95),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ScreenHeader('Search'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          focusNode: searchFocus,
                          controller: text,
                          textInputAction: TextInputAction.search,
                          onChanged: changed,
                          onSubmitted: (_) => submit(),
                          decoration: InputDecoration(
                            hintText: 'Find a movie or series',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: wide
                                ? null
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (text.text.isNotEmpty)
                                        IconButton(
                                          tooltip: 'Clear search',
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 19,
                                          ),
                                          onPressed: () {
                                            text.clear();
                                            changed('');
                                          },
                                        ),
                                      IconButton(
                                        tooltip: 'Search',
                                        icon: const Icon(
                                          Icons.arrow_forward_rounded,
                                          color: AppColors.accentBright,
                                        ),
                                        onPressed: submit,
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                      if (wide) ...[
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: submit,
                          icon: const Icon(Icons.search_rounded),
                          label: const Text('Search'),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () {
                            text.clear();
                            changed('');
                          },
                          child: const Text('Clear'),
                        ),
                      ],
                    ],
                  ),
                ),
                if (showIdleSuggestions && recents.isNotEmpty) ...[
                  SectionHeading(
                    'Recent Searches',
                    trailing: TextButton(
                      onPressed: widget.library.clearRecentSearches,
                      child: const Text('Clear all'),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final query in recents)
                          InputChip(
                            label: Text(query),
                            avatar: const Icon(
                              Icons.history_rounded,
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                            onPressed: () => submit(query),
                            onDeleted: () => widget.library.removeSearch(query),
                            deleteIconColor: AppColors.textTertiary,
                          ),
                      ],
                    ),
                  ),
                ],
                if (hints.isNotEmpty) ...[
                  const SectionHeading('Popular Searches'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: GlassSurface(
                      color: AppColors.surface,
                      child: Column(
                        children: [
                          for (var i = 0; i < hints.take(10).length; i++) ...[
                            if (i > 0) const Divider(indent: 52),
                            ListTile(
                              leading: SizedBox(
                                width: 24,
                                child: Text(
                                  '${i + 1}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: i < 3
                                        ? AppColors.accentBright
                                        : AppColors.textTertiary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              title: Text(
                                hints[i],
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.north_west_rounded,
                                size: 17,
                                color: AppColors.textTertiary,
                              ),
                              onTap: () => submit(hints[i]),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
                if (items.isNotEmpty)
                  const SectionHeading(
                    'Results',
                    padding: EdgeInsets.fromLTRB(18, 8, 18, 4),
                  ),
              ],
            ),
          ),
          if (items.isNotEmpty)
            TitleGrid(
              items: items,
              onTap: (title) =>
                  openTitle(context, widget.api, widget.library, title),
            ),
          if (hasSearched &&
              !loading &&
              error == null &&
              text.text.isNotEmpty &&
              items.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: 42,
                        color: AppColors.textTertiary,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'No results found.',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Try another spelling or keyword.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (error != null)
            SliverToBoxAdapter(
              child: ErrorPanel(error: error!, retry: load),
            ),
          if (loading)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: MovieBoxLoader(
                    label: items.isEmpty
                        ? 'Searching titles'
                        : 'Loading more titles',
                    compact: items.isNotEmpty,
                  ),
                ),
              ),
            ),
          if (!loading && next != null && error == null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                child: OutlinedButton(
                  onPressed: load,
                  child: const Text('Load more'),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(height: _bottomNavPadding(context)),
          ),
        ],
      ),
    );
  }
}

class DetailScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  final String path;
  const DetailScreen({
    super.key,
    required this.api,
    required this.library,
    required this.path,
  });
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late Future<MovieDetail> future;
  late Future<MoviePage> recommendations;
  int season = 0, episode = 0;
  bool busy = false;
  String? downloadLabel;
  bool showEpisodeSearch = false;
  final episodeSearch = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.library.addListener(refreshDownloads);
    future = loadDetail();
    recommendations = widget.api.recommendations(widget.path);
  }

  void refreshDownloads() {
    if (mounted) setState(() {});
  }

  Future<MovieDetail> loadDetail() async {
    final value = await widget.api.detail(widget.path);
    if (mounted && season == 0 && episode == 0 && value.seasons.isNotEmpty) {
      final recent = latestWatchEntries(widget.library.history.values)
          .where((entry) => entry.title.path == widget.path)
          .firstOrNull;
      setState(() {
        season = recent?.season ?? value.seasons.first.number;
        episode = recent?.episode ?? 1;
      });
    }
    return value;
  }

  @override
  void dispose() {
    episodeSearch.dispose();
    widget.library.removeListener(refreshDownloads);
    super.dispose();
  }

  List<(int, int)> visibleEpisodes(MovieDetail detail) {
    final selectedSeason = detail.seasons.any((item) => item.number == season)
        ? season
        : detail.seasons.first.number;
    final all = [
      for (final item in detail.seasons)
        for (var number = 1; number <= item.episodes; number++)
          (item.number, number),
    ];
    final query = episodeSearch.text.trim().toLowerCase();
    if (!showEpisodeSearch || query.isEmpty) {
      return all.where((item) => item.$1 == selectedSeason).toList();
    }
    final explicit = RegExp(
      r's(?:eason)?\s*(\d+)\s*e(?:p(?:isode)?)?\s*(\d+)',
    ).firstMatch(query);
    if (explicit != null) {
      final wantedSeason = int.parse(explicit.group(1)!);
      final wantedEpisode = int.parse(explicit.group(2)!);
      return all
          .where(
            (item) => item.$1 == wantedSeason && item.$2 == wantedEpisode,
          )
          .toList();
    }
    final number = int.tryParse(query);
    if (number != null) {
      return all.where((item) => item.$2 == number).toList();
    }
    return all.where((item) {
      final label = 'season ${item.$1} episode ${item.$2}';
      return label.contains(query);
    }).toList();
  }

  Future<void> play(MovieTitle title, {SavedDownload? offline}) async {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => PlayerScreen(
              api: widget.api,
              library: widget.library,
              title: title,
              season: season,
              episode: episode,
              offline: offline,
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  Future<void> download(MovieTitle title) async {
    if (busy) return;
    final requestedSeason = season;
    final requestedEpisode = episode;
    final task = widget.library.taskFor(
      title,
      requestedSeason,
      requestedEpisode,
    );
    if (task.active) return;
    setState(() {
      busy = true;
      downloadLabel = 'Getting download options';
    });
    try {
      final playback = await widget.api.playback(
        title.path,
        requestedSeason,
        requestedEpisode,
      );
      if (!mounted) return;
      final choices = playback.streams
          .where((s) => s.format.toUpperCase() == 'MP4' && !s.locked)
          .toList();
      if (choices.isEmpty) {
        throw ApiException('No downloadable MP4 stream is available.');
      }
      setState(() => downloadLabel = null);
      final selected = await showModalBottomSheet<MovieStream>(
        context: context,
        builder: (_) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 12),
            children: [
              const ListTile(
                title: Text(
                  'Download quality',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                ),
              ),
              for (final stream in choices.reversed)
                ListTile(
                  leading: const Icon(
                    Icons.high_quality_rounded,
                    color: AppColors.accentBright,
                  ),
                  title: Text('${stream.resolution}p'),
                  subtitle: Text(
                    stream.size == null
                        ? 'MP4'
                        : '${(stream.size! / 1048576).round()} MB · MP4',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  onTap: () => Navigator.pop(context, stream),
                ),
            ],
          ),
        ),
      );
      if (selected == null || !mounted) return;
      setState(() => downloadLabel = 'Preparing download');
      MovieCaption? caption;
      try {
        final options = await widget.api.captions(
          title.path,
          selected.id,
          requestedSeason,
          requestedEpisode,
        );
        for (final option in options) {
          if (option.language.toLowerCase().startsWith('en')) {
            caption = option;
            break;
          }
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() => downloadLabel = null);
      final saved = await task.start(
        widget.api,
        widget.library,
        title,
        requestedSeason,
        requestedEpisode,
        selected,
        caption,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved == null
                  ? 'Download started. You can leave this screen; manage it in Downloads.'
                  : 'Already downloaded. To change quality, delete the saved copy from Downloads first.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          downloadLabel = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      top: false,
      child: FutureBuilder<MovieDetail>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done ||
              !snapshot.hasData) {
            return Scaffold(
              appBar: AppBar(title: const Text('Title details')),
              body: Center(
                child:
                    snapshot.connectionState == ConnectionState.done &&
                        snapshot.hasError
                    ? ErrorPanel(
                        error: snapshot.error!,
                        retry: () => setState(() {
                          future = loadDetail();
                        }),
                      )
                    : const MovieBoxLoader(label: 'Loading details'),
              ),
            );
          }
          final detail = snapshot.data!;
          final title = detail.title;
          final task = widget.library.taskFor(title, season, episode);
          final watch =
              widget.library.history[viewingKey(title.path, season, episode)];
          final saved =
              widget.library.downloads[viewingKey(title.path, season, episode)];
          final bookmarked = widget.library.bookmarks.containsKey(title.path);
          final hasOffline = saved != null && File(saved.path).existsSync();
          final rating = title.rating?.trim();
          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 280,
                pinned: true,
                backgroundColor: AppColors.background,
                surfaceTintColor: Colors.transparent,
                title: const Text('Title details'),
                leading: Padding(
                  padding: const EdgeInsets.all(8),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xBB08090D),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: IconButton(
                      tooltip: 'Back',
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.arrow_back_rounded, size: 20),
                      onPressed: () => Navigator.maybePop(context),
                    ),
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xBB08090D),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: bookmarked
                              ? AppColors.borderAccent
                              : AppColors.border,
                        ),
                      ),
                      child: IconButton(
                        tooltip: bookmarked ? 'Remove bookmark' : 'Bookmark',
                        icon: Icon(
                          bookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          color: bookmarked
                              ? AppColors.accentBright
                              : AppColors.textPrimary,
                          size: 20,
                        ),
                        onPressed: () async {
                          await widget.library.toggleBookmark(title);
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      Artwork(
                        url: title.backdrop ?? title.poster,
                        width: 1080,
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0x9908090D),
                              Colors.transparent,
                              Color(0xD908090D),
                              AppColors.background,
                            ],
                            stops: [0.0, 0.35, 0.8, 1.0],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (title.poster != null &&
                              title.poster!.isNotEmpty) ...[
                            DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: AppRadii.mdAll,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: ClipRRect(
                                borderRadius: AppRadii.mdAll,
                                child: SizedBox(
                                  width: 88,
                                  height: 132,
                                  child: Artwork(
                                    url: title.poster,
                                    width: 320,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title.title,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineMedium,
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (title.kind.isNotEmpty)
                                      MetaPill(
                                        label: title.kind.toUpperCase(),
                                        accent: true,
                                      ),
                                    if (rating != null && rating.isNotEmpty)
                                      RatingBadge(rating: rating),
                                    for (final genre in title.genres.take(3))
                                      MetaPill(label: genre),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed:
                              title.available &&
                                  (detail.seasons.isEmpty || episode > 0)
                              ? () => play(
                                  title,
                                  offline: hasOffline ? saved : null,
                                )
                              : null,
                          icon: const Icon(Icons.play_arrow_rounded, size: 22),
                          label: Text(
                            watch == null
                                ? 'Play'
                                : 'Continue at ${Duration(seconds: watch.positionSeconds).inMinutes} min',
                          ),
                        ),
                      ),
                      if (detail.seasons.isNotEmpty && episode == 0)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'Choose an episode to play or download.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed:
                              busy ||
                                  task.active ||
                                  !title.available ||
                                  (detail.seasons.isNotEmpty && episode == 0)
                              ? null
                              : () => download(title),
                          icon: downloadLabel == null
                              ? const Icon(Icons.download_outlined, size: 20)
                              : const SizedBox.shrink(),
                          label: downloadLabel == null
                              ? const Text('Download MP4')
                              : MovieBoxLoader(
                                  label: downloadLabel!,
                                  compact: true,
                                ),
                        ),
                      ),
                      if (hasOffline)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: TextButton.icon(
                            onPressed: () => play(title, offline: saved),
                            icon: const Icon(
                              Icons.offline_pin_rounded,
                              color: AppColors.success,
                              size: 19,
                            ),
                            label: Text(
                              'Play downloaded ${saved.resolution}p',
                              style: const TextStyle(color: AppColors.success),
                            ),
                          ),
                        ),
                      AnimatedBuilder(
                        animation: task,
                        builder: (_, _) =>
                            task.complete ||
                                task.cancelled ||
                                (!task.active && task.error == null)
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: GlassSurface(
                                  padding: const EdgeInsets.all(14),
                                  color: AppColors.surface,
                                  child: DownloadControls(task: task),
                                ),
                              ),
                      ),
                      const SizedBox(height: 18),
                      GlassSurface(
                        padding: const EdgeInsets.all(16),
                        color: AppColors.surface,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'OVERVIEW',
                              style: TextStyle(
                                color: AppColors.accentBright,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              title.description.isEmpty
                                  ? 'No synopsis available.'
                                  : title.description,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (detail.seasons.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            const Expanded(
                              child: SectionHeading(
                                'Episodes',
                                padding: EdgeInsets.zero,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Find episode',
                              icon: Icon(
                                showEpisodeSearch
                                    ? Icons.close_rounded
                                    : Icons.search_rounded,
                                color: AppColors.accentBright,
                              ),
                              onPressed: () => setState(() {
                                showEpisodeSearch = !showEpisodeSearch;
                                if (!showEpisodeSearch) episodeSearch.clear();
                              }),
                            ),
                          ],
                        ),
                        if (showEpisodeSearch) ...[
                          const SizedBox(height: 8),
                          TextField(
                            controller: episodeSearch,
                            keyboardType: TextInputType.text,
                            decoration: const InputDecoration(
                              hintText: 'Episode number, or S2 E4',
                              prefixIcon: Icon(Icons.search_rounded),
                              isDense: true,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                        const SizedBox(height: 10),
                        GlassSurface(
                          color: AppColors.surfaceElevated,
                          borderRadius: AppRadii.mdAll,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              dropdownColor: AppColors.surfaceElevated,
                              value:
                                  detail.seasons.any((s) => s.number == season)
                                  ? season
                                  : detail.seasons.first.number,
                              items: [
                                for (final s in detail.seasons)
                                  DropdownMenuItem(
                                    value: s.number,
                                    child: Text('Season ${s.number}'),
                                  ),
                              ],
                              onChanged: (value) => setState(() {
                                season = value!;
                                episode = 1;
                              }),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Builder(
                          builder: (context) {
                            final matches = visibleEpisodes(detail);
                            final searching =
                                showEpisodeSearch &&
                                episodeSearch.text.trim().isNotEmpty;
                            if (matches.isEmpty) {
                              return const Padding(
                                padding: EdgeInsets.only(top: 8),
                                child: Text(
                                  'No episode matches that.',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              );
                            }
                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final item in matches)
                                  ChoiceChip(
                                    label: Text(
                                      searching
                                          ? 'S${item.$1} E${item.$2}'
                                          : '${item.$2}',
                                    ),
                                    selected:
                                        episode == item.$2 &&
                                        season == item.$1,
                                    onSelected: (_) => setState(() {
                                      season = item.$1;
                                      episode = item.$2;
                                    }),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                      if (detail.dubs.isNotEmpty) ...[
                        const SectionHeading(
                          'Other audio versions',
                          padding: EdgeInsets.fromLTRB(0, 24, 0, 10),
                        ),
                        GlassSurface(
                          color: AppColors.surface,
                          child: Column(
                            children: [
                              for (var i = 0; i < detail.dubs.length; i++) ...[
                                if (i > 0) const Divider(),
                                ListTile(
                                  leading: const Icon(
                                    Icons.translate_rounded,
                                    color: AppColors.accentBright,
                                    size: 20,
                                  ),
                                  title: Text(detail.dubs[i].title),
                                  trailing: const Icon(
                                    Icons.chevron_right_rounded,
                                  ),
                                  onTap: () => openTitle(
                                    context,
                                    widget.api,
                                    widget.library,
                                    detail.dubs[i],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: FutureBuilder<MoviePage>(
                  future: recommendations,
                  builder: (_, result) =>
                      result.hasData && result.data!.items.isNotEmpty
                      ? MovieRow(
                          'You might also like',
                          result.data!.items,
                          (item) => openTitle(
                            context,
                            widget.api,
                            widget.library,
                            item,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          );
        },
      ),
    ),
  );
}

class LibraryScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  const LibraryScreen({super.key, required this.api, required this.library});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  @override
  void initState() {
    super.initState();
    widget.library.addListener(refresh);
  }

  @override
  void dispose() {
    widget.library.removeListener(refresh);
    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  int _totalSavedBytes(List<SavedDownload> downloads) {
    var total = 0;
    for (final entry in downloads) {
      try {
        final video = File(entry.path);
        if (video.existsSync()) total += video.lengthSync();
        if (entry.subtitlePath != null) {
          final sub = File(entry.subtitlePath!);
          if (sub.existsSync()) total += sub.lengthSync();
        }
      } catch (_) {}
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final downloads = widget.library.downloads.values
        .toList()
        .reversed
        .toList();
    final activeTasks = widget.library.downloadTasks.values
        .where((task) => !task.complete && !task.cancelled && task.active)
        .toList();
    final failedTasks = widget.library.downloadTasks.values
        .where(
          (task) =>
              !task.complete &&
              !task.cancelled &&
              !task.active &&
              task.error != null,
        )
        .toList();
    final history = latestWatchEntries(widget.library.history.values);
    final totalBytes = _totalSavedBytes(downloads);

    return AmbientGlowBackdrop(
      alignment: const Alignment(0.85, -0.9),
      child: ListView(
        padding: EdgeInsets.only(bottom: _bottomNavPadding(context)),
        children: [
          const ScreenHeader(
            'Downloads',
            subtitle: 'Offline videos and active transfers',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: GlassSurface(
              padding: const EdgeInsets.all(16),
              color: AppColors.surfaceElevated,
              borderColor: AppColors.borderAccent,
              child: Row(
                children: [
                  Expanded(
                    child: _StorageStat(
                      label: 'Saved',
                      value: '${downloads.length}',
                      icon: Icons.download_done_rounded,
                    ),
                  ),
                  Container(width: 1, height: 34, color: AppColors.border),
                  Expanded(
                    child: _StorageStat(
                      label: 'Active',
                      value: '${activeTasks.length}',
                      icon: Icons.downloading_rounded,
                    ),
                  ),
                  Container(width: 1, height: 34, color: AppColors.border),
                  Expanded(
                    child: _StorageStat(
                      label: 'Storage',
                      value: _formatBytes(totalBytes),
                      icon: Icons.storage_rounded,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GlassSurface(
              padding: const EdgeInsets.all(13),
              color: AppColors.surface,
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notifications_active_outlined,
                    size: 18,
                    color: AppColors.accentBright,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Downloads continue in the background. Android notifications show progress. '
                      'If your device stops a transfer, reopen MovieBox to recover it.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (activeTasks.isNotEmpty) ...[
            const SectionHeading('Active downloads'),
            for (final task in activeTasks)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: GlassSurface(
                  padding: const EdgeInsets.all(16),
                  color: AppColors.surfaceElevated,
                  borderColor: AppColors.borderAccent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${task.title.title}${task.season > 0 ? ' · S${task.season} E${task.episode}' : ''}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DownloadControls(task: task),
                    ],
                  ),
                ),
              ),
          ],
          if (failedTasks.isNotEmpty) ...[
            const SectionHeading('Failed downloads'),
            for (final task in failedTasks)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: GlassSurface(
                  padding: const EdgeInsets.all(16),
                  color: AppColors.surfaceElevated,
                  borderColor: const Color(0x55F87171),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${task.title.title}${task.season > 0 ? ' · S${task.season} E${task.episode}' : ''}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DownloadControls(task: task),
                    ],
                  ),
                ),
              ),
          ],
          const SectionHeading('Saved on this device'),
          if (downloads.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GlassSurface(
                padding: const EdgeInsets.all(20),
                color: AppColors.surface,
                child: const Row(
                  children: [
                    Icon(
                      Icons.folder_off_outlined,
                      size: 28,
                      color: AppColors.textTertiary,
                    ),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'No downloads yet.',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Saved videos stay on this device.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          for (final entry in downloads)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: GlassSurface(
                color: AppColors.surface,
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                  leading: SizedBox(
                    width: 56,
                    height: 76,
                    child: ClipRRect(
                      borderRadius: AppRadii.smAll,
                      child: DownloadArtwork(
                        title: entry.title,
                        download: entry,
                      ),
                    ),
                  ),
                  title: Text(
                    entry.title.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${entry.resolution}p${entry.season > 0 ? ' · S${entry.season} E${entry.episode}' : ''} · ${entry.subtitlePath != null && File(entry.subtitlePath!).existsSync() ? 'Subtitles saved' : 'No subtitles'}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PlayerScreen(
                        api: widget.api,
                        library: widget.library,
                        title: entry.title,
                        season: entry.season,
                        episode: entry.episode,
                        offline: entry,
                      ),
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete download',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: const Text('Delete download?'),
                          content: Text(entry.title.title),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.danger,
                                foregroundColor: AppColors.background,
                              ),
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (yes == true) {
                        await widget.library.removeDownload(entry);
                      }
                    },
                  ),
                ),
              ),
            ),
          const SectionHeading('Continue Watching'),
          if (history.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GlassSurface(
                padding: const EdgeInsets.all(20),
                color: AppColors.surface,
                child: const Row(
                  children: [
                    Icon(
                      Icons.play_circle_outline_rounded,
                      size: 28,
                      color: AppColors.textTertiary,
                    ),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nothing in progress yet.',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Your place is saved as you watch.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          for (final entry in history)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: GlassSurface(
                color: AppColors.surface,
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  leading: SizedBox(
                    width: 56,
                    height: 76,
                    child: ClipRRect(
                      borderRadius: AppRadii.smAll,
                      child: DownloadArtwork(
                        title: entry.title,
                        download: widget.library.downloads[entry.key],
                      ),
                    ),
                  ),
                  title: Text(
                    entry.title.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 3),
                      Text(
                        '${entry.season > 0 ? 'S${entry.season} E${entry.episode} · ' : ''}${Duration(seconds: entry.positionSeconds).inMinutes} min watched',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: AppRadii.pillAll,
                        child: LinearProgressIndicator(
                          value: entry.durationSeconds <= 0
                              ? 0
                              : (entry.positionSeconds / entry.durationSeconds)
                                    .clamp(0.0, 1.0),
                          minHeight: 3.5,
                          backgroundColor: AppColors.surfaceHighlight,
                          color: AppColors.accentBright,
                        ),
                      ),
                    ],
                  ),
                  trailing: const Icon(
                    Icons.play_arrow_rounded,
                    color: AppColors.accentBright,
                  ),
                  onTap: () {
                    final saved = widget.library.downloads[entry.key];
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PlayerScreen(
                          api: widget.api,
                          library: widget.library,
                          title: entry.title,
                          season: entry.season,
                          episode: entry.episode,
                          offline:
                              saved != null && File(saved.path).existsSync()
                              ? saved
                              : null,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StorageStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _StorageStat({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 18, color: AppColors.accentBright),
      const SizedBox(height: 4),
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
      Text(
        label,
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
      ),
    ],
  );
}

class BookmarksScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  const BookmarksScreen({super.key, required this.api, required this.library});
  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  final filterController = TextEditingController();
  String kindFilter = 'all';

  @override
  void initState() {
    super.initState();
    widget.library.addListener(refresh);
  }

  @override
  void dispose() {
    filterController.dispose();
    widget.library.removeListener(refresh);
    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _removeBookmark(MovieTitle title) async {
    await widget.library.toggleBookmark(title);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "${title.title}" from Library.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => widget.library.toggleBookmark(title),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.library.bookmarks.values.toList().reversed.toList();
    final query = filterController.text.trim().toLowerCase();
    final filtered = all.where((item) {
      if (kindFilter != 'all' && item.kind.toLowerCase() != kindFilter) {
        return false;
      }
      if (query.isNotEmpty && !item.title.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();

    return AmbientGlowBackdrop(
      alignment: const Alignment(0.0, -1.0),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: ScreenHeader(
              'Library',
              subtitle: all.isEmpty
                  ? 'Your saved watchlist'
                  : '${all.length} saved title${all.length == 1 ? '' : 's'}',
            ),
          ),
          if (all.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: filterController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Filter saved titles',
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                        suffixIcon: filterController.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear filter',
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  filterController.clear();
                                  setState(() {});
                                },
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final filter in [
                          ('all', 'All'),
                          ('movie', 'Movies'),
                          ('series', 'Series'),
                        ])
                          ChoiceChip(
                            label: Text(filter.$2),
                            selected: kindFilter == filter.$1,
                            onSelected: (_) =>
                                setState(() => kindFilter = filter.$1),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (all.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 28, 18, 24),
                child: GlassSurface(
                  padding: const EdgeInsets.all(24),
                  color: AppColors.surface,
                  child: const Column(
                    children: [
                      Icon(
                        Icons.bookmarks_outlined,
                        size: 40,
                        color: AppColors.textTertiary,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'No bookmarks yet. Save titles from the watch page to find them here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (all.isNotEmpty && filtered.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: Text(
                    'No saved titles match that filter.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              ),
            ),
          if (filtered.isNotEmpty)
            TitleGrid(
              items: filtered,
              onTap: (title) =>
                  openTitle(context, widget.api, widget.library, title),
              badgeBuilder: (title) => InkWell(
                onTap: () => _removeBookmark(title),
                borderRadius: AppRadii.pillAll,
                child: Tooltip(
                  message: 'Remove bookmark',
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: const Color(0xCC08090D),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.borderAccent),
                    ),
                    child: const Icon(
                      Icons.bookmark_rounded,
                      size: 14,
                      color: AppColors.accentBright,
                    ),
                  ),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(height: _bottomNavPadding(context)),
          ),
        ],
      ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  final VoidCallback onSaved;
  final bool standalone;
  const SettingsScreen({
    super.key,
    required this.api,
    required this.library,
    required this.onSaved,
    this.standalone = false,
  });
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final address = TextEditingController();
  late final token = TextEditingController(text: widget.library.token);
  bool testing = false;
  bool saving = false;

  @override
  void dispose() {
    address.dispose();
    token.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (testing) return;
    final enteredAddress = address.text.trim();
    final raw = enteredAddress.isEmpty ? widget.library.server : enteredAddress;
    final accessToken = token.text.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      showError(context, 'Enter a full http:// or https:// server address.');
      return;
    }
    setState(() {
      testing = true;
      saving = false;
    });
    final candidate = MovieApi(baseUrl: raw, token: accessToken);
    try {
      await candidate.ping();
      if (!mounted) return;
      setState(() => saving = true);
      await widget.library.configure(raw, accessToken);
      if (!mounted) return;
      address.clear();
      widget.onSaved();
      if (mounted) {
        if (widget.standalone) {
          Navigator.pop(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Server connection saved.')),
          );
        }
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      candidate.close();
      if (mounted) {
        setState(() {
          testing = false;
          saving = false;
        });
      }
    }
  }

  void _showPrivacySheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Privacy',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 12),
              Text(
                '• Bookmarks, watch history, subtitle preferences, downloads metadata, '
                'and server settings are stored locally on your device.\n\n'
                '• No advertising SDKs, analytics, or user accounts are included.\n\n'
                '• Requests are sent only to your configured scraper API and upstream '
                'media/subtitle hosts returned by that API. Prefer HTTPS or a private VPN.',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = widget.standalone ? 28.0 : _bottomNavPadding(context);
    final captionPlace = widget.library.captionPlace;
    final captionSize = widget.library.captionSize.round();
    final captionOpacity = (widget.library.captionOpacity * 100).round();
    final captionLang = widget.library.captionLanguage ?? 'Auto (English)';

    final content = AmbientGlowBackdrop(
      alignment: const Alignment(-0.85, -0.95),
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 14, 16, bottomPad),
        children: [
          if (!widget.standalone)
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Settings',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Network, playback, downloads, and notices',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          const SectionHeading(
            'Network & API configuration',
            padding: EdgeInsets.fromLTRB(2, 6, 2, 10),
          ),
          GlassSurface(
            padding: const EdgeInsets.all(18),
            color: AppColors.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Connect to your scraper',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your server address is hidden. Leave this field blank to keep your current connection, or enter a new address to change it.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: address,
                  enabled: !testing,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'API address',
                    hintText: 'Enter a new server address',
                    prefixIcon: Icon(Icons.dns_outlined),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: token,
                  enabled: !testing,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'API token (if configured)',
                    prefixIcon: Icon(Icons.key_outlined),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: testing ? null : save,
                    child: testing
                        ? MovieBoxLoader(
                            label: saving ? 'Saving connection' : 'Connecting',
                            compact: true,
                          )
                        : const Text('Connect and save'),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Use this app and server only on a trusted network or private VPN.',
                  style: TextStyle(
                    color: AppColors.textTertiary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SectionHeading(
            'Appearance & Playback',
            padding: EdgeInsets.fromLTRB(2, 22, 2, 10),
          ),
          const GlassSurface(
            color: AppColors.surface,
            child: ListTile(
              leading: Icon(
                Icons.dark_mode_outlined,
                color: AppColors.accentBright,
              ),
              title: Text('Theme'),
              subtitle: Text(
                'AMOLED Dark (#08090D)',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ),
          const SizedBox(height: 8),
          GlassSurface(
            color: AppColors.surface,
            child: ListTile(
              leading: const Icon(
                Icons.subtitles_outlined,
                color: AppColors.accentBright,
              ),
              title: const Text('Saved subtitle style'),
              subtitle: Text(
                '$captionLang · $captionPlace · ${captionSize}px · $captionOpacity% backdrop',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              trailing: TextButton(
                onPressed: () async {
                  await widget.library.saveCaptionStyle(
                    place: 'bottom',
                    opacity: 0.75,
                    size: 18,
                  );
                  if (!context.mounted) return;
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Subtitle style reset to defaults.'),
                    ),
                  );
                },
                child: const Text('Reset'),
              ),
            ),
          ),
          const SectionHeading(
            'Downloads',
            padding: EdgeInsets.fromLTRB(2, 22, 2, 10),
          ),
          GlassSurface(
            color: AppColors.surface,
            child: ListTile(
              leading: const Icon(
                Icons.download_for_offline_outlined,
                color: AppColors.accentBright,
              ),
              title: const Text('Background transfers'),
              subtitle: Text(
                '${widget.library.downloads.length} saved item${widget.library.downloads.length == 1 ? '' : 's'} on this device. Notifications show progress while downloading.',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ),
          const SectionHeading(
            'About, Credits & License',
            padding: EdgeInsets.fromLTRB(2, 22, 2, 10),
          ),
          GlassSurface(
            color: AppColors.surface,
            child: ListTile(
              leading: const Icon(
                Icons.info_outline_rounded,
                color: AppColors.accentBright,
              ),
              title: const Text('Credits and licenses'),
              subtitle: const Text(
                'Movie Box by R3AP3R Editz',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CreditsScreen(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          GlassSurface(
            color: AppColors.surface,
            child: ListTile(
              leading: const Icon(
                Icons.privacy_tip_outlined,
                color: AppColors.accentBright,
              ),
              title: const Text('Privacy'),
              subtitle: const Text(
                'Local storage, network requests, and no ads',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _showPrivacySheet,
            ),
          ),
          const SizedBox(height: 18),
          const DonateButton(),
          const SizedBox(height: 10),
          const Text(
            'Donations are optional and do not unlock features. Opens an external support page; review its public donor notice before donating.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
    return widget.standalone
        ? Scaffold(
            appBar: AppBar(title: const Text('Server settings')),
            body: SafeArea(child: content),
          )
        : content;
  }
}
