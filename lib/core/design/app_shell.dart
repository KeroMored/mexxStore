import 'package:flutter/material.dart';
import 'app_tokens.dart';

/// ✅ وجهة واحدة في قائمة التنقل.
class AppDestination {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const AppDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });
}

/// ✅ هيكل التطبيق: شريط جانبي ثابت على الشاشات العريضة (سطح المكتب)،
/// وشريط تنقل سفلي في النوافذ الضيقة. الصفحات نفسها لا تتغير.
class AppShell extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<AppDestination> destinations;
  final Widget child;
  final String userName;
  final String userRole;

  const AppShell({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.destinations,
    required this.child,
    required this.userName,
    required this.userRole,
  });

  static const double sidebarWidth = 236;
  static const double wideBreakpoint = 980;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= wideBreakpoint;

        if (!isWide) {
          return Scaffold(
            body: child,
            bottomNavigationBar: NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: onSelect,
              destinations: [
                for (final d in destinations)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label,
                  ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppPalette.canvas,
          body: Row(
            children: [
              _SideNav(
                destinations: destinations,
                selectedIndex: selectedIndex,
                onSelect: onSelect,
                userName: userName,
                userRole: userRole,
              ),
              Expanded(
                child: Container(
                  color: AppPalette.canvas,
                  child: child,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SideNav extends StatelessWidget {
  final List<AppDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final String userName;
  final String userRole;

  const _SideNav({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelect,
    required this.userName,
    required this.userRole,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppShell.sidebarWidth,
      color: AppPalette.sidebar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ===== الهوية =====
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xl, AppSpace.lg, AppSpace.lg),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppPalette.brand, AppPalette.brandDeep],
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.storefront, color: Colors.white, size: 22),
                ),
                const SizedBox(width: AppSpace.md),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MeXX',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                    Text(
                      'إدارة المتجر',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppPalette.sidebarMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ===== القائمة =====
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.sm),
            child: Text(
              'القائمة الرئيسية',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppPalette.sidebarMuted.withValues(alpha: 0.85),
                letterSpacing: 0.6,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              itemCount: destinations.length,
              itemBuilder: (context, index) {
                return _SideNavItem(
                  destination: destinations[index],
                  selected: index == selectedIndex,
                  onTap: () => onSelect(index),
                );
              },
            ),
          ),

          // ===== المستخدم =====
          Container(
            margin: const EdgeInsets.all(AppSpace.md),
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(
              color: AppPalette.sidebarRaised,
              borderRadius: AppRadius.mdAll,
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: AppPalette.brand,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    userName.trim().isEmpty ? '؟' : userName.trim().characters.first,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.sidebarInk,
                        ),
                      ),
                      Text(
                        userRole,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.5, color: AppPalette.sidebarMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SideNavItem extends StatefulWidget {
  final AppDestination destination;
  final bool selected;
  final VoidCallback onTap;

  const _SideNavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_SideNavItem> createState() => _SideNavItemState();
}

class _SideNavItemState extends State<_SideNavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final background = selected
        ? AppPalette.sidebarRaised
        : (_hovered ? AppPalette.sidebarRaised.withValues(alpha: 0.55) : Colors.transparent);
    final foreground = selected ? Colors.white : AppPalette.sidebarMuted;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: background,
          borderRadius: AppRadius.smAll,
          child: InkWell(
            borderRadius: AppRadius.smAll,
            onTap: widget.onTap,
            child: SizedBox(
              height: 42,
              child: Row(
                children: [
                  const SizedBox(width: 10),
                  Icon(
                    selected ? widget.destination.selectedIcon : widget.destination.icon,
                    size: 19,
                    color: selected ? AppPalette.brand : foreground,
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Text(
                      widget.destination.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                  ),
                  if (selected)
                    Container(
                      width: 3,
                      height: 20,
                      decoration: BoxDecoration(
                        color: AppPalette.brand,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
