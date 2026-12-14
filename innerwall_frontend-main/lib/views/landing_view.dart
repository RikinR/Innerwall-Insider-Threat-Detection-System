import 'package:flutter/material.dart';
import 'package:innerwall_frontend/views/home_screen.dart';
import 'package:innerwall_frontend/views/insights_screen.dart';
import 'package:innerwall_frontend/views/settings_screen.dart';
import 'package:sidebar_with_animation/animated_side_bar.dart';

class LandingViewView extends StatefulWidget {
  const LandingViewView({super.key});

  @override
  State<LandingViewView> createState() => _LandingViewViewState();
}

class _LandingViewViewState extends State<LandingViewView> {
  int selectedIndex = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  final Color themeColor = const Color.fromARGB(255, 79, 209, 197);

  final List<Widget> pages = const [
    HomeScreenView(),
    InsightsScreenView(),
    SettingsScreenView(),
  ];

  final List<Map<String, dynamic>> navItems = [
    {'icon': Icons.home_rounded, 'label': 'Home'},
    {'icon': Icons.account_balance_wallet, 'label': 'Insights'},
    {'icon': Icons.settings, 'label': 'Settings'},
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;

        final isMobile = screenWidth < 600;
        final isTablet = screenWidth >= 600 && screenWidth < 1024;
        final isLargeScreen = screenWidth >= 1440;

        final double sidebarWidth = isMobile
            ? 70
            : isTablet
            ? 200
            : isLargeScreen
            ? 320
            : 280;

        final EdgeInsets contentPadding = isMobile
            ? const EdgeInsets.all(12)
            : isTablet
            ? const EdgeInsets.all(16)
            : const EdgeInsets.all(20);

        return Scaffold(
          key: isMobile ? _scaffoldKey : null,
          appBar: isMobile
              ? AppBar(
                  backgroundColor: Colors.white,
                  elevation: 2,
                  leading: IconButton(
                    icon: Icon(Icons.menu, color: themeColor),
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                  ),
                  title: Text(
                    navItems[selectedIndex]['label'],
                    style: TextStyle(
                      color: Colors.grey.shade800,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              : null,
          drawer: isMobile ? _buildMobileDrawer() : null,
          body: Row(
            children: [
              // Hide sidebar on mobile, show drawer instead
              if (!isMobile)
                SideBarAnimated(
                  onTap: (i) => setState(() => selectedIndex = i),
                  widthSwitch: sidebarWidth,
                  sideBarColor: Colors.white,
                  splashColor: themeColor,
                  animatedContainerColor: themeColor,
                  hoverColor: themeColor.withAlpha(50),
                  floatingAnimationDuration: const Duration(milliseconds: 300),
                  mainLogoImage: 'assets/splash/app_logo.png',
                  sideBarAnimationDuration: const Duration(milliseconds: 200),
                  sidebarItems: [
                    SideBarItem(
                      iconSelected: Icons.home_rounded,
                      iconUnselected: Icons.home_outlined,
                      text: isMobile ? '' : 'Home',
                    ),
                    SideBarItem(
                      iconSelected: Icons.account_balance_wallet,
                      iconUnselected: Icons.account_balance_wallet_outlined,
                      text: isMobile ? '' : 'Insights',
                    ),
                    SideBarItem(
                      iconSelected: Icons.settings,
                      iconUnselected: Icons.settings_outlined,
                      text: isMobile ? '' : 'Settings',
                    ),
                  ],
                ),

              // Main Content Area
              Expanded(
                child: Container(
                  color: Colors.grey.shade50,
                  padding: contentPadding,
                  child: IndexedStack(index: selectedIndex, children: pages),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMobileDrawer() {
    return Drawer(
      width: 280,
      backgroundColor: Colors.white,
      child: Column(
        children: [
          // Header
          Container(
            height: 160,
            width: double.infinity,
            color: themeColor,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // App Logo
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.white,
                    child: Image.asset(
                      'assets/splash/app_logo.png',
                      width: 40,
                      height: 40,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'InnerWall',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Navigation Items
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(top: 20),
              itemCount: navItems.length,
              itemBuilder: (context, index) {
                final item = navItems[index];
                return ListTile(
                  leading: Icon(
                    item['icon'],
                    color: selectedIndex == index
                        ? themeColor
                        : Colors.grey.shade600,
                  ),
                  title: Text(
                    item['label'],
                    style: TextStyle(
                      color: selectedIndex == index
                          ? themeColor
                          : Colors.grey.shade800,
                      fontWeight: selectedIndex == index
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                  selected: selectedIndex == index,
                  selectedTileColor: themeColor.withAlpha(30),
                  onTap: () {
                    setState(() => selectedIndex = index);
                    Navigator.pop(context); // Close drawer
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
