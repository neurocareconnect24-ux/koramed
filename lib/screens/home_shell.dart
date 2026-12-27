import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../theme/app_theme.dart';
import 'copilot/copilot_screen.dart';
import 'history/history_screen.dart';
import 'patients/patients_screen.dart';
import 'prescription/prescriptions_list_screen.dart';
import 'profile/profile_screen.dart';

class HomeShellController extends GetxController {
  final RxInt currentIndex = 0.obs;

  void changeTab(int index) {
    currentIndex.value = index;
  }
}

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    final HomeShellController shellController = Get.put(HomeShellController());

    const List<Widget> pages = [
      CopilotScreen(),
      PrescriptionsListScreen(),
      PatientsScreen(),
      HistoryScreen(),
      ProfileScreen(),
    ];

    return Obx(
      () => Scaffold(
        body: IndexedStack(
          index: shellController.currentIndex.value,
          children: pages,
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: shellController.currentIndex.value,
          backgroundColor: Colors.white,
          indicatorColor: AppColors.primaryLight,
          onDestinationSelected: shellController.changeTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.mic_none_rounded),
              selectedIcon: Icon(Icons.mic_rounded, color: AppColors.primaryDark),
              label: 'Consultation',
            ),
            NavigationDestination(
              icon: Icon(Icons.medication_outlined),
              selectedIcon: Icon(
                Icons.medication_rounded,
                color: AppColors.primaryDark,
              ),
              label: 'Ordonnances',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_outline_rounded),
              selectedIcon: Icon(
                Icons.people_alt_rounded,
                color: AppColors.primaryDark,
              ),
              label: 'Patients',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_rounded),
              selectedIcon: Icon(
                Icons.history_rounded,
                color: AppColors.primaryDark,
              ),
              label: 'Historique',
            ),
            NavigationDestination(
              icon: Icon(Icons.badge_outlined),
              selectedIcon: Icon(
                Icons.badge_rounded,
                color: AppColors.primaryDark,
              ),
              label: 'Profil & PDF',
            ),
          ],
        ),
      ),
    );
  }
}
