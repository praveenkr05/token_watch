import 'package:material_ui/material_ui.dart';
import 'package:token_watch/presentation/screens/providers/providers_screen.dart';

/// Legacy route target preserved for backward compatibility.
/// Delegates to the redesigned Providers experience.
class ApiKeyManagementScreen extends StatelessWidget {
  const ApiKeyManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ProvidersScreen();
  }
}
