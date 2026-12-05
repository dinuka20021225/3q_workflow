import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_note_tab.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_tab.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lottie/lottie.dart';

class CreateProjectPage extends StatefulWidget {
  const CreateProjectPage({super.key});

  @override
  State<CreateProjectPage> createState() => _CreateProjectPageState();
}

class _CreateProjectPageState extends State<CreateProjectPage> {
  final AuthService _authService = AuthService();
  bool _isAdmin = false;
  bool _authChecked = false;

  @override
  void initState() {
    super.initState();
    _checkAdminStatus();
  }

  Future<void> _checkAdminStatus() async {
    final isAdmin = await _authService.isAdmin();
    if (mounted) {
      setState(() {
        _isAdmin = isAdmin;
        _authChecked = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_authChecked) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.whiteColor,
        appBar: AppBar(
          backgroundColor: AppColors.whiteColor,
          title: Text("Workspace", style: AppTextStyle.headline2),
          bottom: const TabBar(
            tabs: [
              Tab(text: "Project"),
              Tab(text: "Note"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _isAdmin ? const CreateProjectTab() : _AccessDeniedTab(),
            const CreateNoteTab(),
          ],
        ),
      ),
    );
  }
}

class _AccessDeniedTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        LottieBuilder.asset(
          "lib/assets/acces_denide.json",
          width: 100,
        ),
        Text(
          "Only Admin can create new projects.",
          style: AppTextStyle.bodyText1,
          textAlign: TextAlign.center,
        ),
        
      ],
    );
  }
}
