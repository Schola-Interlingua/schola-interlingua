import '../../app_state.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../theme/app_theme.dart';
import '../../widgets/app_logo.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static final _scrollPositions = PageStorageBucket();
  bool _scrollLocked = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool compact = constraints.maxWidth < 430;
        final double horizontalPadding = compact ? 12 : 16;
        final wide = constraints.maxWidth >= 900;
        final path = GoRouterState.of(context).uri.path;
        final double maxWidth = switch (path) {
          '/review' || '/practica' || '/settings' => 800,
          '/jocos' => 1040,
          _ when path.startsWith('/jocos/') => 800,
          _ when path.endsWith('/quiz') || path.startsWith('/appendix/') => 800,
          _ => 1120,
        };

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: <Widget>[
              const _AmbientBackground(),
              Column(
                children: <Widget>[
                  const _Header(),
                  Expanded(
                    child: NotificationListener<AppShellScrollLockNotification>(
                      onNotification:
                          (AppShellScrollLockNotification notification) {
                            if (_scrollLocked == notification.locked) {
                              return true;
                            }
                            setState(() {
                              _scrollLocked = notification.locked;
                            });
                            return true;
                          },
                      child: PageStorage(
                        bucket: _scrollPositions,
                        child: SingleChildScrollView(
                          key: PageStorageKey(
                            'shell-scroll-${GoRouterState.of(context).uri.path}',
                          ),
                          physics: _scrollLocked
                              ? const NeverScrollableScrollPhysics()
                              : null,
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding,
                            compact ? 18 : 24,
                            horizontalPadding,
                            24,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: maxWidth),
                              child: widget.child,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!wide && MediaQuery.viewInsetsOf(context).bottom == 0)
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(12, 4, 12, 8),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 600),
                          child: const _Navigation(),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class AppShellScrollLockNotification extends Notification {
  const AppShellScrollLockNotification({required this.locked});

  final bool locked;
}

class _AmbientBackground extends StatelessWidget {
  const _AmbientBackground();

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [
                    AppTheme.darkBackgroundSecondary,
                    AppTheme.darkBackground,
                  ]
                : const [AppTheme.backgroundSecondary, AppTheme.background],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool compact = MediaQuery.sizeOf(context).width < 560;

    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Material(
      color: AppTheme.cardColor(context),
      shape: Border(bottom: BorderSide(color: AppTheme.borderColor(context))),
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1152),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: compact ? 4 : 10,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => context.go('/'),
                      child: Row(
                        children: [
                          AppLogo(
                            size: compact ? 38 : 44,
                            padding: const EdgeInsets.all(3),
                            radius: 11,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Schola Interlingua',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppTheme.textColor(context),
                                fontSize: compact ? 18 : 21,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.55,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (wide) const SizedBox(width: 500, child: _Navigation()),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: dark ? 'Modo clar' : 'Modo obscur',
                    onPressed: AppStateScope.of(context).toggleDarkMode,
                    icon: Icon(
                      dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData({
    required this.label,
    required this.icon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final String route;
}

class _Navigation extends StatelessWidget {
  const _Navigation();

  @override
  Widget build(BuildContext context) {
    final String location = GoRouterState.of(context).uri.path;
    final bool compact = MediaQuery.sizeOf(context).width < 430;
    final List<_NavItemData> items = <_NavItemData>[
      const _NavItemData(label: 'Domo', icon: Icons.home_rounded, route: '/'),
      const _NavItemData(
        label: 'Studiar',
        icon: Icons.school_rounded,
        route: '/course',
      ),
      const _NavItemData(
        label: 'Jocos',
        icon: Icons.extension_rounded,
        route: '/jocos',
      ),
      const _NavItemData(
        label: 'Config',
        icon: Icons.tune_rounded,
        route: '/settings',
      ),
    ];

    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: wide
          ? null
          : BoxDecoration(
              color: AppTheme.cardColor(context),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.borderColor(context)),
              boxShadow: AppTheme.glassShadow(context),
            ),
      child: Row(
        children: items.map((item) {
          final bool selected =
              location == item.route ||
              (item.route == '/course' &&
                  (location == '/review' ||
                      location == '/practica' ||
                      location.startsWith('/dialogos') ||
                      location.startsWith('/course') ||
                      location.startsWith('/decks') ||
                      location.startsWith('/level/') ||
                      location.startsWith('/lesson/') ||
                      location.startsWith('/session/') ||
                      location.startsWith('/reading/') ||
                      location.startsWith('/appendix/'))) ||
              (item.route == '/jocos' && location.startsWith('/jocos')) ||
              (item.route == '/settings' && location.startsWith('/settings'));
          return Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 4),
              child: _BottomNavButton(
                item: item,
                selected: selected,
                compact: compact,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _BottomNavButton extends StatelessWidget {
  const _BottomNavButton({
    required this.item,
    required this.selected,
    required this.compact,
  });

  final _NavItemData item;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.go(item.route),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 10,
            vertical: compact ? 7 : 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: selected ? AppTheme.primaryLight : Colors.transparent,
          ),
          child: Flex(
            direction: wide ? Axis.horizontal : Axis.vertical,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                item.icon,
                size: 21,
                color: selected
                    ? Colors.white
                    : AppTheme.mutedTextColor(context),
              ),
              SizedBox(width: 7, height: compact ? 3 : 5),
              Flexible(
                fit: FlexFit.loose,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: selected
                          ? Colors.white
                          : AppTheme.mutedTextColor(context),
                      fontWeight: FontWeight.w700,
                      fontSize: compact ? 12 : 14,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
