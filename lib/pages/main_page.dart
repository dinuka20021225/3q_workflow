import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/pages/navigation_pages/finished_project_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/home_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/ongoing_project_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/users_page.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class MainPage extends StatefulWidget {
  final int initialTabIndex;
  const MainPage({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTabIndex;
  }

  final List<Widget> _pages = [
    HomePage(),
    OngoingProjectPage(),
    CreateProjectPage(),
    FinishedProjectPage(),
    UsersPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppColors.whiteColor,
        elevation: 8,
        selectedItemColor: AppColors.blackColor,
        unselectedItemColor: AppColors.greyColor,
        selectedFontSize: 17,
        unselectedFontSize: 11,
        iconSize: 20,
        showUnselectedLabels: false,
        currentIndex: _currentIndex,
        onTap: (value) {
          setState(() {
            _currentIndex = value;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: FaIcon(
              FontAwesomeIcons.houseChimney,
            ),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: FaIcon(
              FontAwesomeIcons.listCheck,
            ),
            label: 'Ongoing',
          ),
          BottomNavigationBarItem(
            icon: FaIcon(
              FontAwesomeIcons.plus,
              size: 36,
            ),
            label: 'Create',
          ),
          BottomNavigationBarItem(
            icon: FaIcon(
              FontAwesomeIcons.circleCheck,
            ),
            label: 'Finished',
          ),
          BottomNavigationBarItem(
            icon: FaIcon(
              FontAwesomeIcons.users,
            ),
            label: 'Users',
          ),
        ],
      ),
    );
  }
}
