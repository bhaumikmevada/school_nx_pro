import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:school_nx_pro/provider/auth_provider.dart';
import 'package:school_nx_pro/theme/app_colors.dart';
import 'package:school_nx_pro/theme/font_theme.dart';

class RoleSwitch extends StatelessWidget {
  const RoleSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        if (!auth.hasParentRole || !auth.hasEmployeeRole) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Employee", style: boldBlack.copyWith(fontSize: 18)),
              if (auth.isSwitching)
                const SizedBox(
                  height: 48,
                  width: 48,
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                Switch(
                  activeColor: AppColors.blue,
                  value: auth.isParent(),
                  onChanged: (value) =>
                      auth.switchRole(context, value ? 'parent' : 'employee'),
                ),
              Text("Parent", style: boldBlack.copyWith(fontSize: 18)),
            ],
          ),
        );
      },
    );
  }
}
