import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

OverlayEntry? _activeToastEntry;

/// Menutup notifikasi melayang dalam aplikasi yang sedang aktif (jika ada).
void dismissAppToast() {
  final entry = _activeToastEntry;
  _activeToastEntry = null;
  if (entry != null && entry.mounted) {
    entry.remove();
  }
}

/// Menampilkan notifikasi kecil berwarna putih di bagian atas layar dengan
/// ikon kontekstual dan tombol aksi opsional (mis. "Tambah Pesan").
void showAppToast(
  BuildContext context, {
  required String message,
  required IconData icon,
  Color accentColor = CuakColors.primaryStrong,
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
}) {
  dismissAppToast();

  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger != null) {
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text(message),
          action: actionLabel != null && onAction != null
              ? SnackBarAction(label: actionLabel, onPressed: onAction)
              : null,
        ),
      );
    }
    return;
  }

  final effectiveDuration =
      duration ?? Duration(seconds: actionLabel != null ? 4 : 3);

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (overlayContext) => _TopToastHost(
      message: message,
      icon: icon,
      accentColor: accentColor,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: effectiveDuration,
      onDismissed: () {
        if (identical(_activeToastEntry, entry)) {
          _activeToastEntry = null;
        }
        if (entry.mounted) {
          entry.remove();
        }
      },
    ),
  );

  _activeToastEntry = entry;
  overlay.insert(entry);
}

class _TopToastHost extends StatefulWidget {
  const _TopToastHost({
    required this.message,
    required this.icon,
    required this.accentColor,
    required this.duration,
    required this.onDismissed,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData icon;
  final Color accentColor;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final VoidCallback onDismissed;

  @override
  State<_TopToastHost> createState() => _TopToastHostState();
}

class _TopToastHostState extends State<_TopToastHost>
    with TickerProviderStateMixin {
  late final AnimationController _enterController;
  late final AnimationController _lifeController;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _enterController, curve: Curves.easeOutCubic),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _enterController,
      curve: Curves.easeOut,
    );

    _lifeController = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _closeToast();
        }
      });

    _enterController.forward();
    _lifeController.forward();
  }

  Future<void> _closeToast() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    await _enterController.reverse();
    if (mounted) {
      widget.onDismissed();
    }
  }

  @override
  void dispose() {
    _lifeController.dispose();
    _enterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;

    return Positioned(
      top: topPadding + 10,
      left: 16,
      right: 16,
      child: Align(
        alignment: Alignment.topCenter,
        child: SlideTransition(
          position: _slideAnimation,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Dismissible(
              key: ValueKey('${widget.message}-${widget.hashCode}'),
              direction: DismissDirection.up,
              onDismissed: (_) => widget.onDismissed(),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Material(
                  type: MaterialType.transparency,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: CuakColors.navy.withValues(alpha: 0.14),
                          blurRadius: 20,
                          spreadRadius: -4,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.96),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.06),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color:
                                      widget.accentColor.withValues(alpha: 0.13),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  widget.icon,
                                  size: 16,
                                  color: widget.accentColor,
                                ),
                              ),
                              const SizedBox(width: 9),
                              Flexible(
                                child: Text(
                                  widget.message,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: CuakColors.obsidian,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              if (widget.actionLabel != null &&
                                  widget.onAction != null) ...[
                                const SizedBox(width: 8),
                                InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () {
                                    widget.onDismissed();
                                    widget.onAction?.call();
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: widget.accentColor
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      widget.actionLabel!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: widget.accentColor,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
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
        ),
      ),
    );
  }
}
